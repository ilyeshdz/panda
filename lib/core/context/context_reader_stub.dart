import 'attachment.dart';

Future<String> buildPlatformContextPrompt({
  required String prompt,
  required List<ChatAttachment> attachments,
}) async {
  if (attachments.isEmpty) return prompt;

  final buffer = StringBuffer();
  final actions = attachments.where((a) => a.type == AttachmentType.action);
  for (final action in actions) {
    if (action.promptInstruction != null &&
        action.promptInstruction!.isNotEmpty) {
      buffer.writeln('[Action ${action.label}]: ${action.promptInstruction}');
    }
  }

  final items = attachments.where((a) => a.type != AttachmentType.action);
  for (final item in items) {
    buffer.writeln(
      '[Attached ${item.type.name}: ${item.label} (local file reading is unavailable in the web preview)]',
    );
  }

  if (buffer.isNotEmpty) {
    buffer.writeln();
  }
  buffer.write(prompt);
  return buffer.toString();
}
