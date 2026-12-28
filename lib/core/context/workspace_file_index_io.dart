import 'dart:io';

import 'package:path/path.dart' as p;

import 'workspace_file_index.dart';

const Set<String> _ignoredDirs = {
  '.git',
  'node_modules',
  '.dart_tool',
  'build',
  '.idea',
  '.vscode',
  'Pods',
  'DerivedData',
  '__pycache__',
  '.venv',
  'target',
};

const Set<String> _binaryExtensions = {
  '.png',
  '.jpg',
  '.jpeg',
  '.gif',
  '.webp',
  '.ico',
  '.icns',
  '.pdf',
  '.zip',
  '.tar',
  '.gz',
  '.dmg',
  '.app',
  '.gguf',
  '.bin',
  '.dylib',
  '.so',
  '.exe',
  '.mp3',
  '.wav',
  '.mp4',
  '.mov',
};

Future<List<IndexedFileEntry>> buildPlatformFileIndex({
  required List<String> authorizedFolders,
  List<String> extraFiles = const [],
  int maxEntries = 2000,
}) async {
  final results = <IndexedFileEntry>[];
  final seen = <String>{};

  for (final filePath in extraFiles) {
    if (results.length >= maxEntries) break;
    final file = File(filePath);
    if (!await file.exists()) continue;
    final canonical = p.normalize(file.absolute.path);
    if (!seen.add(canonical)) continue;
    try {
      final stat = await file.stat();
      results.add(
        IndexedFileEntry(
          name: p.basename(canonical),
          relativePath: p.basename(canonical),
          absolutePath: canonical,
          sizeBytes: stat.size,
        ),
      );
    } catch (_) {}
  }

  for (final folderPath in authorizedFolders) {
    if (results.length >= maxEntries) break;
    final root = Directory(folderPath);
    if (!await root.exists()) continue;
    final rootCanonical = p.normalize(root.absolute.path);
    final rootName = p.basename(rootCanonical);

    try {
      await for (final entity in root.list(
        recursive: true,
        followLinks: false,
      )) {
        if (results.length >= maxEntries) break;
        if (entity is! File) continue;

        final canonical = p.normalize(entity.absolute.path);
        final rel = p.relative(canonical, from: rootCanonical);
        final parts = p.split(rel);
        if (parts.any(_ignoredDirs.contains)) continue;
        if (_binaryExtensions.contains(p.extension(canonical).toLowerCase())) {
          continue;
        }
        if (!seen.add(canonical)) continue;

        try {
          final stat = await entity.stat();
          results.add(
            IndexedFileEntry(
              name: p.basename(canonical),
              relativePath: authorizedFolders.length > 1
                  ? p.join(rootName, rel)
                  : rel,
              absolutePath: canonical,
              sizeBytes: stat.size,
            ),
          );
        } catch (_) {}
      }
    } catch (_) {}
  }

  return results;
}
