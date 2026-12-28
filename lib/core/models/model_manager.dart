import 'package:dio/dio.dart';

import 'ai_model.dart';
import 'model_manager_stub.dart'
    if (dart.library.io) 'model_manager_io.dart';

typedef DownloadProgressCallback = void Function(int received, int total);

/// Abstraction for local model storage so tests can inject an in-memory fake.
abstract class ModelStorage {
  Future<bool> isInstalled(AiModel model);
  Future<String?> modelPath(AiModel model);
  Future<Set<String>> installedModelIds();
  Future<void> downloadModel(
    AiModel model, {
    DownloadProgressCallback? onProgress,
    CancelToken? cancelToken,
  });
  Future<void> deleteModel(AiModel model);
  Future<int> totalStorageUsedBytes();
}

/// Manages local model files on disk (or returns a web-safe stub on Web).
class ModelManager implements ModelStorage {
  ModelManager({ModelStorage? storage})
    : _storage = storage ?? createPlatformModelStorage();

  final ModelStorage _storage;

  @override
  Future<bool> isInstalled(AiModel model) => _storage.isInstalled(model);

  @override
  Future<String?> modelPath(AiModel model) => _storage.modelPath(model);

  @override
  Future<Set<String>> installedModelIds() => _storage.installedModelIds();

  @override
  Future<void> downloadModel(
    AiModel model, {
    DownloadProgressCallback? onProgress,
    CancelToken? cancelToken,
  }) => _storage.downloadModel(
    model,
    onProgress: onProgress,
    cancelToken: cancelToken,
  );

  @override
  Future<void> deleteModel(AiModel model) => _storage.deleteModel(model);

  @override
  Future<int> totalStorageUsedBytes() => _storage.totalStorageUsedBytes();
}
