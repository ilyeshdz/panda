/// Structured web source discovered during search or browsing.
class WebSource {
  const WebSource({
    required this.title,
    required this.url,
    this.snippet = '',
  });

  final String title;
  final String url;
  final String snippet;

  String get domain {
    final uri = Uri.tryParse(url);
    final host = uri?.host ?? '';
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  Map<String, dynamic> toJson() => {
    'title': title,
    'url': url,
    if (snippet.isNotEmpty) 'snippet': snippet,
  };

  factory WebSource.fromJson(Map<String, dynamic> json) => WebSource(
    title: json['title'] as String? ?? '',
    url: json['url'] as String? ?? '',
    snippet: json['snippet'] as String? ?? '',
  );
}

/// Generated file produced inside the sandboxed code execution environment.
class GeneratedFileArtifact {
  const GeneratedFileArtifact({
    required this.name,
    required this.sizeBytes,
    this.previewContent = '',
  });

  final String name;
  final int sizeBytes;
  final String previewContent;

  Map<String, dynamic> toJson() => {
    'name': name,
    'sizeBytes': sizeBytes,
    if (previewContent.isNotEmpty) 'previewContent': previewContent,
  };

  factory GeneratedFileArtifact.fromJson(Map<String, dynamic> json) =>
      GeneratedFileArtifact(
        name: json['name'] as String? ?? '',
        sizeBytes: json['sizeBytes'] as int? ?? 0,
        previewContent: json['previewContent'] as String? ?? '',
      );
}

/// Sealed hierarchy of real-time structured events emitted by Panda's engine
/// and tool orchestrator so the UI adapts reliably to actual model actions.
sealed class GenerationEvent {
  const GenerationEvent(this.type);

  final String type;
}

final class ReasoningStartedEvent extends GenerationEvent {
  const ReasoningStartedEvent() : super('reasoning.started');
}

final class ReasoningDeltaEvent extends GenerationEvent {
  const ReasoningDeltaEvent(this.delta) : super('reasoning.delta');
  final String delta;
}

final class ReasoningCompletedEvent extends GenerationEvent {
  const ReasoningCompletedEvent({required this.durationMs})
    : super('reasoning.completed');
  final int durationMs;
}

final class ToolStartedEvent extends GenerationEvent {
  const ToolStartedEvent({
    required this.toolId,
    required this.toolName,
    required this.summary,
  }) : super('tool.started');

  final String toolId;
  final String toolName;
  final String summary;
}

final class ToolProgressEvent extends GenerationEvent {
  const ToolProgressEvent({
    required this.toolId,
    required this.message,
  }) : super('tool.progress');

  final String toolId;
  final String message;
}

final class ToolCompletedEvent extends GenerationEvent {
  const ToolCompletedEvent({
    required this.toolId,
    required this.toolName,
    required this.summary,
    required this.durationMs,
  }) : super('tool.completed');

  final String toolId;
  final String toolName;
  final String summary;
  final int durationMs;
}

final class ToolFailedEvent extends GenerationEvent {
  const ToolFailedEvent({
    required this.toolId,
    required this.toolName,
    required this.error,
  }) : super('tool.failed');

  final String toolId;
  final String toolName;
  final String error;
}

final class SearchStartedEvent extends GenerationEvent {
  const SearchStartedEvent({required this.query}) : super('search.started');
  final String query;
}

final class SearchCompletedEvent extends GenerationEvent {
  const SearchCompletedEvent({
    required this.query,
    required this.resultCount,
  }) : super('search.completed');

  final String query;
  final int resultCount;
}

final class SourceDiscoveredEvent extends GenerationEvent {
  const SourceDiscoveredEvent({required this.source})
    : super('source.discovered');
  final WebSource source;
}

final class CodeExecutionStartedEvent extends GenerationEvent {
  const CodeExecutionStartedEvent({
    required this.language,
    required this.code,
  }) : super('code.execution.started');

  final String language;
  final String code;
}

final class CodeExecutionCompletedEvent extends GenerationEvent {
  const CodeExecutionCompletedEvent({
    required this.language,
    required this.succeeded,
    required this.output,
    this.generatedFiles = const [],
  }) : super('code.execution.completed');

  final String language;
  final bool succeeded;
  final String output;
  final List<GeneratedFileArtifact> generatedFiles;
}

final class MemoryUpdatedEvent extends GenerationEvent {
  const MemoryUpdatedEvent({
    required this.action,
    required this.summary,
  }) : super('memory.updated');

  final String action; // 'created' | 'updated' | 'deleted' | 'searched'
  final String summary;
}

final class ResponseDeltaEvent extends GenerationEvent {
  const ResponseDeltaEvent(this.delta) : super('response.delta');
  final String delta;
}

final class ResponseCompletedEvent extends GenerationEvent {
  const ResponseCompletedEvent() : super('response.completed');
}
