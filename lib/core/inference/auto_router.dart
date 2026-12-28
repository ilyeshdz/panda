import '../context/attachment.dart';
import '../models/ai_model.dart';
import 'inference_engine.dart';

enum AutoRouteTier {
  fast('Fast'),
  capable('Deep');

  const AutoRouteTier(this.label);

  final String label;
}

class RouteDecision {
  const RouteDecision({
    required this.model,
    required this.tier,
    required this.usedRouterModel,
    required this.reason,
  });

  final AiModel model;
  final AutoRouteTier tier;
  final bool usedRouterModel;
  final String reason;
}

typedef ModelPathResolver = Future<String?> Function(AiModel model);

/// Automatically chooses between the fast and capable local models.
///
/// When both chat models and the lightweight router model are installed, the
/// router model makes a single tiny classification call (`FAST` or `CAPABLE`).
/// Otherwise, a clean deterministic heuristic keeps Auto mode responsive and
/// reliable.
class AutoModelRouter {
  const AutoModelRouter({
    this.routerEngine,
    this.resolveModelPath,
  });

  final InferenceEngine? routerEngine;
  final ModelPathResolver? resolveModelPath;

  static const String _routerSystemPrompt =
      'You are a prompt router. Classify whether the user request is simple '
      'enough for a small FAST model or needs a more CAPABLE model for coding, '
      'deep reasoning, math, architecture, multi-step analysis, or reviewing '
      'large attached files. Respond with exactly one word: FAST or CAPABLE.';

  Future<RouteDecision> decide({
    required String prompt,
    required List<ChatAttachment> attachments,
    required ModelRecommendation recommendation,
    required Set<String> installedModelIds,
    bool preferReasoning = false,
  }) async {
    final hasFast = installedModelIds.contains(recommendation.fastModel.id);
    final hasCapable = installedModelIds.contains(
      recommendation.capableModel.id,
    );

    if (preferReasoning && hasCapable && recommendation.capableModel.supportsReasoning) {
      return RouteDecision(
        model: recommendation.capableModel,
        tier: AutoRouteTier.capable,
        usedRouterModel: false,
        reason: 'Thinking mode prefers the most capable reasoning model.',
      );
    }

    if (hasFast && !hasCapable) {
      return RouteDecision(
        model: recommendation.fastModel,
        tier: AutoRouteTier.fast,
        usedRouterModel: false,
        reason: 'Only the fast model is installed.',
      );
    }

    if (hasCapable && !hasFast) {
      return RouteDecision(
        model: recommendation.capableModel,
        tier: AutoRouteTier.capable,
        usedRouterModel: false,
        reason: 'Only the capable model is installed.',
      );
    }

    if (!hasFast && !hasCapable) {
      throw StateError('No chat models are installed yet.');
    }

    final hasRouter = installedModelIds.contains(recommendation.routerModel.id);
    if (hasRouter && routerEngine != null && resolveModelPath != null) {
      final routerTier = await _classifyWithRouterModel(
        routerModel: recommendation.routerModel,
        prompt: prompt,
        attachments: attachments,
      );
      if (routerTier != null) {
        return RouteDecision(
          model: routerTier == AutoRouteTier.capable
              ? recommendation.capableModel
              : recommendation.fastModel,
          tier: routerTier,
          usedRouterModel: true,
          reason: routerTier == AutoRouteTier.capable
              ? 'Router selected the capable model for a complex request.'
              : 'Router selected the fast model for a straightforward request.',
        );
      }
    }

    final fallbackTier = heuristicClassify(
      prompt: prompt,
      attachments: attachments,
    );
    return RouteDecision(
      model: fallbackTier == AutoRouteTier.capable
          ? recommendation.capableModel
          : recommendation.fastModel,
      tier: fallbackTier,
      usedRouterModel: false,
      reason: fallbackTier == AutoRouteTier.capable
          ? 'Detected a complex request or attached context.'
          : 'Detected a quick everyday request.',
    );
  }

  Future<AutoRouteTier?> _classifyWithRouterModel({
    required AiModel routerModel,
    required String prompt,
    required List<ChatAttachment> attachments,
  }) async {
    try {
      final path = await resolveModelPath!(routerModel);
      if (path == null) return null;

      await routerEngine!.loadModel(
        path,
        contextSize: routerModel.contextLength,
      );

      final attachmentSummary = attachments.isEmpty
          ? 'None'
          : attachments.map((a) => '${a.type.name}: ${a.label}').join(', ');

      final buffer = StringBuffer();
      final stream = routerEngine!.generate(
        [
          const InferenceMessage(
            role: ChatRole.system,
            content: _routerSystemPrompt,
          ),
          InferenceMessage(
            role: ChatRole.user,
            content:
                'Attachments: $attachmentSummary\nRequest: ${prompt.trim()}',
          ),
        ],
        options: const GenerationOptions(
          maxTokens: 6,
          temperature: 0.0,
          topP: 1.0,
        ),
      );

      await for (final token in stream) {
        buffer.write(token);
      }

      return parseRouterOutput(buffer.toString());
    } catch (_) {
      return null;
    }
  }

  /// Parses the raw classification text emitted by the lightweight router.
  static AutoRouteTier? parseRouterOutput(String raw) {
    final normalized = raw.trim().toUpperCase();
    if (normalized.contains('CAPABLE')) return AutoRouteTier.capable;
    if (normalized.contains('FAST')) return AutoRouteTier.fast;
    return null;
  }

  /// Deterministic fallback when the router model isn't installed or returns
  /// an unexpected response.
  static AutoRouteTier heuristicClassify({
    required String prompt,
    required List<ChatAttachment> attachments,
  }) {
    final lower = prompt.toLowerCase();

    final hasReviewAction = attachments.any(
      (a) => a.type == AttachmentType.action && a.actionId == 'review-code',
    );
    if (hasReviewAction) return AutoRouteTier.capable;

    final hasFolder = attachments.any((a) => a.type == AttachmentType.folder);
    final fileCount =
        attachments.where((a) => a.type == AttachmentType.file).length;
    if (hasFolder || fileCount >= 2) return AutoRouteTier.capable;

    if (prompt.length >= 280) return AutoRouteTier.capable;

    const complexCues = [
      'debug',
      'refactor',
      'architect',
      'algorithm',
      'implement',
      'proof',
      'equation',
      'derivative',
      'integral',
      'trade-off',
      'tradeoff',
      'compare',
      'analyze',
      'analyse',
      'security',
      'vulnerability',
      'performance',
      'sql',
      'regex',
      'typescript',
      'python',
      'rust',
      'flutter',
      'dart',
      'function',
      'class ',
      '```',
      'step by step',
    ];

    for (final cue in complexCues) {
      if (lower.contains(cue)) return AutoRouteTier.capable;
    }

    return AutoRouteTier.fast;
  }
}
