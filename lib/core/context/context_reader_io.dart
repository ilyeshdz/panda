import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'attachment.dart';

const int _maxFileBytes = 24 * 1024;
const int _maxFolderEntries = 40;
const int _maxFolderSnippets = 5;
const int _maxSnippetBytes = 4 * 1024;

Future<String> buildPlatformContextPrompt({
  required String prompt,
  required List<ChatAttachment> attachments,
}) async {
  if (attachments.isEmpty) return prompt;

  final buffer = StringBuffer();

  for (final action in attachments.where(
    (a) => a.type == AttachmentType.action,
  )) {
    final instruction = action.promptInstruction;
    if (instruction != null && instruction.isNotEmpty) {
      buffer.writeln('[Action ${action.label}]: $instruction');
    }
  }

  for (final file in attachments.where((a) => a.type == AttachmentType.file)) {
    final filePath = file.path;
    if (filePath == null || filePath.isEmpty) continue;
    buffer.writeln(await readFileContext(filePath, label: file.label));
  }

  for (final folder in attachments.where(
    (a) => a.type == AttachmentType.folder,
  )) {
    final folderPath = folder.path;
    if (folderPath == null || folderPath.isEmpty) continue;
    buffer.writeln(await readFolderContext(folderPath, label: folder.label));
  }

  if (buffer.isNotEmpty) {
    buffer.writeln();
  }
  buffer.write(prompt);
  return buffer.toString();
}

Future<String> readFileContext(String filePath, {String? label}) async {
  final name = label ?? p.basename(filePath);
  final file = File(filePath);
  if (!await file.exists()) {
    return '[File: $name — could not be found on disk]';
  }

  try {
    final bytes = await file.readAsBytes();
    if (_looksBinary(bytes)) {
      return '[File: $name — binary file skipped (${bytes.length} bytes)]';
    }

    final truncated = bytes.length > _maxFileBytes;
    final slice = truncated ? bytes.sublist(0, _maxFileBytes) : bytes;
    final text = utf8.decode(slice, allowMalformed: true);
    final suffix = truncated
        ? '\n... [truncated at ${_maxFileBytes ~/ 1024} KB]'
        : '';
    return '--- File: $name ---\n$text$suffix\n--- End of $name ---';
  } catch (error) {
    return '[File: $name — could not be read: $error]';
  }
}

Future<String> readFolderContext(String folderPath, {String? label}) async {
  final name = label ?? p.basename(folderPath);
  final dir = Directory(folderPath);
  if (!await dir.exists()) {
    return '[Folder: $name — could not be found on disk]';
  }

  final entries = <String>[];
  final snippetFiles = <File>[];

  try {
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      final relative = p.relative(entity.path, from: folderPath);
      if (_shouldSkipPath(relative)) continue;

      if (entries.length < _maxFolderEntries) {
        entries.add(entity is Directory ? '$relative/' : relative);
      }

      if (entity is File &&
          snippetFiles.length < _maxFolderSnippets &&
          _isReadableTextExtension(entity.path)) {
        snippetFiles.add(entity);
      }

      if (entries.length >= _maxFolderEntries &&
          snippetFiles.length >= _maxFolderSnippets) {
        break;
      }
    }
  } catch (error) {
    return '[Folder: $name — could not be read: $error]';
  }

  final buffer = StringBuffer();
  buffer.writeln('--- Folder: $name ---');
  if (entries.isEmpty) {
    buffer.writeln('(Empty folder)');
  } else {
    buffer.writeln('Contents:');
    for (final entry in entries) {
      buffer.writeln('- $entry');
    }
  }

  for (final file in snippetFiles) {
    try {
      final bytes = await file.readAsBytes();
      if (_looksBinary(bytes)) continue;
      final truncated = bytes.length > _maxSnippetBytes;
      final slice = truncated ? bytes.sublist(0, _maxSnippetBytes) : bytes;
      final text = utf8.decode(slice, allowMalformed: true);
      final rel = p.relative(file.path, from: folderPath);
      buffer.writeln('\nSnippet ($rel):');
      buffer.writeln(text);
      if (truncated) {
        buffer.writeln('... [truncated]');
      }
    } catch (_) {}
  }

  buffer.writeln('--- End of folder $name ---');
  return buffer.toString();
}

bool _looksBinary(List<int> bytes) {
  final sampleLength = bytes.length < 512 ? bytes.length : 512;
  for (var i = 0; i < sampleLength; i++) {
    if (bytes[i] == 0) return true;
  }
  return false;
}

bool _shouldSkipPath(String relative) {
  final parts = p.split(relative);
  for (final part in parts) {
    if (part == '.git' ||
        part == 'node_modules' ||
        part == '.dart_tool' ||
        part == 'build' ||
        part == '.DS_Store') {
      return true;
    }
  }
  return false;
}

bool _isReadableTextExtension(String path) {
  const extensions = {
    '.txt',
    '.md',
    '.json',
    '.yaml',
    '.yml',
    '.toml',
    '.xml',
    '.csv',
    '.dart',
    '.py',
    '.js',
    '.ts',
    '.tsx',
    '.jsx',
    '.rs',
    '.go',
    '.java',
    '.kt',
    '.swift',
    '.c',
    '.cpp',
    '.h',
    '.html',
    '.css',
    '.sql',
    '.sh',
  };
  return extensions.contains(p.extension(path).toLowerCase());
}
