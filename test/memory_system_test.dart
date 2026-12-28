import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/memory/memory_item.dart';
import 'package:inline_ai/core/memory/memory_providers.dart';
import 'package:inline_ai/core/memory/memory_repository.dart';
import 'package:inline_ai/core/memory/memory_retriever.dart';

void main() {
  test('MemoryRetriever returns only relevant memories above threshold', () {
    final now = DateTime.now();
    final memories = [
      MemoryItem(
        id: '1',
        content: 'User prefers concise explanations in French',
        category: 'preference',
        createdAt: now,
        updatedAt: now,
      ),
      MemoryItem(
        id: '2',
        content: 'Building a cross-platform Flutter app named Panda',
        category: 'project',
        createdAt: now,
        updatedAt: now,
      ),
      MemoryItem(
        id: '3',
        content: 'Favorite pasta recipe uses basil and tomatoes',
        category: 'fact',
        createdAt: now,
        updatedAt: now,
      ),
    ];

    final hits = MemoryRetriever.retrieveRelevant(
      query: 'Help me improve my Flutter Panda app',
      memories: memories,
    );
    expect(hits, isNotEmpty);
    expect(hits.first.id, '2');
    expect(hits.any((m) => m.id == '3'), isFalse);

    final unrelated = MemoryRetriever.retrieveRelevant(
      query: 'quantum chromodynamics Lagrangian',
      memories: memories,
    );
    expect(unrelated, isEmpty);
  });

  test('MemoryPrivacyGuard detects sensitive credentials and secrets', () {
    expect(MemoryPrivacyGuard.containsSensitiveData('api_key=sk-1234567890abcdef1234'), isTrue);
    expect(MemoryPrivacyGuard.containsSensitiveData('my password is hunter2'), isTrue);
    expect(MemoryPrivacyGuard.containsSensitiveData('Prefers dark mode'), isFalse);
  });

  test('MemoryNotifier supports add, update, delete, exportJson, and clearAll', () async {
    final container = ProviderContainer(
      overrides: [
        memoryRepositoryProvider.overrideWithValue(InMemoryMemoryRepository()),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(memoryProvider.notifier);
    final created = await notifier.add(
      content: 'Uses macOS with Apple M2',
      category: 'profile',
    );
    expect(container.read(memoryProvider).length, 1);

    await notifier.update(
      id: created.id,
      content: 'Uses macOS on Apple M2 with 16 GB RAM',
    );
    expect(container.read(memoryProvider).first.content, contains('16 GB RAM'));

    final exported = await notifier.exportJson();
    final decoded = jsonDecode(exported) as List<dynamic>;
    expect(decoded.length, 1);

    await notifier.delete(created.id);
    expect(container.read(memoryProvider), isEmpty);

    await notifier.add(content: 'Temp entry');
    await notifier.clearAll();
    expect(container.read(memoryProvider), isEmpty);
  });
}
