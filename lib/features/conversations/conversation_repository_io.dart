import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/config/app_channel.dart';
import 'conversation_models.dart';
import 'conversation_repository.dart';

ConversationRepository createPlatformConversationRepository() =>
    LocalFileConversationRepository();

/// Stores conversations locally as JSON files using atomic write-then-rename.
class LocalFileConversationRepository implements ConversationRepository {
  LocalFileConversationRepository({Directory? directory})
    : _customDirectory = directory;

  final Directory? _customDirectory;
  Directory? _cachedDir;

  Future<Directory> _dir() async {
    if (_customDirectory != null) {
      if (!await _customDirectory.exists()) {
        await _customDirectory.create(recursive: true);
      }
      return _customDirectory;
    }
    if (_cachedDir != null) return _cachedDir!;
    final support = await getApplicationSupportDirectory();
    final dir = Directory(
      p.join(support.path, AppChannel.current.storageSubdir, 'conversations'),
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cachedDir = dir;
    return dir;
  }

  Future<File> _fileFor(String id) async {
    final safeId = id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final dir = await _dir();
    return File(p.join(dir.path, '$safeId.json'));
  }

  @override
  Future<List<Conversation>> loadAll() async {
    final dir = await _dir();
    final conversations = <Conversation>[];

    await for (final entity in dir.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final raw = await entity.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          conversations.add(Conversation.fromJson(decoded));
        }
      } catch (_) {}
    }

    conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return conversations;
  }

  @override
  Future<void> save(Conversation conversation) async {
    final target = await _fileFor(conversation.id);
    final temp = File('${target.path}.tmp');
    final encoded = const JsonEncoder.withIndent('  ').convert(
      conversation.toJson(),
    );
    await temp.writeAsString(encoded, flush: true);
    await temp.rename(target.path);
  }

  @override
  Future<void> delete(String conversationId) async {
    final file = await _fileFor(conversationId);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
