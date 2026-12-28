import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../../core/memory/memory_item.dart';
import 'style_model.dart';

/// Feature toggles exposed **only** in the Canary build channel under
/// Settings → Advanced → Experimental.
class ExperimentalFlags {
  const ExperimentalFlags({
    this.semanticMemorySearch = false,
    this.multiStepToolPlanner = false,
    this.q4KvCache = false,
    this.inlineFileDiffPreview = false,
  });

  final bool semanticMemorySearch;
  final bool multiStepToolPlanner;
  final bool q4KvCache;
  final bool inlineFileDiffPreview;

  ExperimentalFlags copyWith({
    bool? semanticMemorySearch,
    bool? multiStepToolPlanner,
    bool? q4KvCache,
    bool? inlineFileDiffPreview,
  }) => ExperimentalFlags(
    semanticMemorySearch: semanticMemorySearch ?? this.semanticMemorySearch,
    multiStepToolPlanner: multiStepToolPlanner ?? this.multiStepToolPlanner,
    q4KvCache: q4KvCache ?? this.q4KvCache,
    inlineFileDiffPreview:
        inlineFileDiffPreview ?? this.inlineFileDiffPreview,
  );

  Map<String, dynamic> toJson() => {
    'semanticMemorySearch': semanticMemorySearch,
    'multiStepToolPlanner': multiStepToolPlanner,
    'q4KvCache': q4KvCache,
    'inlineFileDiffPreview': inlineFileDiffPreview,
  };

  factory ExperimentalFlags.fromJson(Map<String, dynamic> json) =>
      ExperimentalFlags(
        semanticMemorySearch: json['semanticMemorySearch'] as bool? ?? false,
        multiStepToolPlanner: json['multiStepToolPlanner'] as bool? ?? false,
        q4KvCache: json['q4KvCache'] as bool? ?? false,
        inlineFileDiffPreview: json['inlineFileDiffPreview'] as bool? ?? false,
      );
}

/// Persisted application preferences for Panda (General, Appearance,
/// Accessibility, Personalization, Memory, Tools, and Advanced).
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.autoDownloadModels = true,
    this.enterToSend = true,
    this.showAmbientGlow = true,
    this.reducedMotion = false,
    this.showTechnicalDetails = false,
    this.enableCodeExecution = true,
    this.enableWebSearch = true,
    this.enableWebFetch = true,
    this.enableFileAnalysis = true,
    this.enableDataProcessing = true,
    this.confirmSensitiveActions = true,
    this.contextLengthOverride = 0,
    this.responseStyle = 'balanced',
    // Thinking
    this.thinkingModeEnabled = false,
    // Accessibility
    this.uiScale = 1.0,
    this.chatFontScale = 1.0,
    this.highContrast = false,
    this.alwaysShowFocusRings = false,
    // Personalization & Memory
    this.userName = '',
    this.assistantName = 'panda',
    this.personality = 'friendly',
    this.tone = 'warm',
    this.detailLevel = 'balanced',
    this.preferredLanguage = 'auto',
    this.customInstructions = '',
    this.memoryEnabled = true,
    this.activeStyleId = 'balanced',
    this.customStyles = const [],
    this.defaultProjectId,
    this.experimental = const ExperimentalFlags(),
  });

  final ThemeMode themeMode;
  final bool autoDownloadModels;
  final bool enterToSend;
  final bool showAmbientGlow;
  final bool reducedMotion;
  final bool showTechnicalDetails;
  final bool enableCodeExecution;
  final bool enableWebSearch;
  final bool enableWebFetch;
  final bool enableFileAnalysis;
  final bool enableDataProcessing;
  final bool confirmSensitiveActions;
  final int contextLengthOverride;
  final String responseStyle;

  final bool thinkingModeEnabled;

  // Accessibility
  final double uiScale;
  final double chatFontScale;
  final bool highContrast;
  final bool alwaysShowFocusRings;

  // Personalization & Memory
  final String userName;
  final String assistantName;
  final String personality;
  final String tone;
  final String detailLevel;
  final String preferredLanguage;
  final String customInstructions;
  final bool memoryEnabled;
  final String activeStyleId;
  final List<AiStyle> customStyles;
  final String? defaultProjectId;
  final ExperimentalFlags experimental;

  List<AiStyle> get allStyles => [...kBuiltInStyles, ...customStyles];

  AiStyle resolveStyle({String? overrideStyleId}) {
    final targetId = overrideStyleId ?? activeStyleId;
    for (final s in allStyles) {
      if (s.id == targetId) return s;
    }
    return kBuiltInStyles.first;
  }

  double get temperature {
    return switch (responseStyle) {
      'precise' => 0.2,
      'creative' => 0.9,
      _ => 0.7,
    };
  }

  String get responseStyleLabel {
    return switch (responseStyle) {
      'precise' => 'Precise',
      'creative' => 'Creative',
      _ => 'Balanced',
    };
  }

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? autoDownloadModels,
    bool? enterToSend,
    bool? showAmbientGlow,
    bool? reducedMotion,
    bool? showTechnicalDetails,
    bool? enableCodeExecution,
    bool? enableWebSearch,
    bool? enableWebFetch,
    bool? enableFileAnalysis,
    bool? enableDataProcessing,
    bool? confirmSensitiveActions,
    int? contextLengthOverride,
    String? responseStyle,
    bool? thinkingModeEnabled,
    double? uiScale,
    double? chatFontScale,
    bool? highContrast,
    bool? alwaysShowFocusRings,
    String? userName,
    String? assistantName,
    String? personality,
    String? tone,
    String? detailLevel,
    String? preferredLanguage,
    String? customInstructions,
    bool? memoryEnabled,
    String? activeStyleId,
    List<AiStyle>? customStyles,
    String? defaultProjectId,
    bool clearDefaultProjectId = false,
    ExperimentalFlags? experimental,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      autoDownloadModels: autoDownloadModels ?? this.autoDownloadModels,
      enterToSend: enterToSend ?? this.enterToSend,
      showAmbientGlow: showAmbientGlow ?? this.showAmbientGlow,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      showTechnicalDetails: showTechnicalDetails ?? this.showTechnicalDetails,
      enableCodeExecution: enableCodeExecution ?? this.enableCodeExecution,
      enableWebSearch: enableWebSearch ?? this.enableWebSearch,
      enableWebFetch: enableWebFetch ?? this.enableWebFetch,
      enableFileAnalysis: enableFileAnalysis ?? this.enableFileAnalysis,
      enableDataProcessing: enableDataProcessing ?? this.enableDataProcessing,
      confirmSensitiveActions:
          confirmSensitiveActions ?? this.confirmSensitiveActions,
      contextLengthOverride:
          contextLengthOverride ?? this.contextLengthOverride,
      responseStyle: responseStyle ?? this.responseStyle,
      thinkingModeEnabled: thinkingModeEnabled ?? this.thinkingModeEnabled,
      uiScale: (uiScale ?? this.uiScale).clamp(0.85, 1.40),
      chatFontScale: (chatFontScale ?? this.chatFontScale).clamp(0.85, 1.50),
      highContrast: highContrast ?? this.highContrast,
      alwaysShowFocusRings: alwaysShowFocusRings ?? this.alwaysShowFocusRings,
      userName: userName ?? this.userName,
      assistantName: assistantName ?? this.assistantName,
      personality: personality ?? this.personality,
      tone: tone ?? this.tone,
      detailLevel: detailLevel ?? this.detailLevel,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      customInstructions: customInstructions ?? this.customInstructions,
      memoryEnabled: memoryEnabled ?? this.memoryEnabled,
      activeStyleId: activeStyleId ?? this.activeStyleId,
      customStyles: customStyles ?? this.customStyles,
      defaultProjectId: clearDefaultProjectId
          ? null
          : (defaultProjectId ?? this.defaultProjectId),
      experimental: experimental ?? this.experimental,
    );
  }

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode.name,
    'autoDownloadModels': autoDownloadModels,
    'enterToSend': enterToSend,
    'showAmbientGlow': showAmbientGlow,
    'reducedMotion': reducedMotion,
    'showTechnicalDetails': showTechnicalDetails,
    'enableCodeExecution': enableCodeExecution,
    'enableWebSearch': enableWebSearch,
    'enableWebFetch': enableWebFetch,
    'enableFileAnalysis': enableFileAnalysis,
    'enableDataProcessing': enableDataProcessing,
    'confirmSensitiveActions': confirmSensitiveActions,
    'contextLengthOverride': contextLengthOverride,
    'responseStyle': responseStyle,
    'thinkingModeEnabled': thinkingModeEnabled,
    'uiScale': uiScale,
    'chatFontScale': chatFontScale,
    'highContrast': highContrast,
    'alwaysShowFocusRings': alwaysShowFocusRings,
    'userName': userName,
    'assistantName': assistantName,
    'personality': personality,
    'tone': tone,
    'detailLevel': detailLevel,
    'preferredLanguage': preferredLanguage,
    'customInstructions': customInstructions,
    'memoryEnabled': memoryEnabled,
    'activeStyleId': activeStyleId,
    'customStyles': customStyles.map((s) => s.toJson()).toList(),
    if (defaultProjectId != null) 'defaultProjectId': defaultProjectId,
    'experimental': experimental.toJson(),
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final modeName = json['themeMode'] as String?;
    final mode = switch (modeName) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return AppSettings(
      themeMode: mode,
      autoDownloadModels: json['autoDownloadModels'] as bool? ?? true,
      enterToSend: json['enterToSend'] as bool? ?? true,
      showAmbientGlow: json['showAmbientGlow'] as bool? ?? true,
      reducedMotion: json['reducedMotion'] as bool? ?? false,
      showTechnicalDetails: json['showTechnicalDetails'] as bool? ?? false,
      enableCodeExecution: json['enableCodeExecution'] as bool? ?? true,
      enableWebSearch: json['enableWebSearch'] as bool? ?? true,
      enableWebFetch: json['enableWebFetch'] as bool? ?? true,
      enableFileAnalysis: json['enableFileAnalysis'] as bool? ?? true,
      enableDataProcessing: json['enableDataProcessing'] as bool? ?? true,
      confirmSensitiveActions: json['confirmSensitiveActions'] as bool? ?? true,
      contextLengthOverride: json['contextLengthOverride'] as int? ?? 0,
      responseStyle: json['responseStyle'] as String? ?? 'balanced',
      thinkingModeEnabled: json['thinkingModeEnabled'] as bool? ?? false,
      uiScale: ((json['uiScale'] as num?)?.toDouble() ?? 1.0).clamp(0.85, 1.40),
      chatFontScale: ((json['chatFontScale'] as num?)?.toDouble() ?? 1.0).clamp(
        0.85,
        1.50,
      ),
      highContrast: json['highContrast'] as bool? ?? false,
      alwaysShowFocusRings: json['alwaysShowFocusRings'] as bool? ?? false,
      userName: json['userName'] as String? ?? '',
      assistantName: json['assistantName'] as String? ?? 'panda',
      personality: json['personality'] as String? ?? 'friendly',
      tone: json['tone'] as String? ?? 'warm',
      detailLevel: json['detailLevel'] as String? ?? 'balanced',
      preferredLanguage: json['preferredLanguage'] as String? ?? 'auto',
      customInstructions: json['customInstructions'] as String? ?? '',
      memoryEnabled: json['memoryEnabled'] as bool? ?? true,
      activeStyleId: json['activeStyleId'] as String? ?? 'balanced',
      customStyles: (json['customStyles'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(AiStyle.fromJson)
          .toList(),
      defaultProjectId: json['defaultProjectId'] as String?,
      experimental: json['experimental'] is Map<String, dynamic>
          ? ExperimentalFlags.fromJson(
              json['experimental'] as Map<String, dynamic>,
            )
          : const ExperimentalFlags(),
    );
  }
}

/// Builds a concise, human-aligned system prompt combining personalization
/// preferences and only the relevant retrieved local memories.
class PersonalizationPromptBuilder {
  const PersonalizationPromptBuilder._();

  static String build({
    required AppSettings settings,
    required List<MemoryItem> relevantMemories,
    String? projectInstructions,
    String? projectStyleId,
    List<String> authorizedFolders = const [],
    String toolGuidance = '',
  }) {
    final name = settings.assistantName.trim().isEmpty
        ? 'panda'
        : settings.assistantName.trim();
    final style = settings.resolveStyle(overrideStyleId: projectStyleId);

    final buffer = StringBuffer()
      ..writeln(
        'You are $name, a helpful, privacy-first local AI assistant running on the user\'s device. '
        'Respond clearly using markdown (and LaTeX for math) when useful.',
      );

    if (settings.userName.trim().isNotEmpty) {
      buffer.writeln('The user\'s name is ${settings.userName.trim()}.');
    }

    buffer.writeln(
      'Style (${style.name}): personality=${settings.personality}, tone=${style.tone}, length=${style.length}, detail=${style.detailLevel}.',
    );
    if (style.instructions.trim().isNotEmpty) {
      buffer.writeln('Style guidance: ${style.instructions.trim()}');
    }

    if (settings.preferredLanguage != 'auto' &&
        settings.preferredLanguage.trim().isNotEmpty) {
      buffer.writeln('Reply in ${settings.preferredLanguage}.');
    }

    if (settings.customInstructions.trim().isNotEmpty) {
      buffer.writeln(
        'User instructions: ${settings.customInstructions.trim()}',
      );
    }

    if (projectInstructions != null && projectInstructions.trim().isNotEmpty) {
      buffer.writeln(
        '\nProject instructions:\n${projectInstructions.trim()}',
      );
    }

    if (authorizedFolders.isNotEmpty) {
      buffer.writeln(
        '\nAuthorized project folders:\n${authorizedFolders.map((f) => '- $f').join('\n')}',
      );
    }

    if (relevantMemories.isNotEmpty) {
      buffer.writeln('\nRelevant saved memories:');
      for (final m in relevantMemories) {
        buffer.writeln('- (${m.category}) ${m.content}');
      }
    }

    if (toolGuidance.isNotEmpty) {
      buffer.writeln('\n$toolGuidance');
    }

    return buffer.toString().trim();
  }
}
