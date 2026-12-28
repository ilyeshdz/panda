enum ChatRole { system, user, assistant, tool }

/// A structured tool call requested by a model (native or parsed fallback).
class ToolCallRequest {
  const ToolCallRequest({
    required this.id,
    required this.name,
    required this.arguments,
    this.rawJson = '',
  });

  final String id;
  final String name;
  final Map<String, dynamic> arguments;
  final String rawJson;
}

/// Schema description for a single tool parameter passed to native engines.
class ToolParamSpec {
  const ToolParamSpec({
    required this.name,
    required this.description,
    this.type = 'string',
    this.required = false,
    this.enumValues,
  });

  final String name;
  final String description;
  final String type; // 'string' | 'integer' | 'number' | 'boolean' | 'enum'
  final bool required;
  final List<String>? enumValues;
}

/// Engine-agnostic tool specification sent to native tool-calling models.
class ToolSpec {
  const ToolSpec({
    required this.name,
    required this.description,
    this.parameters = const [],
  });

  final String name;
  final String description;
  final List<ToolParamSpec> parameters;
}

class InferenceMessage {
  const InferenceMessage({
    required this.role,
    required this.content,
    this.toolCalls = const [],
    this.toolCallId,
    this.toolName,
  });

  final ChatRole role;
  final String content;
  final List<ToolCallRequest> toolCalls;
  final String? toolCallId;
  final String? toolName;
}

/// A single streamed fragment emitted by the inference engine.
class InferenceChunk {
  const InferenceChunk({
    this.contentDelta,
    this.thinkingDelta,
    this.toolCalls,
    this.finishReason,
  });

  final String? contentDelta;
  final String? thinkingDelta;
  final List<ToolCallRequest>? toolCalls;
  final String? finishReason;
}

class GenerationOptions {
  const GenerationOptions({
    this.maxTokens = 1536,
    this.temperature = 0.7,
    this.topP = 0.9,
    this.enableThinking = false,
    this.tools = const [],
    this.forceToolCall = false,
  });

  final int maxTokens;
  final double temperature;
  final double topP;
  final bool enableThinking;
  final List<ToolSpec> tools;
  final bool forceToolCall;
}

/// Platform-agnostic interface over the local LLM inference engine.
abstract class InferenceEngine {
  Future<void> loadModel(String modelPath, {int contextSize = 4096});
  String? get loadedModelPath;

  Stream<String> generate(
    List<InferenceMessage> messages, {
    GenerationOptions options = const GenerationOptions(),
  });

  /// Streams structured chunks including thinking traces and native tool calls.
  Stream<InferenceChunk> generateStructured(
    List<InferenceMessage> messages, {
    GenerationOptions options = const GenerationOptions(),
  }) async* {
    await for (final text in generate(messages, options: options)) {
      yield InferenceChunk(contentDelta: text);
    }
  }

  /// Optional local embedding support for semantic memory retrieval.
  Future<List<double>?> embedText(String text) async => null;

  Future<void> stopGeneration();
  Future<void> unload();
  Future<void> dispose();
}
