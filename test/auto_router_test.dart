import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/context/attachment.dart';
import 'package:inline_ai/core/hardware/hardware_profile.dart';
import 'package:inline_ai/core/inference/auto_router.dart';
import 'package:inline_ai/core/inference/inference_engine.dart';
import 'package:inline_ai/core/models/ai_model.dart';
import 'package:inline_ai/core/models/model_catalog.dart';

class _FakeRouterEngine extends InferenceEngine {
  _FakeRouterEngine(this.output);

  final String output;
  String? _loadedPath;

  @override
  String? get loadedModelPath => _loadedPath;

  @override
  Future<void> loadModel(String modelPath, {int contextSize = 4096}) async {
    _loadedPath = modelPath;
  }

  @override
  Stream<String> generate(
    List<InferenceMessage> messages, {
    GenerationOptions options = const GenerationOptions(),
  }) async* {
    yield output;
  }

  @override
  Future<void> stopGeneration() async {}

  @override
  Future<void> unload() async => _loadedPath = null;

  @override
  Future<void> dispose() async {}
}

void main() {
  const recommendation = ModelRecommendation(
    tier: DeviceTier.standard,
    routerModel: ModelCatalog.qwen25_05b,
    fastModel: ModelCatalog.qwen25_3b,
    capableModel: ModelCatalog.qwen25_7b,
    speechModel: ModelCatalog.whisperBase,
  );

  final allInstalled = recommendation.modelIds;

  group('AutoModelRouter', () {
    test('uses fast path when only fast model is installed', () async {
      final router = AutoModelRouter(
        routerEngine: _FakeRouterEngine('CAPABLE'),
        resolveModelPath: (m) async => '/fake/${m.fileName}',
      );
      final decision = await router.decide(
        prompt: 'Write a complex distributed consensus algorithm',
        attachments: const [],
        recommendation: recommendation,
        installedModelIds: {recommendation.fastModel.id},
      );

      expect(decision.model.id, recommendation.fastModel.id);
      expect(decision.tier, AutoRouteTier.fast);
      expect(decision.usedRouterModel, isFalse);
    });

    test('routes to FAST when lightweight router returns FAST', () async {
      final router = AutoModelRouter(
        routerEngine: _FakeRouterEngine('FAST'),
        resolveModelPath: (m) async => '/fake/${m.fileName}',
      );
      final decision = await router.decide(
        prompt: 'Say hi',
        attachments: const [],
        recommendation: recommendation,
        installedModelIds: allInstalled,
      );

      expect(decision.model.id, recommendation.fastModel.id);
      expect(decision.tier, AutoRouteTier.fast);
      expect(decision.usedRouterModel, isTrue);
    });

    test('routes to CAPABLE when lightweight router returns CAPABLE', () async {
      final router = AutoModelRouter(
        routerEngine: _FakeRouterEngine('CAPABLE'),
        resolveModelPath: (m) async => '/fake/${m.fileName}',
      );
      final decision = await router.decide(
        prompt: 'Design a relational schema for multi-tenant billing',
        attachments: const [],
        recommendation: recommendation,
        installedModelIds: allInstalled,
      );

      expect(decision.model.id, recommendation.capableModel.id);
      expect(decision.tier, AutoRouteTier.capable);
      expect(decision.usedRouterModel, isTrue);
    });

    test('falls back to heuristic when router returns ambiguous output',
        () async {
      final router = AutoModelRouter(
        routerEngine: _FakeRouterEngine('MAYBE'),
        resolveModelPath: (m) async => '/fake/${m.fileName}',
      );

      final simple = await router.decide(
        prompt: 'What is the capital of France?',
        attachments: const [],
        recommendation: recommendation,
        installedModelIds: allInstalled,
      );
      expect(simple.tier, AutoRouteTier.fast);
      expect(simple.usedRouterModel, isFalse);

      final complex = await router.decide(
        prompt: 'Please debug this SQL query and explain the performance trade-off',
        attachments: const [],
        recommendation: recommendation,
        installedModelIds: allInstalled,
      );
      expect(complex.tier, AutoRouteTier.capable);
      expect(complex.usedRouterModel, isFalse);
    });

    test('heuristic escalates when folder or multiple files are attached', () {
      final tier = AutoModelRouter.heuristicClassify(
        prompt: 'Look at this',
        attachments: const [
          ChatAttachment(
            id: 'folder:src',
            type: AttachmentType.folder,
            label: 'src',
            path: '/tmp/src',
          ),
        ],
      );
      expect(tier, AutoRouteTier.capable);
    });
  });
}
