import 'project_models.dart';
import 'project_repository_stub.dart'
    if (dart.library.io) 'project_repository_io.dart';

abstract class ProjectRepository {
  Future<List<Project>> loadAll();
  Future<void> saveAll(List<Project> projects);
}

ProjectRepository createProjectRepository() => createPlatformProjectRepository();

class InMemoryProjectRepository implements ProjectRepository {
  List<Project> _projects = [];

  @override
  Future<List<Project>> loadAll() async => List.of(_projects);

  @override
  Future<void> saveAll(List<Project> projects) async {
    _projects = List.of(projects);
  }
}
