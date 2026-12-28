import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/context/attachment.dart';
import 'package:inline_ai/core/context/workspace_file_index.dart';
import 'package:inline_ai/core/memory/memory_item.dart';
import 'package:inline_ai/core/memory/memory_providers.dart';
import 'package:inline_ai/core/memory/memory_repository.dart';
import 'package:inline_ai/features/conversations/conversation_models.dart';
import 'package:inline_ai/features/conversations/conversation_providers.dart';
import 'package:inline_ai/features/conversations/conversation_repository.dart';
import 'package:inline_ai/features/projects/project_providers.dart';
import 'package:inline_ai/features/projects/project_repository.dart';
import 'package:path/path.dart' as p;

class _ScopedMemoryRepository implements MemoryRepository {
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
  Future<void> deleteProjectStore(String projectId) async {
    _stores.remove(_key(projectId));
  }

  @override
  Future<String> exportJson(List<MemoryItem> items) async => '[]';
}

void main() {
  test('isolates project memory physically from global memory and other projects', () async {
    final container = ProviderContainer(
      overrides: [
        memoryRepositoryProvider.overrideWithValue(_ScopedMemoryRepository()),
        projectRepositoryProvider.overrideWithValue(InMemoryProjectRepository()),
      ],
    );
    addTearDown(container.dispose);

    final mem = container.read(memoryProvider.notifier);
    await mem.add(content: 'User likes tea', category: 'preference');
    await mem.add(
      content: 'Project A codename is Bamboo',
      category: 'project',
      projectId: 'proj-a',
    );
    await mem.add(
      content: 'Project B codename is Glacier',
      category: 'project',
      projectId: 'proj-b',
    );

    final globalHits = await mem.searchScoped('codename');
    expect(globalHits, isEmpty);

    final projAHits = await mem.searchScoped('codename', projectId: 'proj-a');
    expect(projAHits, hasLength(1));
    expect(projAHits.first.content, contains('Bamboo'));

    final projBHits = await mem.searchScoped('codename', projectId: 'proj-b');
    expect(projBHits, hasLength(1));
    expect(projBHits.first.content, contains('Glacier'));

    await mem.deleteProjectStore('proj-a');
    expect(await mem.loadForScope(projectId: 'proj-a'), isEmpty);
    expect(await mem.loadForScope(projectId: 'proj-b'), hasLength(1));
    expect(await mem.loadForScope(), hasLength(1));
  });

  test('supports project CRUD and conversation rename, move, and archive', () async {
    final container = ProviderContainer(
      overrides: [
        memoryRepositoryProvider.overrideWithValue(_ScopedMemoryRepository()),
        projectRepositoryProvider.overrideWithValue(InMemoryProjectRepository()),
        conversationRepositoryProvider.overrideWithValue(
          InMemoryConversationRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);

    final project = await container.read(projectListProvider.notifier).create(
      name: 'Research',
      customInstructions: 'Cite sources.',
      isolatedMemory: true,
    );
    expect(container.read(projectListProvider), hasLength(1));

    final conv = Conversation(
      id: 'c1',
      title: 'Initial title',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    final convNotifier = container.read(conversationListProvider.notifier);
    await convNotifier.upsert(conv);
    await convNotifier.rename('c1', 'Renamed title');
    await convNotifier.moveToProject('c1', project.id);
    await convNotifier.toggleArchive('c1');

    final updated = container.read(conversationListProvider).first;
    expect(updated.title, 'Renamed title');
    expect(updated.projectId, project.id);
    expect(updated.archived, isTrue);

    await convNotifier.moveToProject('c1', null);
    expect(container.read(conversationListProvider).first.projectId, isNull);
  });

  test('detects # file mention triggers and ranks fuzzy matches', () async {
    final match = findActiveFileMention('Check #rep', 10);
    expect(match, isNotNull);
    expect(match!.query, 'rep');
    expect(findActiveMention('Check #rep', 10), isNull);

    final temp = await Directory.systemTemp.createTemp('panda_idx_');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });
    await File(p.join(temp.path, 'report.md')).writeAsString('hi');
    await File(p.join(temp.path, 'readme.txt')).writeAsString('hi');

    final entries = await const WorkspaceFileIndex().indexFolders(
      authorizedFolders: [temp.path],
    );
    final hits = WorkspaceFileIndex.search(entries, 'rep');
    expect(hits, hasLength(1));
    expect(hits.first.name, 'report.md');
  });
}
