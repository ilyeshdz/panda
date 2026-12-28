import '../tool_models.dart';

bool checkPathAuthorized(String targetPath, List<String> authorizedRoots) =>
    false;

ToolExecutionRecord _unsupported(String id, String name) => ToolExecutionRecord(
  toolId: id,
  toolName: name,
  summary: 'Unavailable on web',
  output: 'Local workspace file tools are available on desktop builds.',
  succeeded: false,
  status: ToolExecutionStatus.failed,
  durationMs: 0,
);

Future<ToolExecutionRecord> executeListDirectory(
  Map<String, dynamic> args,
  List<String> roots,
) async => _unsupported('list_directory', 'List folder');

Future<ToolExecutionRecord> executeSearchFiles(
  Map<String, dynamic> args,
  List<String> roots,
) async => _unsupported('search_files', 'Search files');

Future<ToolExecutionRecord> executeReadFile(
  Map<String, dynamic> args,
  List<String> roots,
) async => _unsupported('read_file', 'Read file');

Future<ToolExecutionRecord> executeCreateFile(
  Map<String, dynamic> args,
  List<String> roots,
) async => _unsupported('create_file', 'Create file');

Future<ToolExecutionRecord> executeEditFile(
  Map<String, dynamic> args,
  List<String> roots,
) async => _unsupported('edit_file', 'Edit file');

Future<ToolExecutionRecord> executeCreateDirectory(
  Map<String, dynamic> args,
  List<String> roots,
) async => _unsupported('create_directory', 'Create folder');
