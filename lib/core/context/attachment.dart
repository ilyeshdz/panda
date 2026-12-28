enum AttachmentType { file, folder, action }

/// Represents a file, folder, or built-in action attached to a message.
class ChatAttachment {
  const ChatAttachment({
    required this.id,
    required this.type,
    required this.label,
    this.path,
    this.actionId,
    this.promptInstruction,
  });

  final String id;
  final AttachmentType type;
  final String label;
  final String? path;
  final String? actionId;
  final String? promptInstruction;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'label': label,
    if (path != null) 'path': path,
    if (actionId != null) 'actionId': actionId,
    if (promptInstruction != null) 'promptInstruction': promptInstruction,
  };

  factory ChatAttachment.fromJson(Map<String, dynamic> json) {
    return ChatAttachment(
      id: json['id'] as String? ?? '',
      type: AttachmentType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => AttachmentType.file,
      ),
      label: json['label'] as String? ?? '',
      path: json['path'] as String?,
      actionId: json['actionId'] as String?,
      promptInstruction: json['promptInstruction'] as String?,
    );
  }
}

/// An active `@query` mention token located around the cursor.
class MentionMatch {
  const MentionMatch({
    required this.start,
    required this.end,
    required this.query,
  });

  final int start;
  final int end;
  final String query;
}

/// Finds an active `@mention` at [cursorOffset].
///
/// The `@` must appear at index 0 or immediately after whitespace so emails
/// like `user@example.com` do not trigger the popup.
MentionMatch? findActiveMention(String text, int cursorOffset) =>
    _findActiveTrigger(text, cursorOffset, '@');

/// Finds an active `#file` autocomplete token at [cursorOffset].
MentionMatch? findActiveFileMention(String text, int cursorOffset) =>
    _findActiveTrigger(text, cursorOffset, '#');

MentionMatch? _findActiveTrigger(
  String text,
  int cursorOffset,
  String trigger,
) {
  if (text.isEmpty || cursorOffset < 0 || cursorOffset > text.length) {
    return null;
  }

  final beforeCursor = text.substring(0, cursorOffset);
  final triggerIndex = beforeCursor.lastIndexOf(trigger);
  if (triggerIndex == -1) return null;

  if (triggerIndex > 0 && !_isWhitespace(beforeCursor[triggerIndex - 1])) {
    return null;
  }

  final query = beforeCursor.substring(triggerIndex + 1);
  if (query.contains(RegExp(r'\s'))) return null;

  return MentionMatch(start: triggerIndex, end: cursorOffset, query: query);
}

/// Removes an active [match] from [text] and cleans up duplicate spaces.
String replaceMention(String text, MentionMatch match, {String replacement = ''}) {
  final prefix = text.substring(0, match.start);
  final suffix = text.substring(match.end);
  final combined = '$prefix$replacement$suffix';
  return combined.replaceAll(RegExp(r' {2,}'), ' ').trimLeft();
}

bool _isWhitespace(String ch) =>
    ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t';
