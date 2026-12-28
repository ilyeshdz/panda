import 'dart:convert';

import '../../memory/memory_item.dart';
import '../../memory/memory_retriever.dart';
import '../inline_tool.dart';
import '../tool_models.dart';

typedef MemorySearchCallback = List<MemoryItem> Function(String query);
typedef MemoryCreateCallback =
    Future<MemoryItem> Function(String content, String category);
typedef MemoryUpdateCallback =
    Future<MemoryItem?> Function(String id, String content, String? category);
typedef MemoryDeleteCallback = Future<void> Function(String id);

/// Lets models search Panda's private local memory store for relevant context.
class MemorySearchTool implements InlineTool {
  const MemorySearchTool(this.onSearch);

  final MemorySearchCallback onSearch;

  @override
  String get id => 'memory_search';

  @override
  String get name => 'Memory search';

  @override
  String get description => 'Searches saved local memories relevant to the request.';

  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.updatingMemory;

  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) async {
    final query = (args['query'] as String? ?? '').trim();
    final hits = onSearch(query);
    return ToolExecutionRecord(
      toolId: id,
      toolName: name,
      summary: hits.isEmpty
          ? 'No matching memories'
          : 'Recalled ${hits.length} memor${hits.length == 1 ? 'y' : 'ies'}',
      output: jsonEncode([
        for (final m in hits)
          {'id': m.id, 'category': m.category, 'content': m.content},
      ]),
      succeeded: true,
      durationMs: 1,
      query: query,
    );
  }
}

/// Saves a non-sensitive fact or preference to local memory.
class MemoryCreateTool implements InlineTool {
  const MemoryCreateTool(this.onCreate);

  final MemoryCreateCallback onCreate;

  @override
  String get id => 'memory_create';

  @override
  String get name => 'Save memory';

  @override
  String get description => 'Saves a useful user preference or fact locally.';

  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.updatingMemory;

  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) async {
    final content = (args['content'] as String? ?? '').trim();
    final category = (args['category'] as String? ?? 'general').trim();
    if (content.isEmpty) {
      return const ToolExecutionRecord(
        toolId: 'memory_create',
        toolName: 'Save memory',
        summary: 'Nothing to save',
        output: 'Memory content was empty.',
        succeeded: false,
        durationMs: 0,
      );
    }
    if (MemoryPrivacyGuard.containsSensitiveData(content)) {
      return const ToolExecutionRecord(
        toolId: 'memory_create',
        toolName: 'Save memory',
        summary: 'Blocked sensitive data',
        output:
            'Sensitive data (passwords, API keys, or card numbers) cannot be saved automatically to memory.',
        succeeded: false,
        durationMs: 0,
      );
    }
    final created = await onCreate(content, category);
    return ToolExecutionRecord(
      toolId: id,
      toolName: name,
      summary: 'Saved to memory',
      output: jsonEncode({
        'id': created.id,
        'content': created.content,
        'category': created.category,
      }),
      succeeded: true,
      durationMs: 1,
    );
  }
}

/// Updates an existing local memory entry.
class MemoryUpdateTool implements InlineTool {
  const MemoryUpdateTool(this.onUpdate);

  final MemoryUpdateCallback onUpdate;

  @override
  String get id => 'memory_update';

  @override
  String get name => 'Update memory';

  @override
  String get description => 'Updates an existing local memory by ID.';

  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.updatingMemory;

  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) async {
    final targetId = (args['id'] as String? ?? '').trim();
    final content = (args['content'] as String? ?? '').trim();
    final category = args['category'] as String?;
    if (MemoryPrivacyGuard.containsSensitiveData(content)) {
      return const ToolExecutionRecord(
        toolId: 'memory_update',
        toolName: 'Update memory',
        summary: 'Blocked sensitive data',
        output: 'Refused to save sensitive information into memory.',
        succeeded: false,
        durationMs: 0,
      );
    }
    final updated = await onUpdate(targetId, content, category);
    return ToolExecutionRecord(
      toolId: id,
      toolName: name,
      summary: updated != null ? 'Updated memory' : 'Memory not found',
      output: updated != null
          ? jsonEncode({'id': updated.id, 'content': updated.content})
          : 'No memory found with id "$targetId".',
      succeeded: updated != null,
      durationMs: 1,
    );
  }
}

/// Deletes a local memory entry.
class MemoryDeleteTool implements InlineTool {
  const MemoryDeleteTool(this.onDelete);

  final MemoryDeleteCallback onDelete;

  @override
  String get id => 'memory_delete';

  @override
  String get name => 'Delete memory';

  @override
  String get description => 'Deletes a local memory by ID.';

  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.updatingMemory;

  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) async {
    final targetId = (args['id'] as String? ?? '').trim();
    if (targetId.isEmpty) {
      return const ToolExecutionRecord(
        toolId: 'memory_delete',
        toolName: 'Delete memory',
        summary: 'Missing memory id',
        output: 'Provide a memory id to delete.',
        succeeded: false,
        durationMs: 0,
      );
    }
    await onDelete(targetId);
    return ToolExecutionRecord(
      toolId: id,
      toolName: name,
      summary: 'Deleted memory',
      output: 'Memory $targetId deleted.',
      succeeded: true,
      durationMs: 1,
    );
  }
}
