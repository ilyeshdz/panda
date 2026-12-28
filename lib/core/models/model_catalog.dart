import '../hardware/hardware_profile.dart';
import 'ai_model.dart';

const int _mb = 1024 * 1024;

/// Curated catalog of reliable, permissively licensed open-weight models.
///
/// Includes **Qwen3** models with genuine native reasoning (`supportsReasoning`)
/// and native tool calling (`supportsNativeTools`), alongside classic Qwen2.5
/// options clearly distinguished so Panda never fakes reasoning capabilities.
class ModelCatalog {
  const ModelCatalog._();

  // --- Lightweight Auto-Routing Models ---
  static const AiModel smolLm2_360m = AiModel(
    id: 'smollm2-360m',
    displayName: 'SmolLM2 360M',
    plainSubtitle: 'Instant helper that chooses the best model for each prompt',
    role: ModelRole.router,
    fileName: 'SmolLM2-360M-Instruct-Q4_K_M.gguf',
    downloadUrl:
        'https://huggingface.co/bartowski/SmolLM2-360M-Instruct-GGUF/resolve/main/SmolLM2-360M-Instruct-Q4_K_M.gguf',
    estimatedSizeBytes: 270 * _mb,
    minRamGb: 4,
    contextLength: 2048,
    license: 'Apache-2.0',
  );

  static const AiModel qwen25_05b = AiModel(
    id: 'qwen2.5-0.5b',
    displayName: 'Qwen2.5 0.5B',
    plainSubtitle: 'Lightweight helper that routes requests automatically',
    role: ModelRole.router,
    fileName: 'qwen2.5-0.5b-instruct-q4_k_m.gguf',
    downloadUrl:
        'https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/qwen2.5-0.5b-instruct-q4_k_m.gguf',
    estimatedSizeBytes: 400 * _mb,
    minRamGb: 6,
    contextLength: 4096,
    license: 'Apache-2.0',
  );

  // --- Qwen3 Models (Native Reasoning & Native Tool Calling) ---
  static const AiModel qwen3_17b = AiModel(
    id: 'qwen3-1.7b',
    displayName: 'Qwen3 1.7B',
    plainSubtitle: 'Fast assistant with optional Thinking mode and tools',
    role: ModelRole.fast,
    fileName: 'Qwen_Qwen3-1.7B-Q4_K_M.gguf',
    downloadUrl:
        'https://huggingface.co/bartowski/Qwen_Qwen3-1.7B-GGUF/resolve/main/Qwen_Qwen3-1.7B-Q4_K_M.gguf',
    estimatedSizeBytes: 1120 * _mb,
    minRamGb: 4,
    contextLength: 8192,
    license: 'Apache-2.0',
    supportsReasoning: true,
    supportsNativeTools: true,
  );

  static const AiModel qwen3_4b = AiModel(
    id: 'qwen3-4b',
    displayName: 'Qwen3 4B',
    plainSubtitle: 'Balanced everyday assistant with Thinking mode and tools',
    role: ModelRole.fast,
    fileName: 'Qwen3-4B-Q4_K_M.gguf',
    downloadUrl:
        'https://huggingface.co/Qwen/Qwen3-4B-GGUF/resolve/main/Qwen3-4B-Q4_K_M.gguf',
    estimatedSizeBytes: 2500 * _mb,
    minRamGb: 8,
    contextLength: 8192,
    license: 'Apache-2.0',
    supportsReasoning: true,
    supportsNativeTools: true,
  );

  static const AiModel qwen3_8b = AiModel(
    id: 'qwen3-8b',
    displayName: 'Qwen3 8B',
    plainSubtitle: 'Strong reasoning, coding, and multi-step tool use',
    role: ModelRole.capable,
    fileName: 'Qwen3-8B-Q4_K_M.gguf',
    downloadUrl:
        'https://huggingface.co/Qwen/Qwen3-8B-GGUF/resolve/main/Qwen3-8B-Q4_K_M.gguf',
    estimatedSizeBytes: 5000 * _mb,
    minRamGb: 12,
    contextLength: 8192,
    license: 'Apache-2.0',
    supportsReasoning: true,
    supportsNativeTools: true,
  );

  static const AiModel qwen3_14b = AiModel(
    id: 'qwen3-14b',
    displayName: 'Qwen3 14B',
    plainSubtitle: 'Deep reasoning and complex tasks on high-memory devices',
    role: ModelRole.capable,
    fileName: 'Qwen3-14B-Q4_K_M.gguf',
    downloadUrl:
        'https://huggingface.co/Qwen/Qwen3-14B-GGUF/resolve/main/Qwen3-14B-Q4_K_M.gguf',
    estimatedSizeBytes: 9000 * _mb,
    minRamGb: 24,
    contextLength: 8192,
    license: 'Apache-2.0',
    supportsReasoning: true,
    supportsNativeTools: true,
  );

  // --- Classic Models (Fast, no built-in reasoning mode) ---
  static const AiModel qwen25_15b = AiModel(
    id: 'qwen2.5-1.5b',
    displayName: 'Qwen2.5 1.5B',
    plainSubtitle: 'Very fast classic replies on lighter devices',
    role: ModelRole.fast,
    fileName: 'qwen2.5-1.5b-instruct-q4_k_m.gguf',
    downloadUrl:
        'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf',
    estimatedSizeBytes: 1120 * _mb,
    minRamGb: 4,
    contextLength: 4096,
    license: 'Apache-2.0',
    supportsNativeTools: true,
  );

  static const AiModel qwen25_3b = AiModel(
    id: 'qwen2.5-3b',
    displayName: 'Qwen2.5 3B',
    plainSubtitle: 'Classic everyday answers, summaries, and writing',
    role: ModelRole.fast,
    fileName: 'qwen2.5-3b-instruct-q4_k_m.gguf',
    downloadUrl:
        'https://huggingface.co/Qwen/Qwen2.5-3B-Instruct-GGUF/resolve/main/qwen2.5-3b-instruct-q4_k_m.gguf',
    estimatedSizeBytes: 2100 * _mb,
    minRamGb: 8,
    contextLength: 4096,
    license: 'Apache-2.0',
    supportsNativeTools: true,
  );

  static const AiModel qwen25_7b = AiModel(
    id: 'qwen2.5-7b',
    displayName: 'Qwen2.5 7B',
    plainSubtitle: 'Classic strong coding and detailed analysis',
    role: ModelRole.capable,
    fileName: 'Qwen2.5-7B-Instruct-Q4_K_M.gguf',
    downloadUrl:
        'https://huggingface.co/bartowski/Qwen2.5-7B-Instruct-GGUF/resolve/main/Qwen2.5-7B-Instruct-Q4_K_M.gguf',
    estimatedSizeBytes: 4700 * _mb,
    minRamGb: 12,
    contextLength: 8192,
    license: 'Apache-2.0',
    supportsNativeTools: true,
  );

  static const AiModel qwen25_14b = AiModel(
    id: 'qwen2.5-14b',
    displayName: 'Qwen2.5 14B',
    plainSubtitle: 'Classic high-capacity model for complex writing',
    role: ModelRole.capable,
    fileName: 'Qwen2.5-14B-Instruct-Q4_K_M.gguf',
    downloadUrl:
        'https://huggingface.co/bartowski/Qwen2.5-14B-Instruct-GGUF/resolve/main/Qwen2.5-14B-Instruct-Q4_K_M.gguf',
    estimatedSizeBytes: 9000 * _mb,
    minRamGb: 24,
    contextLength: 8192,
    license: 'Apache-2.0',
    supportsNativeTools: true,
  );

  // --- On-Device Speech-to-Text Models (Whisper GGML) ---
  static const AiModel whisperTiny = AiModel(
    id: 'whisper-tiny',
    displayName: 'Whisper Tiny',
    plainSubtitle: 'Fast offline voice input with minimal storage',
    role: ModelRole.speech,
    fileName: 'ggml-tiny.bin',
    downloadUrl: 'whisper://tiny',
    estimatedSizeBytes: 75 * _mb,
    minRamGb: 2,
    contextLength: 0,
    license: 'MIT',
    whisperModelName: 'tiny',
  );

  static const AiModel whisperBase = AiModel(
    id: 'whisper-base',
    displayName: 'Whisper Base',
    plainSubtitle: 'Balanced accuracy and speed for offline voice input',
    role: ModelRole.speech,
    fileName: 'ggml-base.bin',
    downloadUrl: 'whisper://base',
    estimatedSizeBytes: 142 * _mb,
    minRamGb: 4,
    contextLength: 0,
    license: 'MIT',
    whisperModelName: 'base',
  );

  static const AiModel whisperSmall = AiModel(
    id: 'whisper-small',
    displayName: 'Whisper Small',
    plainSubtitle: 'Higher-accuracy offline voice input',
    role: ModelRole.speech,
    fileName: 'ggml-small.bin',
    downloadUrl: 'whisper://small',
    estimatedSizeBytes: 466 * _mb,
    minRamGb: 8,
    contextLength: 0,
    license: 'MIT',
    whisperModelName: 'small',
  );

  static const List<AiModel> allModels = [
    smolLm2_360m,
    qwen25_05b,
    qwen3_17b,
    qwen3_4b,
    qwen3_8b,
    qwen3_14b,
    qwen25_15b,
    qwen25_3b,
    qwen25_7b,
    qwen25_14b,
    whisperTiny,
    whisperBase,
    whisperSmall,
  ];

  static const List<AiModel> chatModels = [
    qwen3_17b,
    qwen3_4b,
    qwen3_8b,
    qwen3_14b,
    qwen25_15b,
    qwen25_3b,
    qwen25_7b,
    qwen25_14b,
  ];

  static AiModel? findById(String id) {
    for (final model in allModels) {
      if (model.id == id) return model;
    }
    return null;
  }

  /// Automatically recommends the best router, fast, capable, and voice models
  /// for the user's detected device tier.
  static ModelRecommendation recommendFor(HardwareProfile profile) {
    return switch (profile.tier) {
      DeviceTier.compact => const ModelRecommendation(
        tier: DeviceTier.compact,
        routerModel: smolLm2_360m,
        fastModel: qwen3_17b,
        capableModel: qwen3_4b,
        speechModel: whisperTiny,
      ),
      DeviceTier.balanced => const ModelRecommendation(
        tier: DeviceTier.balanced,
        routerModel: smolLm2_360m,
        fastModel: qwen3_4b,
        capableModel: qwen3_8b,
        speechModel: whisperBase,
      ),
      DeviceTier.standard => const ModelRecommendation(
        tier: DeviceTier.standard,
        routerModel: qwen25_05b,
        fastModel: qwen3_4b,
        capableModel: qwen3_8b,
        speechModel: whisperBase,
      ),
      DeviceTier.performance => const ModelRecommendation(
        tier: DeviceTier.performance,
        routerModel: qwen25_05b,
        fastModel: qwen3_8b,
        capableModel: qwen3_14b,
        speechModel: whisperSmall,
      ),
    };
  }
}
