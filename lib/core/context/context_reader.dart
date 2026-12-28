import 'attachment.dart';
import 'context_reader_stub.dart'
    if (dart.library.io) 'context_reader_io.dart';

/// Builds local context text from attached files, folders, and actions.
class ContextReader {
  const ContextReader();

  Future<String> buildUserPrompt({
    required String prompt,
    required List<ChatAttachment> attachments,
  }) => buildPlatformContextPrompt(prompt: prompt, attachments: attachments);
}
