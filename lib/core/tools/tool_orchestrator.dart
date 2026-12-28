import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../features/settings/settings_model.dart';
import '../context/attachment.dart';
import '../context/context_reader.dart';
import '../events/generation_event.dart';
import '../inference/context_budget.dart';
import '../inference/inference_engine.dart';
import 'builtin/code_execution_tool.dart';
import 'builtin/data_processing_tool.dart';
import 'builtin/file_analysis_tool.dart';
import 'builtin/memory_tools.dart';
import 'builtin/web_fetch_tool.dart';
import 'builtin/web_search_tool.dart';
import 'builtin/workspace_file_tools.dart';
import 'inline_tool.dart';
import 'tool_models.dart';
import 'tool_registry.dart';

const _uuid = Uuid();

typedef ToolPhaseCallback = void Function(ChatActivityPhase phase, String? detail);
typedef ToolApprovalCallback = Future<bool> Function(PendingToolApproval approval);
typedef GenerationEventCallback = void Function(GenerationEvent event);
typedef ToolRecordCallback = void Function(ToolExecutionRecord record);

/// Result of running automatic tools before passing context to the local LLM.
class ToolContextBundle {
  const ToolContextBundle({
    required this.enrichedPrompt,
    required this.records,
  });

  final String enrichedPrompt;
  final List<ToolExecutionRecord> records;
}

/// Final result produced by the multi-round native tool-calling loop.
class AgentTurnResult {
  const AgentTurnResult({
    required this.text,
    required this.reasoningText,
    required this.reasoningDurationMs,
    required this.records,
    required this.sources,
  });

  final String text;
  final String? reasoningText;
  final int? reasoningDurationMs;
  final List<ToolExecutionRecord> records;
  final List<WebSource> sources;
}

/// Orchestrates BOTH:
/// 1. Proactive direct tool preparation (attached files, URLs, inline CSV/JSON,
///    explicit search/code requests), AND
/// 2. Multi-round native tool calling (`delta.toolCalls` + fallback
///    `<tool_call>` JSON blocks) with real-time `preparing` → `running` →
///    `succeeded`/`failed`/`cancelled` updates completely independent of Thinking.
class ToolOrchestrator {
  ToolOrchestrator({
    InlineTool? webSearchTool,
    InlineTool? webFetchTool,
    InlineTool? codeExecutionTool,
    InlineTool? dataProcessingTool,
    InlineTool? fileAnalysisTool,
    this.memorySearchTool,
    this.memoryCreateTool,
    this.memoryUpdateTool,
    this.memoryDeleteTool,
    ContextReader? contextReader,
  }) : webSearchTool = webSearchTool ?? WebSearchTool(),
       webFetchTool = webFetchTool ?? WebFetchTool(),
       codeExecutionTool = codeExecutionTool ?? const CodeExecutionTool(),
       dataProcessingTool = dataProcessingTool ?? const DataProcessingTool(),
       fileAnalysisTool =
           fileAnalysisTool ??
           FileAnalysisTool(reader: contextReader ?? const ContextReader()),
       _contextReader = contextReader ?? const ContextReader();

  final InlineTool webSearchTool;
  final InlineTool webFetchTool;
  final InlineTool codeExecutionTool;
  final InlineTool dataProcessingTool;
  final InlineTool fileAnalysisTool;
  final MemorySearchTool? memorySearchTool;
  final MemoryCreateTool? memoryCreateTool;
  final MemoryUpdateTool? memoryUpdateTool;
  final MemoryDeleteTool? memoryDeleteTool;
  final ContextReader _contextReader;

  Future<ToolContextBundle> prepareContext({
    required String prompt,
    required List<ChatAttachment> attachments,
    required AppSettings settings,
    List<String> authorizedFolders = const [],
    ToolPhaseCallback? onPhase,
    ToolApprovalCallback? onApprovalRequired,
    GenerationEventCallback? onEvent,
    ToolRecordCallback? onToolRecordUpdate,
  }) async {
    final records = <ToolExecutionRecord>[];
    final contextSections = <String>[];

    // 1. Attached skill / action instructions.
    for (final action in attachments.where(
      (a) => a.type == AttachmentType.action,
    )) {
      if (action.promptInstruction != null &&
          action.promptInstruction!.isNotEmpty) {
        contextSections.add(
          '[Action ${action.label}]: ${action.promptInstruction}',
        );
      }
    }

    // 2. Analyze attached files and folders.
    final fileAttachments = attachments
        .where((a) => a.type != AttachmentType.action)
        .toList();
    if (fileAttachments.isNotEmpty) {
      if (settings.enableFileAnalysis) {
        onPhase?.call(
          ChatActivityPhase.analyzingFiles,
          'Reading ${fileAttachments.length} attached item${fileAttachments.length == 1 ? '' : 's'}',
        );
        final record = await _runAndEmit(
          fileAnalysisTool,
          {'attachments': fileAttachments, 'prompt': ''},
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );
        records.add(record);
        if (record.output.isNotEmpty) contextSections.add(record.output);
      } else {
        final fallback = await _contextReader.buildUserPrompt(
          prompt: '',
          attachments: fileAttachments,
        );
        if (fallback.isNotEmpty) contextSections.add(fallback);
      }
    }

    // 3. Unattached local path mentioned in prompt (requires approval unless authorized).
    final sensitivePath = _detectUnattachedPath(prompt);
    if (sensitivePath != null &&
        settings.enableFileAnalysis &&
        !isPathWithinAuthorizedRoots(sensitivePath, authorizedFolders) &&
        settings.confirmSensitiveActions &&
        onApprovalRequired != null) {
      final approval = PendingToolApproval(
        id: _uuid.v4(),
        toolId: fileAnalysisTool.id,
        toolName: 'Read local path',
        description:
            'Panda wants to read a file or folder mentioned in your message.',
        targetSummary: sensitivePath,
      );
      final approved = await onApprovalRequired(approval);
      if (approved) {
        onPhase?.call(ChatActivityPhase.analyzingFiles, sensitivePath);
        final record = await _runAndEmit(
          fileAnalysisTool,
          {
            'attachments': [
              ChatAttachment(
                id: 'approved:$sensitivePath',
                type: AttachmentType.file,
                label: sensitivePath.split('/').last,
                path: sensitivePath,
              ),
            ],
            'prompt': '',
          },
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );
        records.add(record);
        if (record.output.isNotEmpty) contextSections.add(record.output);
      }
    }

    // 4. Read URL found directly in the prompt.
    final url = _extractFirstUrl(prompt);
    if (url != null && settings.enableWebFetch) {
      onPhase?.call(ChatActivityPhase.readingWebPage, url);
      final record = await _runAndEmit(
        webFetchTool,
        {'url': url},
        onEvent: onEvent,
        onToolRecordUpdate: onToolRecordUpdate,
      );
      records.add(record);
      if (record.succeeded && record.output.isNotEmpty) {
        contextSections.add(record.output);
      }
    }

    // 5. Proactive factual web search (people, entities, facts, news, questions).
    final needsWebSearch =
        url == null &&
        (attachments.any((a) => a.actionId == 'web-research') ||
            shouldAutoWebSearch(prompt, attachments: fileAttachments));
    if (needsWebSearch && settings.enableWebSearch) {
      onPhase?.call(ChatActivityPhase.searchingWeb, prompt);
      final record = await _runAndEmit(
        webSearchTool,
        {'query': prompt},
        onEvent: onEvent,
        onToolRecordUpdate: onToolRecordUpdate,
      );
      records.add(record);
      if (record.succeeded && record.output.isNotEmpty) {
        contextSections.add(record.output);
      }
    }

    // 6. Inline structured CSV/JSON data analysis.
    final inlineData = _extractInlineStructuredData(prompt);
    if (inlineData != null && settings.enableDataProcessing) {
      onPhase?.call(ChatActivityPhase.processingData, 'Analyzing data');
      final record = await _runAndEmit(
        dataProcessingTool,
        {'data': inlineData, 'label': 'Inline data'},
        onEvent: onEvent,
        onToolRecordUpdate: onToolRecordUpdate,
      );
      records.add(record);
      if (record.succeeded && record.output.isNotEmpty) {
        contextSections.add(record.output);
      }
    }

    // 7. Explicit sandboxed code execution or arithmetic calculation.
    final codeSnippet = _extractRunnableCode(prompt);
    if (codeSnippet != null && settings.enableCodeExecution) {
      onPhase?.call(
        ChatActivityPhase.runningCode,
        codeSnippet.language == 'math' ? 'Calculating' : codeSnippet.language,
      );
      final record = await _runAndEmit(
        codeExecutionTool,
        {'language': codeSnippet.language, 'code': codeSnippet.code},
        onEvent: onEvent,
        onToolRecordUpdate: onToolRecordUpdate,
      );
      records.add(record);
      if (record.output.isNotEmpty) {
        contextSections.add(
          '[Tool result · ${record.toolName} (${record.summary})]:\n${record.output}',
        );
      }
    }

    if (contextSections.isEmpty) {
      return ToolContextBundle(enrichedPrompt: prompt, records: records);
    }
    return ToolContextBundle(
      enrichedPrompt: '${contextSections.join('\n\n')}\n\nUser request:\n$prompt',
      records: records,
    );
  }

  /// Executes a multi-round native tool-calling loop with real-time events.
  Future<AgentTurnResult> runToolLoop({
    required InferenceEngine engine,
    required List<InferenceMessage> initialMessages,
    required AppSettings settings,
    required int contextTokens,
    required bool enableThinking,
    required bool useNativeTools,
    List<String> authorizedFolders = const [],
    List<ToolExecutionRecord> initialRecords = const [],
    int maxRounds = 4,
    bool Function()? isCancelled,
    ToolPhaseCallback? onPhase,
    ToolApprovalCallback? onApprovalRequired,
    GenerationEventCallback? onEvent,
    ToolRecordCallback? onToolRecordUpdate,
  }) async {
    final toolSpecs = useNativeTools
        ? ToolRegistry.activeToolSpecs(
            settings,
            hasAuthorizedFolders: authorizedFolders.isNotEmpty,
          )
        : const <ToolSpec>[];
    final records = <ToolExecutionRecord>[...initialRecords];
    final sources = <WebSource>[
      for (final r in initialRecords) ...r.sources,
    ];
    final seenCallKeys = <String>{};
    final conversation = List<InferenceMessage>.from(initialMessages);

    final reasoningBuffer = StringBuffer();
    var reasoningStarted = false;
    DateTime? reasoningStartTime;
    int? reasoningDurationMs;

    String finalText = '';

    for (var round = 0; round < maxRounds; round++) {
      if (isCancelled?.call() == true) break;

      final trimmedMessages = trimMessagesToContextBudget(
        conversation,
        contextTokens: contextTokens,
      );

      final roundText = StringBuffer();
      final nativeToolCalls = <ToolCallRequest>[];

      await for (final chunk in engine.generateStructured(
        trimmedMessages,
        options: GenerationOptions(
          temperature: settings.temperature,
          enableThinking: enableThinking,
          tools: toolSpecs,
        ),
      )) {
        if (isCancelled?.call() == true) break;

        if (chunk.thinkingDelta != null && chunk.thinkingDelta!.isNotEmpty) {
          if (!reasoningStarted) {
            reasoningStarted = true;
            reasoningStartTime = DateTime.now();
            onPhase?.call(ChatActivityPhase.thinking, null);
            onEvent?.call(const ReasoningStartedEvent());
          }
          reasoningBuffer.write(chunk.thinkingDelta);
          onEvent?.call(ReasoningDeltaEvent(chunk.thinkingDelta!));
        }

        if (chunk.toolCalls != null && chunk.toolCalls!.isNotEmpty) {
          nativeToolCalls.addAll(chunk.toolCalls!);
        }

        if (chunk.contentDelta != null && chunk.contentDelta!.isNotEmpty) {
          if (reasoningStarted && reasoningDurationMs == null) {
            reasoningDurationMs =
                DateTime.now().difference(reasoningStartTime!).inMilliseconds;
            onEvent?.call(
              ReasoningCompletedEvent(durationMs: reasoningDurationMs),
            );
          }
          roundText.write(chunk.contentDelta);
          onEvent?.call(ResponseDeltaEvent(chunk.contentDelta!));
        }
      }

      if (reasoningStarted && reasoningDurationMs == null) {
        reasoningDurationMs =
            DateTime.now().difference(reasoningStartTime!).inMilliseconds;
        onEvent?.call(
          ReasoningCompletedEvent(durationMs: reasoningDurationMs),
        );
      }

      final emittedText = roundText.toString();

      final pendingCalls = <ToolCallRequest>[...nativeToolCalls];
      if (pendingCalls.isEmpty) {
        final parsed = parseModelToolCall(emittedText);
        if (parsed != null) {
          pendingCalls.add(
            ToolCallRequest(
              id: 'fallback_${_uuid.v4()}',
              name: parsed.toolId,
              arguments: parsed.args,
              rawJson: jsonEncode(parsed.args),
            ),
          );
        }
      }

      if (pendingCalls.isEmpty || isCancelled?.call() == true) {
        finalText = emittedText;
        break;
      }

      conversation.add(
        InferenceMessage(
          role: ChatRole.assistant,
          content: nativeToolCalls.isEmpty ? '' : emittedText,
          toolCalls: pendingCalls,
        ),
      );

      var executedAny = false;
      for (final call in pendingCalls) {
        if (isCancelled?.call() == true) break;
        final callKey = '${call.name}:${jsonEncode(call.arguments)}';
        if (seenCallKeys.contains(callKey)) continue;
        seenCallKeys.add(callKey);
        executedAny = true;

        final record = await executeNamedTool(
          name: call.name,
          arguments: call.arguments,
          settings: settings,
          authorizedFolders: authorizedFolders,
          isCancelled: isCancelled,
          onPhase: onPhase,
          onApprovalRequired: onApprovalRequired,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );
        records.add(record);
        sources.addAll(record.sources);

        conversation.add(
          InferenceMessage(
            role: ChatRole.tool,
            content: record.output.isNotEmpty ? record.output : record.summary,
            toolCallId: call.id,
            toolName: call.name,
          ),
        );
      }

      if (!executedAny) {
        finalText = emittedText;
        break;
      }

      onPhase?.call(ChatActivityPhase.preparingResponse, null);
    }

    onEvent?.call(const ResponseCompletedEvent());

    return AgentTurnResult(
      text: finalText,
      reasoningText: reasoningBuffer.isNotEmpty
          ? reasoningBuffer.toString().trim()
          : null,
      reasoningDurationMs: reasoningDurationMs,
      records: records,
      sources: _dedupeSources(sources),
    );
  }

  /// Dispatches a named tool call from native tool calling or fallback JSON.
  Future<ToolExecutionRecord> executeNamedTool({
    required String name,
    required Map<String, dynamic> arguments,
    required AppSettings settings,
    List<String> authorizedFolders = const [],
    bool Function()? isCancelled,
    ToolPhaseCallback? onPhase,
    ToolApprovalCallback? onApprovalRequired,
    GenerationEventCallback? onEvent,
    ToolRecordCallback? onToolRecordUpdate,
  }) async {
    switch (name) {
      case 'web_search':
        if (!settings.enableWebSearch) {
          return _disabledRecord(name, 'Web search is disabled in Settings.');
        }
        onPhase?.call(
          ChatActivityPhase.searchingWeb,
          arguments['query'] as String?,
        );
        return _runAndEmit(
          webSearchTool,
          arguments,
          isCancelled: isCancelled,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'web_browse':
      case 'web_fetch':
        if (!settings.enableWebFetch) {
          return _disabledRecord(
            name,
            'Web page reader is disabled in Settings.',
          );
        }
        onPhase?.call(
          ChatActivityPhase.readingWebPage,
          arguments['url'] as String?,
        );
        return _runAndEmit(
          webFetchTool,
          arguments,
          isCancelled: isCancelled,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'run_code':
      case 'code_execution':
        if (!settings.enableCodeExecution) {
          return _disabledRecord(
            name,
            'Code execution is disabled in Settings.',
          );
        }
        onPhase?.call(
          ChatActivityPhase.runningCode,
          arguments['language'] as String?,
        );
        return _runAndEmit(
          codeExecutionTool,
          arguments,
          isCancelled: isCancelled,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'analyze_data':
      case 'data_processing':
        if (!settings.enableDataProcessing) {
          return _disabledRecord(
            name,
            'Data processing is disabled in Settings.',
          );
        }
        onPhase?.call(ChatActivityPhase.processingData, null);
        return _runAndEmit(
          dataProcessingTool,
          arguments,
          isCancelled: isCancelled,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'list_directory':
        if (!settings.enableFileAnalysis) {
          return _disabledRecord(name, 'File analysis is disabled.');
        }
        onPhase?.call(ChatActivityPhase.analyzingFiles, 'Listing folder');
        return _runAndEmit(
          WorkspaceListDirectoryTool(authorizedFolders),
          arguments,
          isCancelled: isCancelled,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'search_files':
        if (!settings.enableFileAnalysis) {
          return _disabledRecord(name, 'File analysis is disabled.');
        }
        onPhase?.call(
          ChatActivityPhase.analyzingFiles,
          arguments['query'] as String?,
        );
        return _runAndEmit(
          WorkspaceSearchFilesTool(authorizedFolders),
          arguments,
          isCancelled: isCancelled,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'read_file':
        if (!settings.enableFileAnalysis) {
          return _disabledRecord(name, 'File analysis is disabled.');
        }
        onPhase?.call(
          ChatActivityPhase.analyzingFiles,
          arguments['path'] as String?,
        );
        return _runAndEmit(
          WorkspaceReadFileTool(authorizedFolders),
          arguments,
          isCancelled: isCancelled,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'create_file':
        return _runSensitiveWorkspaceTool(
          WorkspaceCreateFileTool(authorizedFolders),
          arguments,
          description: 'Panda wants to create a new file in your project.',
          targetSummary: arguments['path'] as String? ?? '',
          settings: settings,
          isCancelled: isCancelled,
          onPhase: onPhase,
          onApprovalRequired: onApprovalRequired,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'edit_file':
        return _runSensitiveWorkspaceTool(
          WorkspaceEditFileTool(authorizedFolders),
          arguments,
          description: 'Panda wants to edit a file in your project.',
          targetSummary: arguments['path'] as String? ?? '',
          settings: settings,
          isCancelled: isCancelled,
          onPhase: onPhase,
          onApprovalRequired: onApprovalRequired,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'create_directory':
        return _runSensitiveWorkspaceTool(
          WorkspaceCreateDirectoryTool(authorizedFolders),
          arguments,
          description: 'Panda wants to create a new folder in your project.',
          targetSummary: arguments['path'] as String? ?? '',
          settings: settings,
          isCancelled: isCancelled,
          onPhase: onPhase,
          onApprovalRequired: onApprovalRequired,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'read_local_file':
      case 'file_analysis':
        if (!settings.enableFileAnalysis) {
          return _disabledRecord(
            name,
            'File analysis is disabled in Settings.',
          );
        }
        final path = (arguments['path'] as String? ?? '').trim();
        if (settings.confirmSensitiveActions &&
            !isPathWithinAuthorizedRoots(path, authorizedFolders) &&
            onApprovalRequired != null) {
          final approved = await onApprovalRequired(
            PendingToolApproval(
              id: _uuid.v4(),
              toolId: 'file_analysis',
              toolName: 'Read local file',
              description: 'Panda requested access to a file on your computer.',
              targetSummary: path,
            ),
          );
          if (!approved) {
            return ToolExecutionRecord(
              toolId: 'file_analysis',
              toolName: 'File analysis',
              summary: 'Cancelled',
              output: 'User denied permission to read $path.',
              succeeded: false,
              status: ToolExecutionStatus.cancelled,
              durationMs: 0,
            );
          }
        }
        onPhase?.call(ChatActivityPhase.analyzingFiles, path);
        return _runAndEmit(
          fileAnalysisTool,
          {
            'attachments': [
              ChatAttachment(
                id: 'tool:$path',
                type: AttachmentType.file,
                label: path.split('/').last,
                path: path,
              ),
            ],
            'prompt': '',
          },
          isCancelled: isCancelled,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'memory_search':
        if (!settings.memoryEnabled || memorySearchTool == null) {
          return _disabledRecord(name, 'Memory is disabled.');
        }
        onPhase?.call(ChatActivityPhase.updatingMemory, 'Checking memory');
        return _runAndEmit(
          memorySearchTool!,
          arguments,
          isCancelled: isCancelled,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'memory_create':
        if (!settings.memoryEnabled || memoryCreateTool == null) {
          return _disabledRecord(name, 'Memory is disabled.');
        }
        onPhase?.call(ChatActivityPhase.updatingMemory, 'Saving memory');
        return _runAndEmit(
          memoryCreateTool!,
          arguments,
          isCancelled: isCancelled,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'memory_update':
        if (!settings.memoryEnabled || memoryUpdateTool == null) {
          return _disabledRecord(name, 'Memory is disabled.');
        }
        onPhase?.call(ChatActivityPhase.updatingMemory, 'Updating memory');
        return _runAndEmit(
          memoryUpdateTool!,
          arguments,
          isCancelled: isCancelled,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      case 'memory_delete':
        if (!settings.memoryEnabled || memoryDeleteTool == null) {
          return _disabledRecord(name, 'Memory is disabled.');
        }
        onPhase?.call(ChatActivityPhase.updatingMemory, 'Removing memory');
        return _runAndEmit(
          memoryDeleteTool!,
          arguments,
          isCancelled: isCancelled,
          onEvent: onEvent,
          onToolRecordUpdate: onToolRecordUpdate,
        );

      default:
        return ToolExecutionRecord(
          toolId: name,
          toolName: name,
          summary: 'Unknown tool "$name"',
          output: 'Tool "$name" is not registered.',
          succeeded: false,
          status: ToolExecutionStatus.failed,
          durationMs: 0,
        );
    }
  }

  Future<ToolExecutionRecord> _runSensitiveWorkspaceTool(
    InlineTool tool,
    Map<String, dynamic> arguments, {
    required String description,
    required String targetSummary,
    required AppSettings settings,
    bool Function()? isCancelled,
    ToolPhaseCallback? onPhase,
    ToolApprovalCallback? onApprovalRequired,
    GenerationEventCallback? onEvent,
    ToolRecordCallback? onToolRecordUpdate,
  }) async {
    if (!settings.enableFileAnalysis) {
      return _disabledRecord(tool.id, 'File tools are disabled in Settings.');
    }
    if (settings.confirmSensitiveActions && onApprovalRequired != null) {
      final approved = await onApprovalRequired(
        PendingToolApproval(
          id: _uuid.v4(),
          toolId: tool.id,
          toolName: tool.name,
          description: description,
          targetSummary: targetSummary,
        ),
      );
      if (!approved) {
        final cancelled = ToolExecutionRecord(
          callId: _uuid.v4(),
          toolId: tool.id,
          toolName: tool.name,
          summary: 'Cancelled by user',
          output: 'User denied permission for ${tool.name} on $targetSummary.',
          succeeded: false,
          status: ToolExecutionStatus.cancelled,
          durationMs: 0,
          query: targetSummary,
        );
        onToolRecordUpdate?.call(cancelled);
        return cancelled;
      }
    }
    onPhase?.call(tool.activityPhase, targetSummary);
    return _runAndEmit(
      tool,
      arguments,
      isCancelled: isCancelled,
      onEvent: onEvent,
      onToolRecordUpdate: onToolRecordUpdate,
    );
  }

  Future<ToolExecutionRecord> _runAndEmit(
    InlineTool tool,
    Map<String, dynamic> args, {
    bool Function()? isCancelled,
    GenerationEventCallback? onEvent,
    ToolRecordCallback? onToolRecordUpdate,
  }) async {
    final callId = _uuid.v4();
    final queryLabel = args['query'] as String? ?? args['url'] as String? ?? args['path'] as String?;

    // 1. Immediate preparing state
    final preparingRecord = ToolExecutionRecord(
      callId: callId,
      toolId: tool.id,
      toolName: tool.name,
      summary: 'Preparing ${tool.name.toLowerCase()}…',
      output: '',
      succeeded: true,
      status: ToolExecutionStatus.preparing,
      durationMs: 0,
      query: queryLabel,
      code: args['code'] as String?,
      language: args['language'] as String?,
    );
    onToolRecordUpdate?.call(preparingRecord);
    onEvent?.call(
      ToolStartedEvent(
        toolId: tool.id,
        toolName: tool.name,
        summary: preparingRecord.summary,
      ),
    );

    if (isCancelled?.call() == true) {
      final cancelled = preparingRecord.copyWith(
        summary: 'Cancelled',
        succeeded: false,
        status: ToolExecutionStatus.cancelled,
      );
      onToolRecordUpdate?.call(cancelled);
      return cancelled;
    }

    // 2. Immediate running state (independent of Thinking phase!)
    final runningRecord = preparingRecord.copyWith(
      summary: tool.id == 'web_search' && queryLabel != null
          ? 'Searching "$queryLabel"…'
          : (tool.id == 'code_execution'
                ? 'Running code…'
                : 'Running ${tool.name.toLowerCase()}…'),
      status: ToolExecutionStatus.running,
    );
    onToolRecordUpdate?.call(runningRecord);

    if (tool.id == 'web_search') {
      onEvent?.call(
        SearchStartedEvent(query: (args['query'] as String? ?? '').trim()),
      );
    } else if (tool.id == 'code_execution') {
      onEvent?.call(
        CodeExecutionStartedEvent(
          language: (args['language'] as String? ?? 'python').trim(),
          code: args['code'] as String? ?? '',
        ),
      );
    }

    final rawRecord = await tool.execute(args);
    final finalStatus = isCancelled?.call() == true
        ? ToolExecutionStatus.cancelled
        : (rawRecord.succeeded
              ? ToolExecutionStatus.succeeded
              : ToolExecutionStatus.failed);

    final record = ToolExecutionRecord(
      callId: callId,
      toolId: rawRecord.toolId,
      toolName: rawRecord.toolName,
      summary: rawRecord.summary,
      output: rawRecord.output,
      succeeded: rawRecord.succeeded,
      status: finalStatus,
      durationMs: rawRecord.durationMs,
      query: rawRecord.query ?? queryLabel,
      code: rawRecord.code ?? (args['code'] as String?),
      language: rawRecord.language ?? (args['language'] as String?),
      sources: rawRecord.sources,
      generatedFiles: rawRecord.generatedFiles,
      serviceName: rawRecord.serviceName,
    );
    onToolRecordUpdate?.call(record);

    if (tool.id == 'web_search') {
      onEvent?.call(
        SearchCompletedEvent(
          query: record.query ?? '',
          resultCount: record.sources.length,
        ),
      );
      for (final src in record.sources) {
        onEvent?.call(SourceDiscoveredEvent(source: src));
      }
    } else if (tool.id == 'code_execution') {
      onEvent?.call(
        CodeExecutionCompletedEvent(
          language: record.language ?? 'python',
          succeeded: record.succeeded,
          output: record.output,
          generatedFiles: record.generatedFiles,
        ),
      );
    } else if (tool.id.startsWith('memory_') && record.succeeded) {
      onEvent?.call(
        MemoryUpdatedEvent(
          action: tool.id.replaceFirst('memory_', ''),
          summary: record.summary,
        ),
      );
    }

    if (record.succeeded) {
      onEvent?.call(
        ToolCompletedEvent(
          toolId: record.toolId,
          toolName: record.toolName,
          summary: record.summary,
          durationMs: record.durationMs,
        ),
      );
    } else {
      onEvent?.call(
        ToolFailedEvent(
          toolId: record.toolId,
          toolName: record.toolName,
          error: record.summary,
        ),
      );
    }

    return record;
  }

  ToolExecutionRecord _disabledRecord(String name, String reason) =>
      ToolExecutionRecord(
        callId: _uuid.v4(),
        toolId: name,
        toolName: name,
        summary: 'Disabled',
        output: reason,
        succeeded: false,
        status: ToolExecutionStatus.cancelled,
        durationMs: 0,
      );

  static ({String toolId, Map<String, dynamic> args})? parseModelToolCall(
    String text,
  ) {
    final match = RegExp(
      r'<tool_call>\s*(\{[\s\S]*?\})\s*</tool_call>',
    ).firstMatch(text);
    if (match == null) return null;
    try {
      final decoded = jsonDecode(match.group(1)!);
      if (decoded is Map<String, dynamic>) {
        final toolId = decoded['tool'] as String?;
        final args = decoded['args'];
        if (toolId != null && args is Map<String, dynamic>) {
          return (toolId: toolId, args: args);
        }
      }
    } catch (_) {}
    return null;
  }

  static List<WebSource> _dedupeSources(List<WebSource> sources) {
    final seen = <String>{};
    final result = <WebSource>[];
    for (final s in sources) {
      if (s.url.isEmpty || seen.add(s.url)) result.add(s);
    }
    return result;
  }

  static String? _extractFirstUrl(String prompt) {
    final match = RegExp(r'https?://[^\s<>"]+').firstMatch(prompt);
    return match?.group(0);
  }

  static String? _detectUnattachedPath(String prompt) {
    final match = RegExp(r'(?:~|/(?:Users|home|tmp|var|etc))/[^\s,;"]+')
        .firstMatch(prompt);
    return match?.group(0);
  }

  /// Proactive web-search heuristic covering ~95% of factual, entity, and
  /// personality queries (English & French) while skipping pure greetings,
  /// math/code execution, file-only transforms, and purely creative writing.
  static bool shouldAutoWebSearch(
    String prompt, {
    List<ChatAttachment> attachments = const [],
  }) {
    final trimmed = prompt.trim();
    if (trimmed.length < 3) return false;
    if (_extractFirstUrl(trimmed) != null) return false;
    // Never send local file paths to an external search engine.
    if (_detectUnattachedPath(trimmed) != null) return false;

    final lower = trimmed.toLowerCase();

    // Pure greetings & short acknowledgements
    const greetings = {
      'hi', 'hello', 'hey', 'yo', 'hola', 'bonjour', 'bonsoir', 'salut',
      'coucou', 'thanks', 'thank you', 'merci', 'ok', 'okay', 'yes', 'no',
      'oui', 'non', 'bye', 'au revoir', 'cool', 'great', 'super', 'parfait',
      'good morning', 'good evening', 'good night', 'how are you',
      'comment vas-tu', 'ça va', 'ca va',
    };
    final strippedPunct = lower.replaceAll(RegExp(r'[!?.,;:]+$'), '').trim();
    if (greetings.contains(strippedPunct)) return false;

    // Pure explicit math/code execution prompts
    if (_extractRunnableCode(trimmed) != null) return false;
    if (RegExp(
          r'^\s*(?:solve|résous|resous|calcule|calculate|compute|simplify|simplifie|derive|dérive|integrate|intègre)\b[\s\S]*[\d=+\-*/^x]',
          caseSensitive: false,
        ).hasMatch(trimmed) &&
        !lower.contains('http')) {
      return false;
    }

    // Explicit factual / web / entity triggers (always search even with attachments)
    const strongSearchCues = [
      'search the web', 'search online', 'look up', 'google ', 'latest news',
      "today's", 'current price', 'weather in', 'who won', 'recent update',
      'release date', 'who is', 'who was', 'who are', 'what is ', 'what are ',
      'where is', 'when was', 'when did', 'tell me about', 'biography',
      'news about', 'version of', 'capital of', 'population of',
      'recherche sur internet', 'cherche sur le web', 'actualités', 'météo',
      'qui est', 'qui était', 'qui sont', 'c\'est quoi', 'c\'est qui',
      'qu\'est-ce que', 'qu\'est-ce qu\'', 'parle-moi de', 'parle moi de',
      'quelle est', 'quel est', 'quelles sont', 'quels sont', 'combien coûte',
      'dernière version', 'capitale de', 'prix de',
    ];
    for (final cue in strongSearchCues) {
      if (lower.contains(cue)) return true;
    }

    // Skip purely creative or transformative tasks
    final creativeOnly = RegExp(
      r'^\s*(?:write|compose|draft|rewrite|proofread|correct|fix grammar|translate|summarize|summarise|brainstorm|generate a (?:poem|story|haiku|joke|song|email)|écris|ecris|rédige|redige|réécris|corrige|traduis|résume|resume|invente|raconte une blague)\b',
      caseSensitive: false,
    );
    if (creativeOnly.hasMatch(trimmed)) return false;

    // Skip file-only prompts when files/folders are attached and no external cue matched
    if (attachments.isNotEmpty) return false;

    // Search on questions ending in '?'
    if (trimmed.contains('?')) return true;

    // Search on proper-noun / personality / entity lookups (e.g. "Ricky Sosa", "Mistral AI", "iPhone 17")
    final words = trimmed.split(RegExp(r'\s+'));
    final hasProperNoun = words.any(
      (w) =>
          w.length >= 2 &&
          RegExp(r'^[A-ZÀ-ÖØ-Þ]').hasMatch(w) &&
          !const {
            'I', 'Je', 'Tu', 'Il', 'Elle', 'On', 'Nous', 'Vous', 'Ils',
            'The', 'This', 'That', 'Please', 'Can', 'Could', 'Would', 'Help',
            'Give', 'Make', 'Show', 'Explain', 'Explique', 'Donne', 'Fais',
          }.contains(w.replaceAll(RegExp(r'[^A-Za-zÀ-ÖØ-öø-ÿ]'), '')),
    );
    if (hasProperNoun && words.length <= 14) return true;

    // Default to searching for concise factual / informational lookups
    if (words.length >= 3 && words.length <= 18 && !lower.startsWith('i ')) {
      return true;
    }
    return false;
  }

  static String? _extractInlineStructuredData(String prompt) {
    final jsonBlock = RegExp(
      r'```json\s*([\s\S]*?)```',
      caseSensitive: false,
    ).firstMatch(prompt);
    if (jsonBlock != null) return jsonBlock.group(1)?.trim();

    final csvBlock = RegExp(
      r'```csv\s*([\s\S]*?)```',
      caseSensitive: false,
    ).firstMatch(prompt);
    if (csvBlock != null) return csvBlock.group(1)?.trim();
    return null;
  }

  static ({String language, String code})? _extractRunnableCode(String prompt) {
    final lower = prompt.toLowerCase();
    final runIntent =
        lower.contains('run ') ||
        lower.contains('execute') ||
        lower.contains('calculate') ||
        lower.contains('compute') ||
        lower.contains('exécute') ||
        lower.contains('calcule');

    final fenced = RegExp(
      r'```(python|py|javascript|js|node)\s*([\s\S]*?)```',
      caseSensitive: false,
    ).firstMatch(prompt);
    if (fenced != null && runIntent) {
      final rawLang = (fenced.group(1) ?? 'python').toLowerCase();
      final lang = rawLang == 'py' ? 'python' : rawLang;
      final code = fenced.group(2)?.trim() ?? '';
      if (code.isNotEmpty) return (language: lang, code: code);
    }

    final calcMatch = RegExp(
      r'(?:calculate|compute|what is|eval|calcule)\s+([\d\s+\-*/().^%×÷]+)',
      caseSensitive: false,
    ).firstMatch(prompt);
    if (calcMatch != null) {
      final expr = calcMatch.group(1)?.trim() ?? '';
      if (evaluateSafeMathExpression(expr) != null &&
          RegExp(r'[+\-*/^%×÷]').hasMatch(expr)) {
        return (language: 'math', code: expr);
      }
    }
    return null;
  }
}
