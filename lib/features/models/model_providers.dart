import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Brightness, ThemeMode;

import '../../core/hardware/hardware_detector.dart';
import '../../core/hardware/hardware_profile.dart';
import '../../core/models/ai_model.dart';
import '../../core/models/model_catalog.dart';
import '../../core/models/model_manager.dart';
import '../settings/settings_providers.dart';

final hardwareDetectorProvider = Provider<HardwareDetector>(
  (ref) => const HardwareDetector(),
);

final modelStorageProvider = Provider<ModelStorage>(
  (ref) => ModelManager(),
);

final hardwareProfileProvider = FutureProvider<HardwareProfile>((ref) {
  return ref.watch(hardwareDetectorProvider).detect();
});

final modelRecommendationProvider = Provider<ModelRecommendation?>((ref) {
  final profile = ref.watch(hardwareProfileProvider).value;
  if (profile == null) return null;
  return ModelCatalog.recommendFor(profile);
});

class ModelSelectionNotifier extends Notifier<ModelSelection> {
  @override
  ModelSelection build() => const AutoModelSelection();

  void selectAuto() => state = const AutoModelSelection();

  void selectModel(String modelId) => state = ManualModelSelection(modelId);
}

final modelSelectionProvider =
    NotifierProvider<ModelSelectionNotifier, ModelSelection>(
      ModelSelectionNotifier.new,
    );

class ModelDownloadsState {
  const ModelDownloadsState({
    this.installedModelIds = const {},
    this.activeDownloads = const {},
    this.totalStorageBytes = 0,
    this.isLoaded = false,
    this.batchProgress,
    this.lastCompletedSetupMessage,
  });

  final Set<String> installedModelIds;
  final Map<String, ModelDownloadProgress> activeDownloads;
  final int totalStorageBytes;
  final bool isLoaded;
  final BatchInstallProgress? batchProgress;
  final String? lastCompletedSetupMessage;

  bool isInstalled(String modelId) => installedModelIds.contains(modelId);

  bool get hasAnyChatModel => ModelCatalog.chatModels.any(
    (model) => installedModelIds.contains(model.id),
  );

  bool get isDownloadingAny =>
      batchProgress != null ||
      activeDownloads.values.any((progress) => progress.isDownloading);

  ModelDownloadsState copyWith({
    Set<String>? installedModelIds,
    Map<String, ModelDownloadProgress>? activeDownloads,
    int? totalStorageBytes,
    bool? isLoaded,
    BatchInstallProgress? batchProgress,
    bool clearBatchProgress = false,
    String? lastCompletedSetupMessage,
    bool clearCompletedMessage = false,
  }) {
    return ModelDownloadsState(
      installedModelIds: installedModelIds ?? this.installedModelIds,
      activeDownloads: activeDownloads ?? this.activeDownloads,
      totalStorageBytes: totalStorageBytes ?? this.totalStorageBytes,
      isLoaded: isLoaded ?? this.isLoaded,
      batchProgress: clearBatchProgress
          ? null
          : (batchProgress ?? this.batchProgress),
      lastCompletedSetupMessage: clearCompletedMessage
          ? null
          : (lastCompletedSetupMessage ?? this.lastCompletedSetupMessage),
    );
  }
}

class ModelDownloadsNotifier extends Notifier<ModelDownloadsState> {
  final Map<String, CancelToken> _cancelTokens = {};
  bool _batchCancelled = false;

  @override
  ModelDownloadsState build() {
    ref.onDispose(() {
      _batchCancelled = true;
      for (final token in _cancelTokens.values) {
        if (!token.isCancelled) token.cancel();
      }
      _cancelTokens.clear();
    });
    Future.microtask(refresh);
    return const ModelDownloadsState();
  }

  Future<void> refresh() async {
    final storage = ref.read(modelStorageProvider);
    final ids = await storage.installedModelIds();
    final bytes = await storage.totalStorageUsedBytes();
    state = state.copyWith(
      installedModelIds: ids,
      totalStorageBytes: bytes,
      isLoaded: true,
    );
  }

  Future<void> downloadModel(
    AiModel model, {
    void Function(ModelDownloadProgress progress)? onProgress,
  }) async {
    if (state.isInstalled(model.id)) return;
    if (state.activeDownloads[model.id]?.isDownloading == true) return;

    final token = CancelToken();
    _cancelTokens[model.id] = token;
    final startedAt = DateTime.now();

    final initial = ModelDownloadProgress(
      modelId: model.id,
      receivedBytes: 0,
      totalBytes: model.estimatedSizeBytes,
    );
    state = state.copyWith(
      clearCompletedMessage: true,
      activeDownloads: {...state.activeDownloads, model.id: initial},
    );
    onProgress?.call(initial);

    final storage = ref.read(modelStorageProvider);
    try {
      await storage.downloadModel(
        model,
        cancelToken: token,
        onProgress: (received, total) {
          final elapsedSeconds =
              DateTime.now().difference(startedAt).inMilliseconds / 1000.0;
          final speed = elapsedSeconds > 0.3 && received > 0
              ? received / elapsedSeconds
              : null;
          final remainingBytes = (total - received).clamp(0, total);
          final eta = speed != null && speed > 0
              ? (remainingBytes / speed).ceil()
              : null;

          final progress = ModelDownloadProgress(
            modelId: model.id,
            receivedBytes: received,
            totalBytes: total,
            bytesPerSecond: speed,
            etaSeconds: eta,
          );
          state = state.copyWith(
            activeDownloads: {...state.activeDownloads, model.id: progress},
          );
          onProgress?.call(progress);
        },
      );
      _cancelTokens.remove(model.id);
      final updated = Map<String, ModelDownloadProgress>.from(
        state.activeDownloads,
      )..remove(model.id);
      state = state.copyWith(activeDownloads: updated);
      await refresh();
    } on DioException catch (error) {
      _cancelTokens.remove(model.id);
      if (CancelToken.isCancel(error)) {
        final updated = Map<String, ModelDownloadProgress>.from(
          state.activeDownloads,
        )..remove(model.id);
        state = state.copyWith(activeDownloads: updated);
        return;
      }
      final failed = ModelDownloadProgress(
        modelId: model.id,
        receivedBytes: 0,
        totalBytes: model.estimatedSizeBytes,
        isDownloading: false,
        error: 'Download interrupted. Check your connection and try again.',
      );
      state = state.copyWith(
        activeDownloads: {...state.activeDownloads, model.id: failed},
      );
      onProgress?.call(failed);
      rethrow;
    } catch (error) {
      _cancelTokens.remove(model.id);
      final failed = ModelDownloadProgress(
        modelId: model.id,
        receivedBytes: 0,
        totalBytes: model.estimatedSizeBytes,
        isDownloading: false,
        error: error.toString(),
      );
      state = state.copyWith(
        activeDownloads: {...state.activeDownloads, model.id: failed},
      );
      onProgress?.call(failed);
      rethrow;
    }
  }

  /// Installs only the recommended fast chat model so users can start right away.
  Future<void> downloadQuickStart(ModelRecommendation recommendation) {
    return _downloadBatch(
      [recommendation.fastModel],
      completedMessage: 'Quick start is ready — start chatting!',
    );
  }

  /// Installs the full recommended setup in friendly order:
  /// fast assistant first, then auto-router, capable assistant, and voice.
  Future<void> downloadRecommendedSetup(ModelRecommendation recommendation) {
    final ordered = [
      recommendation.fastModel,
      recommendation.routerModel,
      recommendation.capableModel,
      recommendation.speechModel,
    ];
    return _downloadBatch(
      ordered,
      completedMessage: 'Panda is ready to use on your device.',
    );
  }

  Future<void> _downloadBatch(
    List<AiModel> candidates, {
    required String completedMessage,
  }) async {
    final pending = candidates
        .where((m) => !state.isInstalled(m.id))
        .toList();
    if (pending.isEmpty) {
      state = state.copyWith(
        clearBatchProgress: true,
        lastCompletedSetupMessage: completedMessage,
      );
      return;
    }

    _batchCancelled = false;
    final totalBytes = pending.fold<int>(
      0,
      (sum, model) => sum + model.estimatedSizeBytes,
    );
    var completedBytes = 0;

    for (var i = 0; i < pending.length; i++) {
      if (_batchCancelled) break;
      final model = pending[i];
      final stepLabel = _friendlyStepLabel(model);

      state = state.copyWith(
        batchProgress: BatchInstallProgress(
          currentStep: i + 1,
          totalSteps: pending.length,
          currentModelName: model.displayName,
          statusMessage: stepLabel,
          downloadedBytes: completedBytes,
          totalBytes: totalBytes,
        ),
      );

      try {
        await downloadModel(
          model,
          onProgress: (p) {
            if (_batchCancelled) return;
            final currentDone = completedBytes + p.receivedBytes;
            final remaining = (totalBytes - currentDone).clamp(0, totalBytes);
            final eta = (p.bytesPerSecond != null && p.bytesPerSecond! > 0)
                ? (remaining / p.bytesPerSecond!).ceil()
                : null;
            state = state.copyWith(
              batchProgress: BatchInstallProgress(
                currentStep: i + 1,
                totalSteps: pending.length,
                currentModelName: model.displayName,
                statusMessage: stepLabel,
                downloadedBytes: currentDone,
                totalBytes: totalBytes,
                etaSeconds: eta,
              ),
            );
          },
        );
      } catch (_) {
        break;
      }
      completedBytes += model.estimatedSizeBytes;
    }

    final finishedAll = pending.every((m) => state.isInstalled(m.id));
    state = state.copyWith(
      clearBatchProgress: true,
      lastCompletedSetupMessage: finishedAll ? completedMessage : null,
    );
  }

  String _friendlyStepLabel(AiModel model) {
    return switch (model.role) {
      ModelRole.fast => 'Setting up your fast everyday assistant…',
      ModelRole.router => 'Adding smart automatic model switching…',
      ModelRole.capable => 'Setting up your deep thinking assistant…',
      ModelRole.speech => 'Setting up offline voice input…',
    };
  }

  void cancelAllBatchDownloads() {
    _batchCancelled = true;
    for (final entry in List.of(_cancelTokens.entries)) {
      if (!entry.value.isCancelled) entry.value.cancel();
    }
    _cancelTokens.clear();
    state = state.copyWith(clearBatchProgress: true, activeDownloads: const {});
  }

  void cancelDownload(String modelId) {
    final token = _cancelTokens.remove(modelId);
    if (token != null && !token.isCancelled) {
      token.cancel();
    }
    final updated = Map<String, ModelDownloadProgress>.from(
      state.activeDownloads,
    )..remove(modelId);
    state = state.copyWith(activeDownloads: updated);
  }

  Future<void> deleteModel(AiModel model) async {
    final storage = ref.read(modelStorageProvider);
    await storage.deleteModel(model);
    final selection = ref.read(modelSelectionProvider);
    if (selection is ManualModelSelection && selection.modelId == model.id) {
      ref.read(modelSelectionProvider.notifier).selectAuto();
    }
    await refresh();
  }
}

final modelDownloadsProvider =
    NotifierProvider<ModelDownloadsNotifier, ModelDownloadsState>(
      ModelDownloadsNotifier.new,
    );

/// Thin compatibility provider delegating to [settingsProvider].
final themeModeProvider = Provider<ThemeMode>((ref) {
  return ref.watch(settingsProvider).themeMode;
});

extension ThemeToggleExt on WidgetRef {
  Future<void> toggleTheme(Brightness currentBrightness) {
    final next = currentBrightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    return read(settingsProvider.notifier).setThemeMode(next);
  }
}
