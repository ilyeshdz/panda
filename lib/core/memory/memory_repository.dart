import 'dart:convert';

import 'memory_item.dart';
import 'memory_repository_stub.dart'
    if (dart.library.io) 'memory_repository_io.dart';

/// Persistence contract supporting both the shared global memory store
/// (`projectId == null`) and physically isolated per-project stores.
abstract class MemoryRepository {
  Future<List<MemoryItem>> loadAll({String? projectId});
  Future<void> saveAll(List<MemoryItem> items, {String? projectId});
  Future<String> exportJson(List<MemoryItem> items);
  Future<void> deleteProjectStore(String projectId);
}

MemoryRepository createMemoryRepository() => createPlatformMemoryRepository();

class InMemoryMemoryRepository implements MemoryRepository {
  final Map<String, List<MemoryItem>> _stores = {};

  String _key(String? projectId) => projectId ?? '__global__';

  @override
  Future<List<MemoryItem>> loadAll({String? projectId}) async =>
      List.of(_stores[_key(projectId)] ?? const []);

  @override
  Future<void> saveAll(List<MemoryItem> items, {String? projectId}) async {
    _stores[_key(projectId)] = List.of(items);
  }

  @override
  Future<String> exportJson(List<MemoryItem> items) async {
    return const JsonEncoder.withIndent('  ').convert(
      items.map((e) => e.toJson()).toList(),
    );
  }

  @override
  Future<void> deleteProjectStore(String projectId) async {
    _stores.remove(_key(projectId));
  }
}
