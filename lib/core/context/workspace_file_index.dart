import 'workspace_file_index_stub.dart'
    if (dart.library.io) 'workspace_file_index_io.dart';

/// Indexed reference to a file inside a user-authorized project folder or
/// attached explicitly to the workspace.
class IndexedFileEntry {
  const IndexedFileEntry({
    required this.name,
    required this.relativePath,
    required this.absolutePath,
    required this.sizeBytes,
  });

  final String name;
  final String relativePath;
  final String absolutePath;
  final int sizeBytes;
}

/// Scans authorized folders safely (skipping VCS/build/binary artifacts) so
/// the `#` file picker stays instant and never dumps entire folders into context.
class WorkspaceFileIndex {
  const WorkspaceFileIndex();

  Future<List<IndexedFileEntry>> indexFolders({
    required List<String> authorizedFolders,
    List<String> extraFiles = const [],
    int maxEntries = 2000,
  }) => buildPlatformFileIndex(
    authorizedFolders: authorizedFolders,
    extraFiles: extraFiles,
    maxEntries: maxEntries,
  );

  /// Fast case-insensitive fuzzy filter ranking exact filename matches first.
  static List<IndexedFileEntry> search(
    List<IndexedFileEntry> entries,
    String query, {
    int limit = 12,
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return entries.take(limit).toList();

    final scored = <({IndexedFileEntry entry, int score})>[];
    for (final entry in entries) {
      final name = entry.name.toLowerCase();
      final rel = entry.relativePath.toLowerCase();
      int? score;
      if (name == q) {
        score = 100;
      } else if (name.startsWith(q)) {
        score = 80;
      } else if (name.contains(q)) {
        score = 60;
      } else if (rel.contains(q)) {
        score = 40;
      }
      if (score != null) {
        scored.add((entry: entry, score: score));
      }
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(limit).map((s) => s.entry).toList();
  }
}
