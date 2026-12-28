import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../config/app_channel.dart';
import 'memory_item.dart';
import 'memory_repository.dart';

MemoryRepository createPlatformMemoryRepository() => LocalFileMemoryRepository();

/// Atomic local JSON persistence for Panda's private on-device memory store.
///
/// Global memories live at `<channel>/memories.json`.
/// Isolated project memories live separately at `<channel>/project_memories/<projectId>.json`.
class LocalFileMemoryRepository implements MemoryRepository {
  LocalFileMemoryRepository({Directory? baseDirectory})
    : _customBaseDir = baseDirectory;

  final Directory? _customBaseDir;

  Future<Directory> _baseDir() async {
    if (_customBaseDir != null) {
      if (!await _customBaseDir.exists()) {
        await _customBaseDir.create(recursive: true);
      }
      return _customBaseDir;
    }
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, AppChannel.current.storageSubdir));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _resolveFile({String? projectId}) async {
    final base = await _baseDir();
    if (projectId == null || projectId.isEmpty) {
      return File(p.join(base.path, 'memories.json'));
    }
    final safeId = projectId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final projectDir = Directory(p.join(base.path, 'project_memories'));
    if (!await projectDir.exists()) {
      await projectDir.create(recursive: true);
    }
    return File(p.join(projectDir.path, '$safeId.json'));
  }

  @override
  Future<List<MemoryItem>> loadAll({String? projectId}) async {
    try {
      final file = await _resolveFile(projectId: projectId);
      if (!await file.exists()) return const [];
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final items = decoded
          .whereType<Map<String, dynamic>>()
          .map(MemoryItem.fromJson)
          .toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return items;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveAll(List<MemoryItem> items, {String? projectId}) async {
    final file = await _resolveFile(projectId: projectId);
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }
    final temp = File('${file.path}.tmp');
    final encoded = await exportJson(items);
    await temp.writeAsString(encoded, flush: true);
    await temp.rename(file.path);
  }

  @override
  Future<String> exportJson(List<MemoryItem> items) async {
    return const JsonEncoder.withIndent('  ').convert(
      items.map((e) => e.toJson()).toList(),
    );
  }

  @override
  Future<void> deleteProjectStore(String projectId) async {
    final file = await _resolveFile(projectId: projectId);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
