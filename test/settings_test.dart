import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/tools/skill_repository.dart';
import 'package:inline_ai/features/settings/settings_model.dart';
import 'package:inline_ai/features/settings/settings_providers.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

void main() {
  test('AppSettings defaults enable code execution, auto-download, and system theme', () {
    const settings = AppSettings();
    expect(settings.themeMode, ThemeMode.system);
    expect(settings.enableCodeExecution, isTrue);
    expect(settings.autoDownloadModels, isTrue);
    expect(settings.confirmSensitiveActions, isTrue);
    expect(settings.showAmbientGlow, isTrue);
    expect(settings.showTechnicalDetails, isFalse);

    final roundTrip = AppSettings.fromJson(
      settings.copyWith(themeMode: ThemeMode.dark, responseStyle: 'precise').toJson(),
    );
    expect(roundTrip.themeMode, ThemeMode.dark);
    expect(roundTrip.responseStyle, 'precise');
    expect(roundTrip.temperature, 0.2);
  });

  test('SkillsNotifier adds, toggles, and deletes custom skills', () async {
    final container = ProviderContainer(
      overrides: [
        skillRepositoryProvider.overrideWithValue(InMemorySkillRepository()),
      ],
    );
    addTearDown(container.dispose);

    final initialCount = container.read(skillsProvider).length;
    await container.read(skillsProvider.notifier).addCustomSkill(
      name: 'Meeting Notes',
      handle: '@meetings',
      description: 'Extract decisions and action items',
      instructions: 'Summarize into decisions, owners, and due dates.',
    );

    final afterAdd = container.read(skillsProvider);
    expect(afterAdd.length, initialCount + 1);
    final custom = afterAdd.last;
    expect(custom.handle, 'meetings');
    expect(custom.isBuiltIn, isFalse);
    expect(custom.enabled, isTrue);

    await container.read(skillsProvider.notifier).toggleSkill(custom.id, false);
    expect(container.read(skillsProvider).last.enabled, isFalse);

    await container.read(skillsProvider.notifier).deleteCustomSkill(custom.id);
    expect(container.read(skillsProvider).length, initialCount);
  });
}
