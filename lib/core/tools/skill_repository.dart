import 'tool_models.dart';
import 'skill_repository_stub.dart'
    if (dart.library.io) 'skill_repository_io.dart';

abstract class SkillRepository {
  Future<List<SkillDefinition>> loadAll();
  Future<void> saveCustomSkills(List<SkillDefinition> skills);
}

SkillRepository createSkillRepository() => createPlatformSkillRepository();

class InMemorySkillRepository implements SkillRepository {
  List<SkillDefinition> _custom = [];

  @override
  Future<List<SkillDefinition>> loadAll() async {
    return [...kBuiltInSkills, ..._custom];
  }

  @override
  Future<void> saveCustomSkills(List<SkillDefinition> skills) async {
    _custom = skills.where((s) => !s.isBuiltIn).toList();
  }
}
