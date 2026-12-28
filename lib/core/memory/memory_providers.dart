import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'memory_item.dart';
import 'memory_repository.dart';
import 'memory_retriever.dart';

const _uuid = Uuid();

final memoryRepositoryProvider = Provider<MemoryRepository>(
  (ref) => createMemoryRepository(),
);

/// Manages both the global shared memory store and physically isolated
/// per-project memory stores so isolated projects never leak data.
class MemoryNotifier extends Notifier<List<MemoryItem>> {
  bool _loaded = false;
  bool _mutated = false;

  @override
  List<MemoryItem> build() {
    Future.microtask(load);
    return const [];
  }

  Future<void> load() async {
    if (_loaded) return;
    final repo = ref.read(memoryRepositoryProvider);
    final loaded = await repo.loadAll();
    _loaded = true;
    if (!_mutated) state = loaded;
  }

  Future<List<MemoryItem>> loadForScope({String? projectId}) async {
    if (projectId == null) {
      await load();
      return state;
    }
    return ref.read(memoryRepositoryProvider).loadAll(projectId: projectId);
  }

  Future<MemoryItem> add({
    required String content,
    String category = 'general',
    String source = 'user',
    String? projectId,
    List<double>? embedding,
  }) async {
    final repo = ref.read(memoryRepositoryProvider);
    final now = DateTime.now();
    final item = MemoryItem(
      id: _uuid.v4(),
      content: content.trim(),
      category: category,
      createdAt: now,
      updatedAt: now,
      source: source,
      projectId: projectId,
      embedding: embedding,
    );

    if (projectId == null) {
      _mutated = true;
      final next = [item, ...state];
      state = next;
      await repo.saveAll(next);
      return item;
    }

    final existing = await repo.loadAll(projectId: projectId);
    await repo.saveAll([item, ...existing], projectId: projectId);
    return item;
  }

  Future<MemoryItem?> update({
    required String id,
    required String content,
    String? category,
    String? projectId,
    List<double>? embedding,
  }) async {
    final repo = ref.read(memoryRepositoryProvider);
    final sourceList = projectId == null
        ? state
        : await repo.loadAll(projectId: projectId);
    MemoryItem? updatedItem;
    final next = [
      for (final item in sourceList)
        if (item.id == id)
          (updatedItem = item.copyWith(
            content: content.trim(),
            category: category,
            updatedAt: DateTime.now(),
            embedding: embedding,
          ))
        else
          item,
    ];
    if (updatedItem == null) return null;
    if (projectId == null) {
      _mutated = true;
      state = next;
    }
    await repo.saveAll(next, projectId: projectId);
    return updatedItem;
  }

  Future<void> delete(String id, {String? projectId}) async {
    final repo = ref.read(memoryRepositoryProvider);
    if (projectId == null) {
      _mutated = true;
      final next = state.where((m) => m.id != id).toList();
      state = next;
      await repo.saveAll(next);
      return;
    }
    final existing = await repo.loadAll(projectId: projectId);
    await repo.saveAll(
      existing.where((m) => m.id != id).toList(),
      projectId: projectId,
    );
  }

  Future<void> clearAll({String? projectId}) async {
    final repo = ref.read(memoryRepositoryProvider);
    if (projectId == null) {
      _mutated = true;
      state = const [];
      await repo.saveAll(const []);
      return;
    }
    await repo.saveAll(const [], projectId: projectId);
  }

  Future<void> deleteProjectStore(String projectId) {
    return ref.read(memoryRepositoryProvider).deleteProjectStore(projectId);
  }

  Future<String> exportJson({String? projectId}) async {
    final items = projectId == null
        ? state
        : await ref.read(memoryRepositoryProvider).loadAll(projectId: projectId);
    return ref.read(memoryRepositoryProvider).exportJson(items);
  }

  List<MemoryItem> search(
    String query, {
    List<double>? queryEmbedding,
    int limit = 4,
  }) {
    return MemoryRetriever.retrieveRelevant(
      query: query,
      memories: state,
      queryEmbedding: queryEmbedding,
      limit: limit,
    );
  }

  Future<List<MemoryItem>> searchScoped(
    String query, {
    String? projectId,
    List<double>? queryEmbedding,
    int limit = 4,
  }) async {
    final pool = await loadForScope(projectId: projectId);
    return MemoryRetriever.retrieveRelevant(
      query: query,
      memories: pool,
      queryEmbedding: queryEmbedding,
      limit: limit,
    );
  }
}

final memoryProvider = NotifierProvider<MemoryNotifier, List<MemoryItem>>(
  MemoryNotifier.new,
);
