import '../hardware/hardware_profile.dart';

/// Role a model plays inside Inline AI's automatic setup.
enum ModelRole {
  /// Tiny model used only to route prompts between fast and capable models.
  router('Router'),

  /// Quick everyday model for straightforward questions.
  fast('Fast'),

  /// Stronger model for complex reasoning, coding, and long analysis.
  capable('Capable'),

  /// On-device speech-to-text model (Whisper GGML).
  speech('Voice');

  const ModelRole(this.label);

  final String label;
}

/// Metadata for a curated open-weight local AI model.
class AiModel {
  const AiModel({
    required this.id,
    required this.displayName,
    required this.plainSubtitle,
    required this.role,
    required this.fileName,
    required this.downloadUrl,
    required this.estimatedSizeBytes,
    required this.minRamGb,
    required this.contextLength,
    required this.license,
    this.whisperModelName,
    this.supportsReasoning = false,
    this.supportsNativeTools = false,
  });

  final String id;
  final String displayName;
  final String plainSubtitle;
  final ModelRole role;
  final String fileName;
  final String downloadUrl;
  final int estimatedSizeBytes;
  final int minRamGb;
  final int contextLength;
  final String license;
  final String? whisperModelName;

  /// True only for models with genuine built-in chain-of-thought reasoning
  /// (e.g., Qwen3). Never faked for classic instruction models.
  final bool supportsReasoning;

  /// True when the model's chat template supports native tool calling.
  final bool supportsNativeTools;

  bool get isChatModel => role == ModelRole.fast || role == ModelRole.capable;
  bool get isSpeechModel => role == ModelRole.speech;

  String get formattedSize {
    const mb = 1024 * 1024;
    const gb = 1024 * mb;
    if (estimatedSizeBytes >= gb) {
      return '${(estimatedSizeBytes / gb).toStringAsFixed(1)} GB';
    }
    return '${(estimatedSizeBytes / mb).round()} MB';
  }
}

/// User's selected model mode in the composer selector.
sealed class ModelSelection {
  const ModelSelection();
}

/// Default mode: automatically picks between fast and capable models.
final class AutoModelSelection extends ModelSelection {
  const AutoModelSelection();

  @override
  bool operator ==(Object other) => other is AutoModelSelection;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// Manual mode: always uses the specified installed model.
final class ManualModelSelection extends ModelSelection {
  const ManualModelSelection(this.modelId);

  final String modelId;

  @override
  bool operator ==(Object other) =>
      other is ManualModelSelection && other.modelId == modelId;

  @override
  int get hashCode => modelId.hashCode;
}

/// Recommended local AI setup tailored for the user's detected device.
class ModelRecommendation {
  const ModelRecommendation({
    required this.tier,
    required this.routerModel,
    required this.fastModel,
    required this.capableModel,
    required this.speechModel,
  });

  final DeviceTier tier;
  final AiModel routerModel;
  final AiModel fastModel;
  final AiModel capableModel;
  final AiModel speechModel;

  /// All recommended models in install order (lightweight essentials first).
  List<AiModel> get allModels => [
    routerModel,
    fastModel,
    capableModel,
    speechModel,
  ];

  /// Recommended chat models only (excluding router and speech).
  List<AiModel> get chatModels => [fastModel, capableModel];

  /// IDs of all recommended models.
  Set<String> get modelIds => allModels.map((m) => m.id).toSet();

  int get totalEstimatedSizeBytes =>
      allModels.fold(0, (sum, model) => sum + model.estimatedSizeBytes);
}

/// Live download status for a single model.
class ModelDownloadProgress {
  const ModelDownloadProgress({
    required this.modelId,
    required this.receivedBytes,
    required this.totalBytes,
    this.isDownloading = true,
    this.bytesPerSecond,
    this.etaSeconds,
    this.error,
  });

  final String modelId;
  final int receivedBytes;
  final int totalBytes;
  final bool isDownloading;
  final double? bytesPerSecond;
  final int? etaSeconds;
  final String? error;

  double? get fraction {
    if (totalBytes <= 0) return null;
    return (receivedBytes / totalBytes).clamp(0.0, 1.0);
  }

  String get percentageLabel {
    final value = fraction;
    if (value == null) return 'Downloading…';
    return '${(value * 100).round()}%';
  }

  String get sizeProgressLabel =>
      '${formatBytes(receivedBytes)} of ${formatBytes(totalBytes)}';

  String? get etaLabel {
    final eta = etaSeconds;
    if (eta == null || eta <= 0) return null;
    if (eta < 60) return '~${eta}s left';
    final minutes = (eta / 60).ceil();
    return '~$minutes min left';
  }

  static String formatBytes(int bytes) {
    const mb = 1024 * 1024;
    const gb = 1024 * mb;
    if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(1)} GB';
    if (bytes >= mb) return '${(bytes / mb).round()} MB';
    if (bytes <= 0) return '0 MB';
    return '${(bytes / 1024).round()} KB';
  }
}

/// Overall installation progress across one or more models (used during
/// first-run onboarding and recommended setup installs).
class BatchInstallProgress {
  const BatchInstallProgress({
    required this.currentStep,
    required this.totalSteps,
    required this.currentModelName,
    required this.statusMessage,
    required this.downloadedBytes,
    required this.totalBytes,
    this.etaSeconds,
  });

  final int currentStep;
  final int totalSteps;
  final String currentModelName;
  final String statusMessage;
  final int downloadedBytes;
  final int totalBytes;
  final int? etaSeconds;

  double? get fraction {
    if (totalBytes <= 0) return null;
    return (downloadedBytes / totalBytes).clamp(0.0, 1.0);
  }

  int get percent => ((fraction ?? 0) * 100).round().clamp(0, 100);

  String? get etaLabel {
    final eta = etaSeconds;
    if (eta == null || eta <= 0) return null;
    if (eta < 60) return '~${eta}s remaining';
    return '~${(eta / 60).ceil()} min remaining';
  }
}
