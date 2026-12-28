import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/context/attachment.dart';
import 'package:inline_ai/core/context/context_reader.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('inline_ai_ctx_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('reads text file and includes action instruction', () async {
    final file = File(p.join(tempDir.path, 'notes.txt'));
    await file.writeAsString('Local AI keeps data private.');

    const reader = ContextReader();
    final output = await reader.buildUserPrompt(
      prompt: 'Summarize this note',
      attachments: [
        ChatAttachment(
          id: 'action:summarize',
          type: AttachmentType.action,
          label: '@summarize',
          actionId: 'summarize',
          promptInstruction: 'Keep it brief.',
        ),
        ChatAttachment(
          id: 'file:notes',
          type: AttachmentType.file,
          label: 'notes.txt',
          path: file.path,
        ),
      ],
    );

    expect(output, contains('[Action @summarize]: Keep it brief.'));
    expect(output, contains('Local AI keeps data private.'));
    expect(output, contains('Summarize this note'));
  });

  test('skips binary files safely', () async {
    final binFile = File(p.join(tempDir.path, 'image.bin'));
    await binFile.writeAsBytes([0, 1, 2, 3, 0, 255]);

    const reader = ContextReader();
    final output = await reader.buildUserPrompt(
      prompt: 'Check this',
      attachments: [
        ChatAttachment(
          id: 'file:bin',
          type: AttachmentType.file,
          label: 'image.bin',
          path: binFile.path,
        ),
      ],
    );

    expect(output, contains('binary file skipped'));
  });

  test('truncates oversized files', () async {
    final bigFile = File(p.join(tempDir.path, 'big.txt'));
    await bigFile.writeAsString('a' * (30 * 1024));

    const reader = ContextReader();
    final output = await reader.buildUserPrompt(
      prompt: 'Read this',
      attachments: [
        ChatAttachment(
          id: 'file:big',
          type: AttachmentType.file,
          label: 'big.txt',
          path: bigFile.path,
        ),
      ],
    );

    expect(output, contains('truncated at 24 KB'));
  });

  test('summarizes folder contents and includes text snippets', () async {
    final sub = Directory(p.join(tempDir.path, 'docs'));
    await sub.create();
    await File(p.join(sub.path, 'readme.md')).writeAsString('# Inline AI');

    const reader = ContextReader();
    final output = await reader.buildUserPrompt(
      prompt: 'Inspect folder',
      attachments: [
        ChatAttachment(
          id: 'folder:root',
          type: AttachmentType.folder,
          label: 'project',
          path: tempDir.path,
        ),
      ],
    );

    expect(output, contains('readme.md'));
    expect(output, contains('# Inline AI'));
  });
}
