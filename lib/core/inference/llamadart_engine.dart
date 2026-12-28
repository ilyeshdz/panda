import 'dart:convert';

import 'package:llamadart/llamadart.dart';

import 'inference_engine.dart';

/// Optimized local `llama.cpp` inference adapter powered by `llamadart`.
///
/// Key optimizations:
/// - Enables Flash Attention + quantized `Q8_0` KV cache (`~50%` lower KV
///   memory footprint with virtually zero quality loss), with automatic safe
///   fallback to `F16` if the backend rejects quantized KV cache.
/// - Enables `useMmap: true`, `kvUnified: true`, full GPU layer offloading
///   (`Metal` on macOS/iOS, `Vulkan`/`CUDA` on desktop), and tuned batch sizes.
/// - Supports native tool calling (`ToolDefinition`) and real reasoning deltas
///   (`delta.thinking`) for compatible models like Qwen3.
class LlamadartEngine implements InferenceEngine {
  LlamadartEngine();

  LlamaEngine? _engine;
  String? _loadedModelPath;
  int? _loadedContextSize;

  @override
  String? get loadedModelPath => _loadedModelPath;

  LlamaEngine _ensureEngine() {
    return _engine ??= LlamaEngine(LlamaBackend());
  }

  @override
  Future<void> loadModel(String modelPath, {int contextSize = 4096}) async {
    if (_loadedModelPath == modelPath &&
        _loadedContextSize == contextSize &&
        (_engine?.isReady ?? false)) {
      return;
    }

    final engine = _ensureEngine();
    if (_loadedModelPath != null) {
      await engine.unloadModel();
      _loadedModelPath = null;
      _loadedContextSize = null;
    }

    final model = LlamaModel(ModelSource.path(modelPath));

    try {
      await engine.setModel(
        model,
        params: ModelParams(
          contextSize: contextSize,
          preferredBackend: GpuBackend.auto,
          gpuLayers: ModelParams.maxGpuLayers,
          flashAttention: FlashAttention.enabled,
          cacheTypeK: KvCacheType.q8_0,
          cacheTypeV: KvCacheType.q8_0,
          kvUnified: true,
          useMmap: true,
          batchSize: 1024,
          microBatchSize: 512,
        ),
      );
    } catch (_) {
      // Safe fallback for backends that do not support Q8_0 KV cache or flash attention.
      await engine.setModel(
        model,
        params: ModelParams(
          contextSize: contextSize,
          preferredBackend: GpuBackend.auto,
          gpuLayers: ModelParams.maxGpuLayers,
          flashAttention: FlashAttention.auto,
          cacheTypeK: KvCacheType.f16,
          cacheTypeV: KvCacheType.f16,
          useMmap: true,
        ),
      );
    }

    _loadedModelPath = modelPath;
    _loadedContextSize = contextSize;
  }

  @override
  Stream<String> generate(
    List<InferenceMessage> messages, {
    GenerationOptions options = const GenerationOptions(),
  }) async* {
    await for (final chunk in generateStructured(messages, options: options)) {
      if (chunk.contentDelta != null && chunk.contentDelta!.isNotEmpty) {
        yield chunk.contentDelta!;
      }
    }
  }

  @override
  Stream<InferenceChunk> generateStructured(
    List<InferenceMessage> messages, {
    GenerationOptions options = const GenerationOptions(),
  }) async* {
    final engine = _engine;
    if (engine == null || !engine.isReady) {
      throw StateError('No local model is loaded.');
    }

    final llamaMessages = _toLlamaMessages(messages);
    final llamaTools = options.tools.isEmpty
        ? null
        : options.tools.map(_toToolDefinition).toList();

    final params = GenerationParams(
      maxTokens: options.maxTokens,
      temp: options.temperature,
      topP: options.topP,
    );

    final stream = engine.create(
      llamaMessages,
      params: params,
      tools: llamaTools,
      toolChoice: llamaTools == null
          ? null
          : (options.forceToolCall ? ToolChoice.required : ToolChoice.auto),
      enableThinking: options.enableThinking,
    );

    await for (final chunk in stream) {
      if (chunk.choices.isEmpty) continue;
      final choice = chunk.choices.first;
      final delta = choice.delta;

      List<ToolCallRequest>? mappedCalls;
      if (delta.toolCalls != null && delta.toolCalls!.isNotEmpty) {
        mappedCalls = delta.toolCalls!.map((tc) {
          final rawArgs = tc.function?.arguments ?? '{}';
          Map<String, dynamic> parsedArgs = const {};
          try {
            final decoded = jsonDecode(rawArgs);
            if (decoded is Map<String, dynamic>) parsedArgs = decoded;
          } catch (_) {}
          return ToolCallRequest(
            id: tc.id ?? 'call_${tc.index}',
            name: tc.function?.name ?? '',
            arguments: parsedArgs,
            rawJson: rawArgs,
          );
        }).toList();
      }

      yield InferenceChunk(
        contentDelta: delta.content,
        thinkingDelta: delta.thinking,
        toolCalls: mappedCalls,
        finishReason: choice.finishReason,
      );
    }
  }

  @override
  Future<List<double>?> embedText(String text) async {
    final engine = _engine;
    if (engine == null || !engine.isReady || !engine.supportsEmbeddings) {
      return null;
    }
    try {
      return await engine.embed(text, normalize: true);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> stopGeneration() async {
    _engine?.cancelGeneration();
  }

  @override
  Future<void> unload() async {
    if (_engine != null && _loadedModelPath != null) {
      await _engine!.unloadModel();
    }
    _loadedModelPath = null;
    _loadedContextSize = null;
  }

  @override
  Future<void> dispose() async {
    final engine = _engine;
    _engine = null;
    _loadedModelPath = null;
    _loadedContextSize = null;
    if (engine != null) {
      await engine.dispose();
    }
  }

  List<LlamaChatMessage> _toLlamaMessages(List<InferenceMessage> messages) {
    final result = <LlamaChatMessage>[];
    for (final msg in messages) {
      switch (msg.role) {
        case ChatRole.system:
          result.add(
            LlamaChatMessage.fromText(
              role: LlamaChatRole.system,
              text: msg.content,
            ),
          );
          break;
        case ChatRole.user:
          result.add(
            LlamaChatMessage.fromText(
              role: LlamaChatRole.user,
              text: msg.content,
            ),
          );
          break;
        case ChatRole.assistant:
          if (msg.toolCalls.isNotEmpty) {
            final parts = <LlamaContentPart>[
              if (msg.content.isNotEmpty) LlamaTextContent(msg.content),
              for (final tc in msg.toolCalls)
                LlamaToolCallContent(
                  id: tc.id,
                  name: tc.name,
                  arguments: tc.arguments,
                  rawJson: tc.rawJson.isNotEmpty
                      ? tc.rawJson
                      : jsonEncode(tc.arguments),
                ),
            ];
            result.add(
              LlamaChatMessage.withContent(
                role: LlamaChatRole.assistant,
                content: parts,
              ),
            );
          } else {
            result.add(
              LlamaChatMessage.fromText(
                role: LlamaChatRole.assistant,
                text: msg.content,
              ),
            );
          }
          break;
        case ChatRole.tool:
          result.add(
            LlamaChatMessage.withContent(
              role: LlamaChatRole.tool,
              content: [
                LlamaToolResultContent(
                  id: msg.toolCallId,
                  name: msg.toolName ?? 'tool',
                  result: msg.content,
                ),
              ],
            ),
          );
          break;
      }
    }
    return result;
  }

  ToolDefinition _toToolDefinition(ToolSpec spec) {
    final params = spec.parameters.map((p) {
      return switch (p.type) {
        'integer' => ToolParam.integer(
          p.name,
          description: p.description,
          required: p.required,
        ),
        'number' => ToolParam.number(
          p.name,
          description: p.description,
          required: p.required,
        ),
        'boolean' => ToolParam.boolean(
          p.name,
          description: p.description,
          required: p.required,
        ),
        'enum' when p.enumValues != null && p.enumValues!.isNotEmpty =>
          ToolParam.enumType(
            p.name,
            values: p.enumValues!,
            description: p.description,
            required: p.required,
          ),
        _ => ToolParam.string(
          p.name,
          description: p.description,
          required: p.required,
        ),
      };
    }).toList();

    return ToolDefinition(
      name: spec.name,
      description: spec.description,
      parameters: params,
    );
  }
}
