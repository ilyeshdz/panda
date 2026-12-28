import 'dart:async';

import '../events/generation_event.dart';

/// Real-time execution phase displayed with shimmer status in the conversation.
enum ChatActivityPhase {
  idle(''),
  downloadingModel('Downloading model...'),
  loadingModel('Loading model...'),
  searchingWeb('Searching the web...'),
  readingWebPage('Reading web page...'),
  analyzingFiles('Analyzing files...'),
  runningCode('Running code...'),
  processingData('Processing data...'),
  updatingMemory('Updating memory...'),
  thinking('Thinking...'),
  preparingResponse('Preparing response...');

  const ChatActivityPhase(this.label);

  final String label;
}

/// Controls whether a tool can run automatically or should ask the user first.
enum ToolPermissionLevel { automatic, sensitive }

/// Explicit lifecycle status of a single tool invocation, emitted directly by
/// the tool orchestrator (never guessed from model text).
enum ToolExecutionStatus {
  preparing('Preparing…'),
  running('Running…'),
  succeeded('Completed'),
  failed('Failed'),
  cancelled('Cancelled');

  const ToolExecutionStatus(this.label);

  final String label;

  bool get isActive =>
      this == ToolExecutionStatus.preparing ||
      this == ToolExecutionStatus.running;
}

/// Recorded summary of a tool execution attached to an assistant message so
/// users can see which tools contributed to a response in rich UI cards.
class ToolExecutionRecord {
  const ToolExecutionRecord({
    required this.toolId,
    required this.toolName,
    required this.summary,
    required this.output,
    required this.succeeded,
    required this.durationMs,
    this.callId,
    this.status = ToolExecutionStatus.succeeded,
    this.query,
    this.code,
    this.language,
    this.sources = const [],
    this.generatedFiles = const [],
    this.serviceName,
  });

  final String? callId;
  final String toolId;
  final String toolName;
  final String summary;
  final String output;
  final bool succeeded;
  final ToolExecutionStatus status;
  final int durationMs;
  final String? query;
  final String? code;
  final String? language;
  final List<WebSource> sources;
  final List<GeneratedFileArtifact> generatedFiles;
  final String? serviceName;

  ToolExecutionRecord copyWith({
    String? summary,
    String? output,
    bool? succeeded,
    ToolExecutionStatus? status,
    int? durationMs,
    List<WebSource>? sources,
    List<GeneratedFileArtifact>? generatedFiles,
  }) {
    return ToolExecutionRecord(
      callId: callId,
      toolId: toolId,
      toolName: toolName,
      summary: summary ?? this.summary,
      output: output ?? this.output,
      succeeded: succeeded ?? this.succeeded,
      status: status ?? this.status,
      durationMs: durationMs ?? this.durationMs,
      query: query,
      code: code,
      language: language,
      sources: sources ?? this.sources,
      generatedFiles: generatedFiles ?? this.generatedFiles,
      serviceName: serviceName,
    );
  }

  Map<String, dynamic> toJson() => {
    if (callId != null) 'callId': callId,
    'toolId': toolId,
    'toolName': toolName,
    'summary': summary,
    'output': output,
    'succeeded': succeeded,
    'status': status.name,
    'durationMs': durationMs,
    if (query != null) 'query': query,
    if (code != null) 'code': code,
    if (language != null) 'language': language,
    if (sources.isNotEmpty) 'sources': sources.map((s) => s.toJson()).toList(),
    if (generatedFiles.isNotEmpty)
      'generatedFiles': generatedFiles.map((f) => f.toJson()).toList(),
    if (serviceName != null) 'serviceName': serviceName,
  };

  factory ToolExecutionRecord.fromJson(Map<String, dynamic> json) {
    final succeeded = json['succeeded'] as bool? ?? true;
    final statusName = json['status'] as String?;
    final status = statusName == null
        ? (succeeded
              ? ToolExecutionStatus.succeeded
              : ToolExecutionStatus.failed)
        : ToolExecutionStatus.values.firstWhere(
            (s) => s.name == statusName,
            orElse: () => succeeded
                ? ToolExecutionStatus.succeeded
                : ToolExecutionStatus.failed,
          );
    return ToolExecutionRecord(
      callId: json['callId'] as String?,
      toolId: json['toolId'] as String? ?? '',
      toolName: json['toolName'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      output: json['output'] as String? ?? '',
      succeeded: succeeded,
      status: status,
      durationMs: json['durationMs'] as int? ?? 0,
      query: json['query'] as String?,
      code: json['code'] as String?,
      language: json['language'] as String?,
      sources: (json['sources'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(WebSource.fromJson)
          .toList(),
      generatedFiles: (json['generatedFiles'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(GeneratedFileArtifact.fromJson)
          .toList(),
      serviceName: json['serviceName'] as String?,
    );
  }
}

/// Inline approval prompt shown when a sensitive tool action needs consent.
class PendingToolApproval {
  PendingToolApproval({
    required this.id,
    required this.toolId,
    required this.toolName,
    required this.description,
    required this.targetSummary,
  }) : _completer = Completer<bool>();

  final String id;
  final String toolId;
  final String toolName;
  final String description;
  final String targetSummary;
  final Completer<bool> _completer;

  Future<bool> get decision => _completer.future;

  void resolve(bool approved) {
    if (!_completer.isCompleted) {
      _completer.complete(approved);
    }
  }
}

/// Extensible skill definition (built-in or user-created).
class SkillDefinition {
  const SkillDefinition({
    required this.id,
    required this.name,
    required this.handle,
    required this.description,
    required this.instructions,
    this.toolIds = const [],
    this.isBuiltIn = false,
    this.enabled = true,
  });

  final String id;
  final String name;
  final String handle;
  final String description;
  final String instructions;
  final List<String> toolIds;
  final bool isBuiltIn;
  final bool enabled;

  SkillDefinition copyWith({
    String? name,
    String? handle,
    String? description,
    String? instructions,
    List<String>? toolIds,
    bool? enabled,
  }) {
    return SkillDefinition(
      id: id,
      name: name ?? this.name,
      handle: handle ?? this.handle,
      description: description ?? this.description,
      instructions: instructions ?? this.instructions,
      toolIds: toolIds ?? this.toolIds,
      isBuiltIn: isBuiltIn,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'handle': handle,
    'description': description,
    'instructions': instructions,
    'toolIds': toolIds,
    'isBuiltIn': isBuiltIn,
    'enabled': enabled,
  };

  factory SkillDefinition.fromJson(Map<String, dynamic> json) {
    return SkillDefinition(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      handle: json['handle'] as String? ?? '',
      description: json['description'] as String? ?? '',
      instructions: json['instructions'] as String? ?? '',
      toolIds: (json['toolIds'] as List<dynamic>? ?? [])
          .whereType<String>()
          .toList(),
      isBuiltIn: json['isBuiltIn'] as bool? ?? false,
      enabled: json['enabled'] as bool? ?? true,
    );
  }
}

/// Built-in skills shipped with Panda.
const List<SkillDefinition> kBuiltInSkills = [
  SkillDefinition(
    id: 'summarize',
    name: 'Summarize',
    handle: 'summarize',
    description: 'Turn long text or files into crisp key points',
    instructions:
        'Provide a clear, concise summary with the most important points first.',
    toolIds: ['file_analysis'],
    isBuiltIn: true,
  ),
  SkillDefinition(
    id: 'explain',
    name: 'Explain simply',
    handle: 'explain',
    description: 'Break down complex ideas in plain language',
    instructions:
        'Explain this in simple, everyday language with a short example if helpful.',
    isBuiltIn: true,
  ),
  SkillDefinition(
    id: 'rewrite',
    name: 'Rewrite',
    handle: 'rewrite',
    description: 'Polish clarity, tone, and readability',
    instructions:
        'Rewrite this to be clearer, more natural, and easier to read while keeping the original meaning.',
    isBuiltIn: true,
  ),
  SkillDefinition(
    id: 'translate',
    name: 'Translate',
    handle: 'translate',
    description: 'Translate cleanly into another language',
    instructions:
        'Translate accurately and naturally into the requested language.',
    isBuiltIn: true,
  ),
  SkillDefinition(
    id: 'brainstorm',
    name: 'Brainstorm',
    handle: 'brainstorm',
    description: 'Generate fresh ideas and practical next steps',
    instructions:
        'Brainstorm a diverse, practical list of ideas grouped clearly.',
    isBuiltIn: true,
  ),
  SkillDefinition(
    id: 'review-code',
    name: 'Review code',
    handle: 'review-code',
    description: 'Spot bugs, edge cases, and simpler approaches',
    instructions:
        'Review the code carefully for bugs, edge cases, readability, and maintainability. Give concrete suggestions.',
    toolIds: ['file_analysis', 'code_execution'],
    isBuiltIn: true,
  ),
  SkillDefinition(
    id: 'analyze-data',
    name: 'Analyze data',
    handle: 'analyze-data',
    description: 'Inspect CSV or JSON tables and compute insights',
    instructions:
        'Analyze the structured data, highlight key patterns and outliers, and present results clearly.',
    toolIds: ['data_processing', 'code_execution'],
    isBuiltIn: true,
  ),
  SkillDefinition(
    id: 'web-research',
    name: 'Web research',
    handle: 'web-research',
    description: 'Search the web and summarize up-to-date findings',
    instructions:
        'Synthesize the web results clearly, cite sources cleanly, and note any uncertainty.',
    toolIds: ['web_search', 'web_fetch'],
    isBuiltIn: true,
  ),
];
