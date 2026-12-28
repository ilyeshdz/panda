import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../config/app_channel.dart';
import 'skill_repository.dart';
import 'tool_models.dart';

SkillRepository createPlatformSkillRepository() => LocalFileSkillRepository();

class LocalFileSkillRepository implements SkillRepository {
  LocalFileSkillRepository({File? file}) : _customFile = file;

  final File? _customFile;

  Future<File> _resolveFile() async {
    if (_customFile != null) return _customFile;
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, AppChannel.current.storageSubdir));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File(p.join(dir.path, 'skills.json'));
  }

  @override
  Future<List<SkillDefinition>> loadAll() async {
    final custom = <SkillDefinition>[];
    try {
      final file = await _resolveFile();
      if (await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              custom.add(SkillDefinition.fromJson(item));
            }
          }
        }
      }
    } catch (_) {}
    return [...kBuiltInSkills, ...custom];
  }

  @override
  Future<void> saveCustomSkills(List<SkillDefinition> skills) async {
    final file = await _resolveFile();
    final customOnly = skills.where((s) => !s.isBuiltIn).toList();
    final encoded = const JsonEncoder.withIndent('  ').convert(
      customOnly.map((s) => s.toJson()).toList(),
    );
    await file.writeAsString(encoded, flush: true);
  }
}
