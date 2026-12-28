import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/memory/memory_providers.dart';
import 'project_models.dart';
import 'project_repository.dart';

const _uuid = Uuid();

final projectRepositoryProvider = Provider<ProjectRepository>(
  (ref) => createProjectRepository(),
);

class ProjectListNotifier extends Notifier<List<Project>> {
  bool _loaded = false;
  bool _mutated = false;

  @override
  List<Project> build() {
    Future.microtask(load);
    return const [];
  }

  Future<void> load() async {
    if (_loaded) return;
    final loaded = await ref.read(projectRepositoryProvider).loadAll();
    _loaded = true;
    if (!_mutated) state = loaded;
  }

  Future<Project> create({
    required String name,
    String customInstructions = '',
    bool isolatedMemory = true,
    List<String> attachedFilePaths = const [],
    List<String> authorizedFolderPaths = const [],
    String? styleId,
  }) async {
    _mutated = true;
    final now = DateTime.now();
    final project = Project(
      id: _uuid.v4(),
      name: name.trim().isEmpty ? 'Untitled project' : name.trim(),
      customInstructions: customInstructions.trim(),
      isolatedMemory: isolatedMemory,
      attachedFilePaths: attachedFilePaths,
      authorizedFolderPaths: authorizedFolderPaths,
      styleId: styleId,
      createdAt: now,
      updatedAt: now,
    );
    final next = [project, ...state];
    state = next;
    await ref.read(projectRepositoryProvider).saveAll(next);
    return project;
  }

  Future<void> updateProject(Project updated) async {
    _mutated = true;
    final next = [
      for (final p in state)
        if (p.id == updated.id)
          updated.copyWith(updatedAt: DateTime.now())
        else
          p,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    state = next;
    await ref.read(projectRepositoryProvider).saveAll(next);
  }

  Future<void> rename(String projectId, String newName) async {
    final target = state.where((p) => p.id == projectId).firstOrNull;
    if (target == null || newName.trim().isEmpty) return;
    await updateProject(target.copyWith(name: newName.trim()));
  }

  Future<void> toggleArchive(String projectId) async {
    final target = state.where((p) => p.id == projectId).firstOrNull;
    if (target == null) return;
    await updateProject(target.copyWith(archived: !target.archived));
  }

  Future<void> delete(String projectId) async {
    _mutated = true;
    final next = state.where((p) => p.id != projectId).toList();
    state = next;
    if (ref.read(activeProjectIdProvider) == projectId) {
      ref.read(activeProjectIdProvider.notifier).select(null);
    }
    await ref.read(projectRepositoryProvider).saveAll(next);
    await ref.read(memoryProvider.notifier).deleteProjectStore(projectId);
  }
}

final projectListProvider =
    NotifierProvider<ProjectListNotifier, List<Project>>(
      ProjectListNotifier.new,
    );

class ActiveProjectIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? projectId) => state = projectId;
}

final activeProjectIdProvider =
    NotifierProvider<ActiveProjectIdNotifier, String?>(
      ActiveProjectIdNotifier.new,
    );

final activeProjectProvider = Provider<Project?>((ref) {
  final id = ref.watch(activeProjectIdProvider);
  if (id == null) return null;
  for (final project in ref.watch(projectListProvider)) {
    if (project.id == id) return project;
  }
  return null;
});
