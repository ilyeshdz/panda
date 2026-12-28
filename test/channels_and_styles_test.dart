import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/config/app_channel.dart';
import 'package:inline_ai/features/settings/settings_model.dart';
import 'package:inline_ai/features/settings/style_model.dart';

void main() {
  test('AppChannel separates Stable and Canary identities and storage paths', () {
    expect(AppChannel.stable.displayName, 'panda');
    expect(AppChannel.canary.displayName, 'panda canary');
    expect(AppChannel.stable.bundleId, isNot(AppChannel.canary.bundleId));
    expect(
      AppChannel.stable.storageSubdir,
      isNot(AppChannel.canary.storageSubdir),
    );
    expect(AppChannel.stable.prefsPrefix, isNot(AppChannel.canary.prefsPrefix));
    expect(AppChannel.stable.isCanary, isFalse);
    expect(AppChannel.canary.isCanary, isTrue);
  });

  test('ExperimentalFlags round-trip via JSON', () {
    const flags = ExperimentalFlags(
      semanticMemorySearch: true,
      q4KvCache: true,
    );
    final restored = ExperimentalFlags.fromJson(flags.toJson());
    expect(restored.semanticMemorySearch, isTrue);
    expect(restored.q4KvCache, isTrue);
    expect(restored.multiStepToolPlanner, isFalse);
    expect(restored.inlineFileDiffPreview, isFalse);
  });

  test('Custom styles override global style in system prompt and serialize cleanly', () {
    const tutor = AiStyle(
      id: 'custom_tutor',
      name: 'Study Tutor',
      description: 'Teaches step by step',
      tone: 'warm',
      length: 'medium',
      detailLevel: 'detailed',
      instructions: 'Ask one check-in question at the end.',
    );

    final settings = const AppSettings().copyWith(
      customStyles: const [tutor],
      activeStyleId: tutor.id,
    );
    final restored = AppSettings.fromJson(settings.toJson());
    expect(restored.customStyles.map((s) => s.id), contains(tutor.id));

    final prompt = PersonalizationPromptBuilder.build(
      settings: restored,
      relevantMemories: const [],
      projectInstructions: 'Focus on calculus.',
    );
    expect(prompt, contains('Style (Study Tutor)'));
    expect(prompt, contains('Ask one check-in question at the end.'));
    expect(prompt, contains('Focus on calculus.'));
  });
}
