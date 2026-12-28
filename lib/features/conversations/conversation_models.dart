import '../../core/context/attachment.dart';
import '../../core/events/generation_event.dart';
import '../../core/inference/auto_router.dart';
import '../../core/inference/inference_engine.dart';
import '../../core/tools/tool_models.dart';

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.attachments = const [],
    this.toolRecords = const [],
    this.sources = const [],
    this.reasoningText,
    this.reasoningDurationMs,
    this.modelDisplayName,
    this.autoRouteTier,
    this.isError = false,
  });

  final String id;
  final ChatRole role;
  final String content;
  final DateTime createdAt;
  final List<ChatAttachment> attachments;
  final List<ToolExecutionRecord> toolRecords;
  final List<WebSource> sources;
  final String? reasoningText;
  final int? reasoningDurationMs;
  final String? modelDisplayName;
  final AutoRouteTier? autoRouteTier;
  final bool isError;

  /// Quiet caption shown under assistant messages.
  String? get sourceCaption {
    if (role != ChatRole.assistant) return null;
    if (autoRouteTier != null) {
      return 'Auto · ${autoRouteTier!.label}';
    }
    return modelDisplayName;
  }

  ChatMessage copyWith({
    String? content,
    List<ToolExecutionRecord>? toolRecords,
    List<WebSource>? sources,
    String? reasoningText,
    int? reasoningDurationMs,
    String? modelDisplayName,
    AutoRouteTier? autoRouteTier,
    bool? isError,
  }) {
    return ChatMessage(
      id: id,
      role: role,
      content: content ?? this.content,
      createdAt: createdAt,
      attachments: attachments,
      toolRecords: toolRecords ?? this.toolRecords,
      sources: sources ?? this.sources,
      reasoningText: reasoningText ?? this.reasoningText,
      reasoningDurationMs: reasoningDurationMs ?? this.reasoningDurationMs,
      modelDisplayName: modelDisplayName ?? this.modelDisplayName,
      autoRouteTier: autoRouteTier ?? this.autoRouteTier,
      isError: isError ?? this.isError,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'role': role.name,
    'content': content,
    'createdAt': createdAt.toIso8601String(),
    if (attachments.isNotEmpty)
      'attachments': attachments.map((a) => a.toJson()).toList(),
    if (toolRecords.isNotEmpty)
      'toolRecords': toolRecords.map((t) => t.toJson()).toList(),
    if (sources.isNotEmpty) 'sources': sources.map((s) => s.toJson()).toList(),
    if (reasoningText != null && reasoningText!.isNotEmpty)
      'reasoningText': reasoningText,
    if (reasoningDurationMs != null)
      'reasoningDurationMs': reasoningDurationMs,
    if (modelDisplayName != null) 'modelDisplayName': modelDisplayName,
    if (autoRouteTier != null) 'autoRouteTier': autoRouteTier!.name,
    if (isError) 'isError': true,
  };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final tierName = json['autoRouteTier'] as String?;
    return ChatMessage(
      id: json['id'] as String? ?? '',
      role: ChatRole.values.firstWhere(
        (r) => r.name == json['role'],
        orElse: () => ChatRole.user,
      ),
      content: json['content'] as String? ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      attachments: (json['attachments'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(ChatAttachment.fromJson)
          .toList(),
      toolRecords: (json['toolRecords'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(ToolExecutionRecord.fromJson)
          .toList(),
      sources: (json['sources'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(WebSource.fromJson)
          .toList(),
      reasoningText: json['reasoningText'] as String?,
      reasoningDurationMs: json['reasoningDurationMs'] as int?,
      modelDisplayName: json['modelDisplayName'] as String?,
      autoRouteTier: tierName == null
          ? null
          : AutoRouteTier.values.firstWhere(
              (t) => t.name == tierName,
              orElse: () => AutoRouteTier.fast,
            ),
      isError: json['isError'] as bool? ?? false,
    );
  }
}

class Conversation {
  const Conversation({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.messages = const [],
    this.projectId,
    this.archived = false,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<ChatMessage> messages;
  final String? projectId;
  final bool archived;

  Conversation copyWith({
    String? title,
    DateTime? updatedAt,
    List<ChatMessage>? messages,
    String? projectId,
    bool clearProjectId = false,
    bool? archived,
  }) {
    return Conversation(
      id: id,
      title: title ?? this.title,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      messages: messages ?? this.messages,
      projectId: clearProjectId ? null : (projectId ?? this.projectId),
      archived: archived ?? this.archived,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'messages': messages.map((m) => m.toJson()).toList(),
    if (projectId != null) 'projectId': projectId,
    if (archived) 'archived': true,
  };

  factory Conversation.fromJson(Map<String, dynamic> json) {
    return Conversation(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'New chat',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      messages: (json['messages'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(ChatMessage.fromJson)
          .toList(),
      projectId: json['projectId'] as String?,
      archived: json['archived'] as bool? ?? false,
    );
  }

  /// Derives a concise, human-friendly title from the first prompt.
  static String titleFromPrompt(String prompt) {
    final singleLine = prompt.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (singleLine.isEmpty) return 'New chat';
    if (singleLine.length <= 44) return singleLine;
    final cut = singleLine.substring(0, 44);
    final lastSpace = cut.lastIndexOf(' ');
    if (lastSpace > 20) {
      return '${cut.substring(0, lastSpace)}…';
    }
    return '$cut…';
  }
}
