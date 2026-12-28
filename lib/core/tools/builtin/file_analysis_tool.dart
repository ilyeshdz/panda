import '../../context/attachment.dart';
import '../../context/context_reader.dart';
import '../inline_tool.dart';
import '../tool_models.dart';

/// Reads and summarizes attached local files and folders.
///
/// Explicitly attached items run automatically; accessing unattached local
/// paths is treated as [ToolPermissionLevel.sensitive].
class FileAnalysisTool implements InlineTool {
  const FileAnalysisTool({
    this.reader = const ContextReader(),
    this.requiresApproval = false,
  });

  final ContextReader reader;
  final bool requiresApproval;

  @override
  String get id => 'file_analysis';

  @override
  String get name => 'File analysis';

  @override
  String get description =>
      'Reads documents, notes, and project folders locally on your device.';

  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.analyzingFiles;

  @override
  ToolPermissionLevel get permissionLevel => requiresApproval
      ? ToolPermissionLevel.sensitive
      : ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) async {
    final sw = Stopwatch()..start();
    final attachments =
        (args['attachments'] as List<dynamic>? ?? const [])
            .whereType<ChatAttachment>()
            .where((a) => a.type != AttachmentType.action)
            .toList();
    final prompt = args['prompt'] as String? ?? '';

    if (attachments.isEmpty) {
      return ToolExecutionRecord(
        toolId: id,
        toolName: name,
        summary: 'No files attached',
        output: '',
        succeeded: true,
        durationMs: 0,
      );
    }

    final contextText = await reader.buildUserPrompt(
      prompt: prompt,
      attachments: attachments,
    );
    sw.stop();

    final count = attachments.length;
    final label = count == 1
        ? 'Analyzed ${attachments.first.label}'
        : 'Analyzed $count items';

    return ToolExecutionRecord(
      toolId: id,
      toolName: name,
      summary: label,
      output: contextText,
      succeeded: true,
      durationMs: sw.elapsedMilliseconds,
    );
  }
}
