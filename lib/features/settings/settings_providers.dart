import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/app_channel.dart';
import '../../core/tools/skill_repository.dart';
import '../../core/tools/tool_models.dart';
import 'settings_model.dart';

const _uuid = Uuid();

class SettingsNotifier extends Notifier<AppSettings> {
  static String get _prefsKey => '${AppChannel.current.prefsPrefix}settings_v1';

  @override
  AppSettings build() {
    Future.microtask(_load);
    return const AppSettings();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        state = AppSettings.fromJson(decoded);
      }
    } catch (_) {}
  }

  Future<void> _save(AppSettings next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(next.toJson()));
    } catch (_) {}
  }

  Future<void> update(AppSettings Function(AppSettings current) transform) =>
      _save(transform(state));

  Future<void> setThemeMode(ThemeMode mode) =>
      update((s) => s.copyWith(themeMode: mode));
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

final skillRepositoryProvider = Provider<SkillRepository>(
  (ref) => createSkillRepository(),
);

class SkillsNotifier extends Notifier<List<SkillDefinition>> {
  bool _loaded = false;
  bool _mutated = false;

  @override
  List<SkillDefinition> build() {
    Future.microtask(_load);
    return kBuiltInSkills;
  }

  Future<void> _load() async {
    if (_loaded) return;
    final repo = ref.read(skillRepositoryProvider);
    final loaded = await repo.loadAll();
    _loaded = true;
    if (!_mutated) {
      state = loaded;
    }
  }

  Future<void> toggleSkill(String skillId, bool enabled) async {
    _mutated = true;
    final next = [
      for (final skill in state)
        if (skill.id == skillId) skill.copyWith(enabled: enabled) else skill,
    ];
    state = next;
    await ref.read(skillRepositoryProvider).saveCustomSkills(next);
  }

  Future<void> addCustomSkill({
    required String name,
    required String handle,
    required String description,
    required String instructions,
    List<String> toolIds = const [],
  }) async {
    _mutated = true;
    final cleanHandle = handle
        .toLowerCase()
        .replaceAll(RegExp(r'^@+'), '')
        .replaceAll(RegExp(r'[^a-z0-9_-]'), '-');
    final skill = SkillDefinition(
      id: 'custom:${_uuid.v4()}',
      name: name.trim(),
      handle: cleanHandle.isEmpty ? 'custom' : cleanHandle,
      description: description.trim().isEmpty
          ? 'Custom skill'
          : description.trim(),
      instructions: instructions.trim(),
      toolIds: toolIds,
      isBuiltIn: false,
      enabled: true,
    );
    final next = [...state, skill];
    state = next;
    await ref.read(skillRepositoryProvider).saveCustomSkills(next);
  }

  Future<void> deleteCustomSkill(String skillId) async {
    _mutated = true;
    final next = state.where((s) => s.id != skillId || s.isBuiltIn).toList();
    state = next;
    await ref.read(skillRepositoryProvider).saveCustomSkills(next);
  }
}

final skillsProvider = NotifierProvider<SkillsNotifier, List<SkillDefinition>>(
  SkillsNotifier.new,
);
