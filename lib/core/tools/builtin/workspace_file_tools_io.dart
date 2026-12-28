import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../tool_models.dart';

const int _maxEntries = 120;
const int _maxSearchHits = 40;
const int _maxReadBytes = 32 * 1024;
const Set<String> _skipDirs = {
  '.git',
  'node_modules',
  '.dart_tool',
  'build',
  'Pods',
  '__pycache__',
};

bool checkPathAuthorized(String targetPath, List<String> authorizedRoots) {
  if (targetPath.trim().isEmpty || authorizedRoots.isEmpty) return false;
  final canonicalTarget = p.normalize(File(targetPath).absolute.path);
  for (final root in authorizedRoots) {
    final canonicalRoot = p.normalize(Directory(root).absolute.path);
    if (canonicalTarget == canonicalRoot ||
        p.isWithin(canonicalRoot, canonicalTarget)) {
      return true;
    }
  }
  return false;
}

ToolExecutionRecord _denied(String id, String name, String path) =>
    ToolExecutionRecord(
      toolId: id,
      toolName: name,
      summary: 'Access denied',
      output:
          'Path "$path" is outside this project\'s authorized folders. Add the folder in Project settings to allow access.',
      succeeded: false,
      status: ToolExecutionStatus.failed,
      durationMs: 0,
      query: path,
    );

Future<ToolExecutionRecord> executeListDirectory(
  Map<String, dynamic> args,
  List<String> roots,
) async {
  final sw = Stopwatch()..start();
  final rawPath = (args['path'] as String? ?? '').trim();
  final target = rawPath.isEmpty && roots.isNotEmpty ? roots.first : rawPath;
  final recursive = args['recursive'] as bool? ?? false;

  if (!checkPathAuthorized(target, roots)) {
    return _denied('list_directory', 'List folder', target);
  }

  final dir = Directory(target);
  if (!await dir.exists()) {
    return ToolExecutionRecord(
      toolId: 'list_directory',
      toolName: 'List folder',
      summary: 'Folder not found',
      output: 'Directory "$target" does not exist.',
      succeeded: false,
      status: ToolExecutionStatus.failed,
      durationMs: sw.elapsedMilliseconds,
      query: target,
    );
  }

  final items = <String>[];
  await for (final entity in dir.list(
    recursive: recursive,
    followLinks: false,
  )) {
    final rel = p.relative(entity.path, from: dir.path);
    if (p.split(rel).any(_skipDirs.contains)) continue;
    items.add(entity is Directory ? '$rel/' : rel);
    if (items.length >= _maxEntries) break;
  }
  items.sort();
  sw.stop();

  return ToolExecutionRecord(
    toolId: 'list_directory',
    toolName: 'List folder',
    summary: 'Listed ${items.length} item${items.length == 1 ? '' : 's'}',
    output: items.isEmpty ? '(Empty folder)' : items.join('\n'),
    succeeded: true,
    status: ToolExecutionStatus.succeeded,
    durationMs: sw.elapsedMilliseconds,
    query: target,
  );
}

Future<ToolExecutionRecord> executeSearchFiles(
  Map<String, dynamic> args,
  List<String> roots,
) async {
  final sw = Stopwatch()..start();
  final query = (args['query'] as String? ?? '').trim();
  final requestedFolder = (args['folder'] as String? ?? '').trim();
  final searchRoots = requestedFolder.isNotEmpty
      ? (checkPathAuthorized(requestedFolder, roots) ? [requestedFolder] : null)
      : roots;

  if (searchRoots == null) {
    return _denied('search_files', 'Search files', requestedFolder);
  }
  if (query.isEmpty) {
    return const ToolExecutionRecord(
      toolId: 'search_files',
      toolName: 'Search files',
      summary: 'Empty query',
      output: 'Provide a filename or text query to search.',
      succeeded: false,
      status: ToolExecutionStatus.failed,
      durationMs: 0,
    );
  }

  final lowerQ = query.toLowerCase();
  final hits = <String>[];

  for (final rootPath in searchRoots) {
    final root = Directory(rootPath);
    if (!await root.exists()) continue;

    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (hits.length >= _maxSearchHits) break;
      if (entity is! File) continue;
      final rel = p.relative(entity.path, from: rootPath);
      if (p.split(rel).any(_skipDirs.contains)) continue;

      if (p.basename(entity.path).toLowerCase().contains(lowerQ)) {
        hits.add('[file] $rel');
      }

      try {
        final len = await entity.length();
        if (len == 0 || len > 512 * 1024) continue;
        final bytes = await entity.readAsBytes();
        if (_looksBinary(bytes)) continue;
        final lines = utf8.decode(bytes, allowMalformed: true).split('\n');
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].toLowerCase().contains(lowerQ)) {
            final snippet = lines[i].trim();
            hits.add(
              '$rel:${i + 1}: ${snippet.length > 140 ? '${snippet.substring(0, 140)}…' : snippet}',
            );
            if (hits.length >= _maxSearchHits) break;
          }
        }
      } catch (_) {}
    }
  }
  sw.stop();

  return ToolExecutionRecord(
    toolId: 'search_files',
    toolName: 'Search files',
    summary: hits.isEmpty
        ? 'No matches for "$query"'
        : 'Found ${hits.length} match${hits.length == 1 ? '' : 'es'}',
    output: hits.isEmpty ? 'No matching files or lines found.' : hits.join('\n'),
    succeeded: true,
    status: ToolExecutionStatus.succeeded,
    durationMs: sw.elapsedMilliseconds,
    query: query,
  );
}

Future<ToolExecutionRecord> executeReadFile(
  Map<String, dynamic> args,
  List<String> roots,
) async {
  final sw = Stopwatch()..start();
  final filePath = (args['path'] as String? ?? '').trim();
  if (!checkPathAuthorized(filePath, roots)) {
    return _denied('read_file', 'Read file', filePath);
  }
  final file = File(filePath);
  if (!await file.exists()) {
    return ToolExecutionRecord(
      toolId: 'read_file',
      toolName: 'Read file',
      summary: 'File not found',
      output: 'File "$filePath" does not exist.',
      succeeded: false,
      status: ToolExecutionStatus.failed,
      durationMs: sw.elapsedMilliseconds,
      query: filePath,
    );
  }

  final bytes = await file.readAsBytes();
  if (_looksBinary(bytes)) {
    return ToolExecutionRecord(
      toolId: 'read_file',
      toolName: 'Read file',
      summary: 'Binary file skipped',
      output: 'Cannot display binary file ${p.basename(filePath)}.',
      succeeded: false,
      status: ToolExecutionStatus.failed,
      durationMs: sw.elapsedMilliseconds,
      query: filePath,
    );
  }

  final text = utf8.decode(
    bytes.length > _maxReadBytes ? bytes.sublist(0, _maxReadBytes) : bytes,
    allowMalformed: true,
  );
  final lines = text.split('\n');
  final startLine = ((args['start_line'] as int?) ?? 1).clamp(1, lines.length);
  final endLine = ((args['end_line'] as int?) ?? lines.length).clamp(
    startLine,
    lines.length,
  );
  final slice = lines.sublist(startLine - 1, endLine).join('\n');
  sw.stop();

  return ToolExecutionRecord(
    toolId: 'read_file',
    toolName: 'Read file',
    summary: 'Read ${p.basename(filePath)} (L$startLine-$endLine)',
    output: slice,
    succeeded: true,
    status: ToolExecutionStatus.succeeded,
    durationMs: sw.elapsedMilliseconds,
    query: filePath,
  );
}

Future<ToolExecutionRecord> executeCreateFile(
  Map<String, dynamic> args,
  List<String> roots,
) async {
  final sw = Stopwatch()..start();
  final filePath = (args['path'] as String? ?? '').trim();
  final content = args['content'] as String? ?? '';
  if (!checkPathAuthorized(filePath, roots)) {
    return _denied('create_file', 'Create file', filePath);
  }
  final file = File(filePath);
  if (!await file.parent.exists()) {
    await file.parent.create(recursive: true);
  }
  await file.writeAsString(content, flush: true);
  sw.stop();

  return ToolExecutionRecord(
    toolId: 'create_file',
    toolName: 'Create file',
    summary: 'Created ${p.basename(filePath)}',
    output: 'Successfully created $filePath (${content.length} chars).',
    succeeded: true,
    status: ToolExecutionStatus.succeeded,
    durationMs: sw.elapsedMilliseconds,
    query: filePath,
  );
}

Future<ToolExecutionRecord> executeEditFile(
  Map<String, dynamic> args,
  List<String> roots,
) async {
  final sw = Stopwatch()..start();
  final filePath = (args['path'] as String? ?? '').trim();
  final oldText = args['old_text'] as String? ?? '';
  final newText = args['new_text'] as String? ?? '';
  if (!checkPathAuthorized(filePath, roots)) {
    return _denied('edit_file', 'Edit file', filePath);
  }
  final file = File(filePath);
  if (!await file.exists()) {
    return ToolExecutionRecord(
      toolId: 'edit_file',
      toolName: 'Edit file',
      summary: 'File not found',
      output: 'File "$filePath" does not exist.',
      succeeded: false,
      status: ToolExecutionStatus.failed,
      durationMs: sw.elapsedMilliseconds,
      query: filePath,
    );
  }
  final current = await file.readAsString();
  if (oldText.isEmpty || !current.contains(oldText)) {
    return ToolExecutionRecord(
      toolId: 'edit_file',
      toolName: 'Edit file',
      summary: 'Target text not found',
      output: 'Could not find the requested text to replace in $filePath.',
      succeeded: false,
      status: ToolExecutionStatus.failed,
      durationMs: sw.elapsedMilliseconds,
      query: filePath,
    );
  }
  final updated = current.replaceFirst(oldText, newText);
  await file.writeAsString(updated, flush: true);
  sw.stop();

  return ToolExecutionRecord(
    toolId: 'edit_file',
    toolName: 'Edit file',
    summary: 'Edited ${p.basename(filePath)}',
    output: 'Successfully updated $filePath.',
    succeeded: true,
    status: ToolExecutionStatus.succeeded,
    durationMs: sw.elapsedMilliseconds,
    query: filePath,
  );
}

Future<ToolExecutionRecord> executeCreateDirectory(
  Map<String, dynamic> args,
  List<String> roots,
) async {
  final sw = Stopwatch()..start();
  final dirPath = (args['path'] as String? ?? '').trim();
  if (!checkPathAuthorized(dirPath, roots)) {
    return _denied('create_directory', 'Create folder', dirPath);
  }
  final dir = Directory(dirPath);
  await dir.create(recursive: true);
  sw.stop();

  return ToolExecutionRecord(
    toolId: 'create_directory',
    toolName: 'Create folder',
    summary: 'Created ${p.basename(dirPath)}/',
    output: 'Successfully created folder $dirPath.',
    succeeded: true,
    status: ToolExecutionStatus.succeeded,
    durationMs: sw.elapsedMilliseconds,
    query: dirPath,
  );
}

bool _looksBinary(List<int> bytes) {
  final n = bytes.length < 512 ? bytes.length : 512;
  for (var i = 0; i < n; i++) {
    if (bytes[i] == 0) return true;
  }
  return false;
}
