import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/events/generation_event.dart';
import 'package:inline_ai/core/inference/inference_engine.dart';
import 'package:inline_ai/core/tools/inline_tool.dart';
import 'package:inline_ai/core/tools/tool_models.dart';
import 'package:inline_ai/core/tools/tool_orchestrator.dart';
import 'package:inline_ai/features/settings/settings_model.dart';

class _FakeToolCallingEngine implements InferenceEngine {
  int turnCount = 0;
  List<InferenceMessage> lastMessages = const [];

  @override
  String? get loadedModelPath => '/fake/qwen3.gguf';

  @override
  Future<void> loadModel(String modelPath, {int contextSize = 4096}) async {}

  @override
  Stream<String> generate(
    List<InferenceMessage> messages, {
    GenerationOptions options = const GenerationOptions(),
  }) async* {}

  @override
  Stream<InferenceChunk> generateStructured(
    List<InferenceMessage> messages, {
    GenerationOptions options = const GenerationOptions(),
  }) async* {
    lastMessages = messages;
    turnCount++;
    if (turnCount == 1) {
      yield const InferenceChunk(thinkingDelta: 'I should search for this.');
      yield const InferenceChunk(
        toolCalls: [
          ToolCallRequest(
            id: 'call_1',
            name: 'web_search',
            arguments: {'query': 'panda open source'},
          ),
        ],
      );
    } else {
      yield const InferenceChunk(
        contentDelta: 'Based on search results, Panda is open source.',
      );
    }
  }

  @override
  Future<List<double>?> embedText(String text) async => null;

  @override
  Future<void> stopGeneration() async {}

  @override
  Future<void> unload() async {}

  @override
  Future<void> dispose() async {}
}

class _FakeSearchTool implements InlineTool {
  @override
  String get id => 'web_search';

  @override
  String get name => 'Web search';

  @override
  String get description => 'Fake search';

  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.searchingWeb;

  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) async {
    return ToolExecutionRecord(
      toolId: id,
      toolName: name,
      summary: 'Found 1 result',
      output: 'Panda is GPL-3.0 licensed.',
      succeeded: true,
      durationMs: 12,
      query: args['query'] as String?,
      sources: const [
        WebSource(
          title: 'Panda GitHub',
          url: 'https://example.com/panda',
          snippet: 'Open source local AI.',
        ),
      ],
    );
  }
}

void main() {
  test('multi-round native tool loop emits structured events and re-injects results', () async {
    final engine = _FakeToolCallingEngine();
    final orchestrator = ToolOrchestrator(webSearchTool: _FakeSearchTool());
    final events = <GenerationEvent>[];

    final result = await orchestrator.runToolLoop(
      engine: engine,
      initialMessages: const [
        InferenceMessage(role: ChatRole.user, content: 'Tell me about Panda'),
      ],
      settings: const AppSettings(),
      contextTokens: 4096,
      enableThinking: true,
      useNativeTools: true,
      onEvent: events.add,
    );

    expect(engine.turnCount, 2);
    expect(
      engine.lastMessages.any(
        (m) => m.role == ChatRole.tool && m.content.contains('GPL-3.0'),
      ),
      isTrue,
    );
    expect(result.reasoningText, contains('I should search'));
    expect(result.reasoningDurationMs, isNotNull);
    expect(result.sources.single.domain, 'example.com');
    expect(result.text, contains('Panda is open source'));

    final types = events.map((e) => e.type).toList();
    expect(types, contains('reasoning.started'));
    expect(types, contains('reasoning.completed'));
    expect(types, contains('search.started'));
    expect(types, contains('search.completed'));
    expect(types, contains('source.discovered'));
    expect(types, contains('tool.completed'));
    expect(types, contains('response.completed'));
  });
}
