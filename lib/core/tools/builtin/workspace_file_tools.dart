import '../inline_tool.dart';
import '../tool_models.dart';
import 'workspace_file_tools_stub.dart'
    if (dart.library.io) 'workspace_file_tools_io.dart';

/// Verifies whether [targetPath] resolves strictly inside one of the
/// user-authorized project roots (preventing `../` path traversal).
bool isPathWithinAuthorizedRoots(
  String targetPath,
  List<String> authorizedRoots,
) => checkPathAuthorized(targetPath, authorizedRoots);

class WorkspaceListDirectoryTool implements InlineTool {
  const WorkspaceListDirectoryTool(this.authorizedRoots);
  final List<String> authorizedRoots;

  @override
  String get id => 'list_directory';
  @override
  String get name => 'List folder';
  @override
  String get description => 'Lists files and subfolders inside an authorized folder.';
  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.analyzingFiles;
  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) =>
      executeListDirectory(args, authorizedRoots);
}

class WorkspaceSearchFilesTool implements InlineTool {
  const WorkspaceSearchFilesTool(this.authorizedRoots);
  final List<String> authorizedRoots;

  @override
  String get id => 'search_files';
  @override
  String get name => 'Search files';
  @override
  String get description =>
      'Searches filenames and text contents inside authorized project folders.';
  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.analyzingFiles;
  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) =>
      executeSearchFiles(args, authorizedRoots);
}

class WorkspaceReadFileTool implements InlineTool {
  const WorkspaceReadFileTool(this.authorizedRoots);
  final List<String> authorizedRoots;

  @override
  String get id => 'read_file';
  @override
  String get name => 'Read file';
  @override
  String get description =>
      'Reads a specific file (with optional line range) inside an authorized folder.';
  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.analyzingFiles;
  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) =>
      executeReadFile(args, authorizedRoots);
}

class WorkspaceCreateFileTool implements InlineTool {
  const WorkspaceCreateFileTool(this.authorizedRoots);
  final List<String> authorizedRoots;

  @override
  String get id => 'create_file';
  @override
  String get name => 'Create file';
  @override
  String get description =>
      'Creates a new file inside an authorized project folder (asks confirmation).';
  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.analyzingFiles;
  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.sensitive;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) =>
      executeCreateFile(args, authorizedRoots);
}

class WorkspaceEditFileTool implements InlineTool {
  const WorkspaceEditFileTool(this.authorizedRoots);
  final List<String> authorizedRoots;

  @override
  String get id => 'edit_file';
  @override
  String get name => 'Edit file';
  @override
  String get description =>
      'Replaces exact text inside a file in an authorized project folder (asks confirmation).';
  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.analyzingFiles;
  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.sensitive;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) =>
      executeEditFile(args, authorizedRoots);
}

class WorkspaceCreateDirectoryTool implements InlineTool {
  const WorkspaceCreateDirectoryTool(this.authorizedRoots);
  final List<String> authorizedRoots;

  @override
  String get id => 'create_directory';
  @override
  String get name => 'Create folder';
  @override
  String get description =>
      'Creates a new directory inside an authorized project folder (asks confirmation).';
  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.analyzingFiles;
  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.sensitive;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) =>
      executeCreateDirectory(args, authorizedRoots);
}
