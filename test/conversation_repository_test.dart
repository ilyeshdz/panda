import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/inference/auto_router.dart';
import 'package:inline_ai/core/inference/inference_engine.dart';
import 'package:inline_ai/features/conversations/conversation_models.dart';
import 'package:inline_ai/features/conversations/conversation_repository_io.dart';

void main() {
  late Directory tempDir;
  late LocalFileConversationRepository repo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('inline_ai_conv_test_');
    repo = LocalFileConversationRepository(directory: tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('saves, loads sorted by updatedAt, and deletes conversations', () async {
    final older = Conversation(
      id: 'conv-1',
      title: 'Older chat',
      createdAt: DateTime(2026, 12, 20),
      updatedAt: DateTime(2026, 12, 20),
      messages: [
        ChatMessage(
          id: 'm-1',
          role: ChatRole.user,
          content: 'Hello',
          createdAt: DateTime(2026, 12, 20),
        ),
      ],
    );
    final newer = Conversation(
      id: 'conv-2',
      title: 'Newer chat',
      createdAt: DateTime(2026, 12, 25),
      updatedAt: DateTime(2026, 12, 25),
      messages: [
        ChatMessage(
          id: 'm-2',
          role: ChatRole.assistant,
          content: 'Hi there!',
          createdAt: DateTime(2026, 12, 25),
          modelDisplayName: 'Qwen2.5 3B',
          autoRouteTier: AutoRouteTier.fast,
        ),
      ],
    );

    await repo.save(older);
    await repo.save(newer);

    final loaded = await repo.loadAll();
    expect(loaded.length, 2);
    expect(loaded.first.id, 'conv-2');
    expect(loaded.first.messages.first.autoRouteTier, AutoRouteTier.fast);
    expect(loaded.last.id, 'conv-1');

    await repo.delete('conv-2');
    final afterDelete = await repo.loadAll();
    expect(afterDelete.length, 1);
    expect(afterDelete.first.id, 'conv-1');
  });
}
