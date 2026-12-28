import 'package:dio/dio.dart';

import 'ai_model.dart';
import 'model_manager.dart';

ModelStorage createPlatformModelStorage() => _WebModelStorage();

class _WebModelStorage implements ModelStorage {
  @override
  Future<bool> isInstalled(AiModel model) async => false;

  @override
  Future<String?> modelPath(AiModel model) async => null;

  @override
  Future<Set<String>> installedModelIds() async => <String>{};

  @override
  Future<void> downloadModel(
    AiModel model, {
    DownloadProgressCallback? onProgress,
    CancelToken? cancelToken,
  }) async {
    throw UnsupportedError(
      'Direct model file downloads are available on desktop and mobile apps.',
    );
  }

  @override
  Future<void> deleteModel(AiModel model) async {}

  @override
  Future<int> totalStorageUsedBytes() async => 0;
}
