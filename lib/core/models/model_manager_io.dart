import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import '../config/app_channel.dart';
import 'ai_model.dart';
import 'model_catalog.dart';
import 'model_manager.dart';

ModelStorage createPlatformModelStorage() => LocalFileModelStorage();

class LocalFileModelStorage implements ModelStorage {
  LocalFileModelStorage({Dio? dio, Directory? modelsDirectory})
    : _dio = dio ?? Dio(),
      _customDirectory = modelsDirectory;

  final Dio _dio;
  final Directory? _customDirectory;
  Directory? _cachedDir;

  Future<Directory> _modelsDir() async {
    if (_customDirectory != null) {
      if (!await _customDirectory.exists()) {
        await _customDirectory.create(recursive: true);
      }
      return _customDirectory;
    }
    if (_cachedDir != null) return _cachedDir!;
    final support = await getApplicationSupportDirectory();
    final dir = Directory(
      p.join(support.path, AppChannel.current.storageSubdir, 'models'),
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cachedDir = dir;
    return dir;
  }

  Future<File> _resolveFile(AiModel model) async {
    if (model.isSpeechModel) {
      final controller = WhisperController();
      final whisperModel = _mapWhisperModel(model.whisperModelName);
      final path = await controller.getPath(whisperModel);
      return File(path);
    }
    final dir = await _modelsDir();
    return File(p.join(dir.path, model.fileName));
  }

  @override
  Future<bool> isInstalled(AiModel model) async {
    final file = await _resolveFile(model);
    if (!await file.exists()) return false;
    final length = await file.length();
    return length > 1024;
  }

  @override
  Future<String?> modelPath(AiModel model) async {
    final file = await _resolveFile(model);
    if (!await file.exists()) return null;
    return file.path;
  }

  @override
  Future<Set<String>> installedModelIds() async {
    final installed = <String>{};
    for (final model in ModelCatalog.allModels) {
      if (await isInstalled(model)) {
        installed.add(model.id);
      }
    }
    return installed;
  }

  @override
  Future<void> downloadModel(
    AiModel model, {
    DownloadProgressCallback? onProgress,
    CancelToken? cancelToken,
  }) async {
    if (model.isSpeechModel) {
      onProgress?.call(0, model.estimatedSizeBytes);
      final controller = WhisperController();
      final whisperModel = _mapWhisperModel(model.whisperModelName);
      await controller.downloadModel(whisperModel);
      onProgress?.call(model.estimatedSizeBytes, model.estimatedSizeBytes);
      return;
    }

    final targetFile = await _resolveFile(model);
    final partFile = File('${targetFile.path}.part');
    if (await partFile.exists()) {
      await partFile.delete();
    }

    try {
      await _dio.download(
        model.downloadUrl,
        partFile.path,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          final resolvedTotal = total > 0 ? total : model.estimatedSizeBytes;
          onProgress?.call(received, resolvedTotal);
        },
        options: Options(followRedirects: true, receiveTimeout: null),
      );
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await partFile.rename(targetFile.path);
    } catch (_) {
      if (await partFile.exists()) {
        try {
          await partFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteModel(AiModel model) async {
    final file = await _resolveFile(model);
    if (await file.exists()) {
      await file.delete();
    }
    final partFile = File('${file.path}.part');
    if (await partFile.exists()) {
      await partFile.delete();
    }
  }

  @override
  Future<int> totalStorageUsedBytes() async {
    var total = 0;
    for (final model in ModelCatalog.allModels) {
      try {
        final file = await _resolveFile(model);
        if (await file.exists()) {
          total += await file.length();
        }
      } catch (_) {}
    }
    return total;
  }

  static WhisperModel _mapWhisperModel(String? name) {
    return switch (name) {
      'tiny' => WhisperModel.tiny,
      'small' => WhisperModel.small,
      'medium' => WhisperModel.medium,
      'large' => WhisperModel.large,
      _ => WhisperModel.base,
    };
  }
}
