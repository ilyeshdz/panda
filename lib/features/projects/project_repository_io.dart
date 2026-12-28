import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/config/app_channel.dart';
import 'project_models.dart';
import 'project_repository.dart';

ProjectRepository createPlatformProjectRepository() =>
    LocalFileProjectRepository();

class LocalFileProjectRepository implements ProjectRepository {
  LocalFileProjectRepository({File? file}) : _customFile = file;

  final File? _customFile;

  Future<File> _resolveFile() async {
    if (_customFile != null) return _customFile;
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, AppChannel.current.storageSubdir));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File(p.join(dir.path, 'projects.json'));
  }

  @override
  Future<List<Project>> loadAll() async {
    try {
      final file = await _resolveFile();
      if (!await file.exists()) return const [];
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final list = decoded
          .whereType<Map<String, dynamic>>()
          .map(Project.fromJson)
          .toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveAll(List<Project> projects) async {
    final file = await _resolveFile();
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }
    final temp = File('${file.path}.tmp');
    final encoded = const JsonEncoder.withIndent('  ').convert(
      projects.map((e) => e.toJson()).toList(),
    );
    await temp.writeAsString(encoded, flush: true);
    await temp.rename(file.path);
  }
}
