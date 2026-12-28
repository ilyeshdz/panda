import 'tool_models.dart';

/// Base contract for built-in and future extensible tools in Inline AI.
abstract class InlineTool {
  String get id;
  String get name;
  String get description;
  ChatActivityPhase get activityPhase;
  ToolPermissionLevel get permissionLevel;

  Future<ToolExecutionRecord> execute(Map<String, dynamic> args);
}
