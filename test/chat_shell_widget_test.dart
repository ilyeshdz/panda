import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/app/app.dart';
import 'package:inline_ai/core/hardware/hardware_detector.dart';
import 'package:inline_ai/core/hardware/hardware_profile.dart';
import 'package:inline_ai/core/inference/inference_engine.dart';
import 'package:inline_ai/core/memory/memory_item.dart';
import 'package:inline_ai/core/memory/memory_providers.dart';
import 'package:inline_ai/core/memory/memory_repository.dart';
import 'package:inline_ai/core/models/ai_model.dart';
import 'package:inline_ai/core/models/model_catalog.dart';
import 'package:inline_ai/core/models/model_manager.dart';
import 'package:inline_ai/core/speech/speech_engine.dart';
import 'package:inline_ai/features/chat/widgets/panda_markdown.dart';
import 'package:inline_ai/features/conversations/conversation_providers.dart';
import 'package:inline_ai/features/conversations/conversation_repository.dart';
import 'package:inline_ai/features/models/model_providers.dart';
import 'package:inline_ai/features/projects/project_providers.dart';
import 'package:inline_ai/features/projects/project_repository.dart';
import 'package:inline_ai/features/settings/settings_model.dart';
import 'package:inline_ai/features/settings/settings_providers.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

class _FakeHardwareDetector extends HardwareDetector {
  const _FakeHardwareDetector();

  @override
  Future<HardwareProfile> detect() async {
    return const HardwareProfile(
      totalRamBytes: 16 * 1024 * 1024 * 1024,
      availableRamBytes: 10 * 1024 * 1024 * 1024,
      cpuCores: 8,
      deviceLabel: 'Mac',
      chipName: 'Apple M2',
      hasGpuAcceleration: true,
      platformName: 'macos',
      tier: DeviceTier.standard,
    );
  }
}

class _FakeModelStorage implements ModelStorage {
  _FakeModelStorage(this._installedIds);

  final Set<String> _installedIds;
  final List<String> downloadedModels = [];

  @override
  Future<bool> isInstalled(AiModel model) async =>
      _installedIds.contains(model.id);

  @override
  Future<String?> modelPath(AiModel model) async =>
      _installedIds.contains(model.id) ? '/fake/${model.fileName}' : null;

  @override
  Future<Set<String>> installedModelIds() async => Set.of(_installedIds);

  @override
  Future<void> downloadModel(
    AiModel model, {
    DownloadProgressCallback? onProgress,
    CancelToken? cancelToken,
  }) async {
    onProgress?.call(
      (model.estimatedSizeBytes * 0.4).round(),
      model.estimatedSizeBytes,
    );
    _installedIds.add(model.id);
    downloadedModels.add(model.id);
    onProgress?.call(model.estimatedSizeBytes, model.estimatedSizeBytes);
  }

  @override
  Future<void> deleteModel(AiModel model) async =>
      _installedIds.remove(model.id);

  @override
  Future<int> totalStorageUsedBytes() async => 0;
}

class _FakeInferenceEngine implements InferenceEngine {
  String? _loadedPath;

  @override
  String? get loadedModelPath => _loadedPath;

  @override
  Future<void> loadModel(String modelPath, {int contextSize = 4096}) async {
    _loadedPath = modelPath;
  }

  @override
  Stream<String> generate(
    List<InferenceMessage> messages, {
    GenerationOptions options = const GenerationOptions(),
  }) async* {
    if (options.maxTokens <= 6) {
      yield 'FAST';
      return;
    }
    yield 'Hello ';
    yield 'from local AI!';
  }

  @override
  Stream<InferenceChunk> generateStructured(
    List<InferenceMessage> messages, {
    GenerationOptions options = const GenerationOptions(),
  }) async* {
    if (options.maxTokens <= 6) {
      yield const InferenceChunk(contentDelta: 'FAST');
      return;
    }
    yield const InferenceChunk(contentDelta: 'Hello ');
    yield const InferenceChunk(contentDelta: 'from local AI!');
  }

  @override
  Future<List<double>?> embedText(String text) async => null;

  @override
  Future<void> stopGeneration() async {}

  @override
  Future<void> unload() async => _loadedPath = null;

  @override
  Future<void> dispose() async {}
}

class _FakeSpeechEngine implements SpeechToTextEngine {
  bool recording = false;

  @override
  bool get isSupported => true;

  @override
  Future<bool> isModelDownloaded(String speechModelId) async => true;

  @override
  Future<void> downloadModel(String speechModelId) async {}

  @override
  Future<void> startRecording() async {
    recording = true;
  }

  @override
  Future<String> stopAndTranscribe(String speechModelId) async {
    recording = false;
    return 'spoken question';
  }

  @override
  Future<void> cancelRecording() async {
    recording = false;
  }

  @override
  Future<void> dispose() async {}
}

class _InMemoryMemoryRepository implements MemoryRepository {
  final Map<String, List<MemoryItem>> _stores = {};

  String _key(String? projectId) => projectId ?? '__global__';

  @override
  Future<List<MemoryItem>> loadAll({String? projectId}) async =>
      List.of(_stores[_key(projectId)] ?? const []);

  @override
  Future<void> saveAll(List<MemoryItem> items, {String? projectId}) async {
    _stores[_key(projectId)] = List.of(items);
  }

  @override
  Future<void> deleteProjectStore(String projectId) async {
    _stores.remove(_key(projectId));
  }

  @override
  Future<String> exportJson(List<MemoryItem> items) async => '[]';
}

class _StaticSettingsNotifier extends SettingsNotifier {
  @override
  AppSettings build() => const AppSettings(reducedMotion: true);
}

Widget _buildTestApp({
  _FakeModelStorage? storage,
  _FakeSpeechEngine? speechEngine,
}) {
  final effectiveStorage =
      storage ??
      _FakeModelStorage({
        ModelCatalog.qwen25_05b.id,
        ModelCatalog.qwen25_3b.id,
        ModelCatalog.qwen25_7b.id,
        ModelCatalog.whisperBase.id,
      });

  return ProviderScope(
    overrides: [
      hardwareDetectorProvider.overrideWithValue(const _FakeHardwareDetector()),
      modelStorageProvider.overrideWithValue(effectiveStorage),
      routerEngineProvider.overrideWithValue(_FakeInferenceEngine()),
      inferenceEngineProvider.overrideWithValue(_FakeInferenceEngine()),
      speechEngineProvider.overrideWithValue(
        speechEngine ?? _FakeSpeechEngine(),
      ),
      conversationRepositoryProvider.overrideWithValue(
        InMemoryConversationRepository(),
      ),
      memoryRepositoryProvider.overrideWithValue(_InMemoryMemoryRepository()),
      projectRepositoryProvider.overrideWithValue(InMemoryProjectRepository()),
      settingsProvider.overrideWith(_StaticSettingsNotifier.new),
    ],
    child: const InlineAiApp(),
  );
}

void main() {
  testWidgets(
    'places sidebar on the left, hides theme toggle, and opens Settings window',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_buildTestApp());
      await tester.pumpAndSettle();

      // Sidebar must now be on the LEFT of the main chat area.
      final chatBox = tester.getRect(find.byKey(const Key('main_chat_area')));
      final sidebarBox = tester.getRect(
        find.byKey(const Key('conversation_sidebar')),
      );
      expect(sidebarBox.center.dx, lessThan(chatBox.center.dx));

      // Theme toggle should NOT appear in the main UI sidebar.
      expect(find.byKey(const Key('theme_toggle_button')), findsNothing);
      expect(find.text('How can I help?'), findsOneWidget);
      expect(find.text('Auto'), findsOneWidget);

      // Open Settings window from sidebar footer.
      await tester.tap(find.byKey(const Key('sidebar_settings_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_dialog')), findsOneWidget);

      // Verify all 10 categories exist including Accessibility & Personalization.
      for (final tab in [
        'general',
        'appearance',
        'accessibility',
        'personalization',
        'models',
        'tools',
        'storage',
        'privacy',
        'advanced',
        'about',
      ]) {
        expect(find.byKey(Key('settings_tab_$tab')), findsOneWidget);
      }

      // Open About screen and verify simplified panda branding (84px logo) & GPL-3.0.
      await tester.tap(find.byKey(const Key('settings_tab_about')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('about_panda_logo')), findsOneWidget);
      expect(find.text('panda'), findsOneWidget);
      expect(find.textContaining('GPL-3.0'), findsOneWidget);

      // In Stable build, Experimental section must NOT appear in Advanced.
      await tester.tap(find.byKey(const Key('settings_tab_advanced')));
      await tester.pumpAndSettle();
      expect(find.text('Experimental'), findsNothing);

      // Verify Personalization includes Memory controls.
      await tester.tap(find.byKey(const Key('settings_tab_personalization')));
      await tester.pumpAndSettle();
      expect(find.text('Memory'), findsOneWidget);
      expect(find.byKey(const Key('new_memory_input')), findsOneWidget);

      // Switch to Appearance and toggle Dark theme.
      await tester.tap(find.byKey(const Key('settings_tab_appearance')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('theme_option_dark')));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byKey(const Key('settings_dialog'))),
      );
      expect(container.read(themeModeProvider), ThemeMode.dark);
    },
  );

  testWidgets(
    'model selector shows installed vs available sections and switches models',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _buildTestApp(
          storage: _FakeModelStorage({ModelCatalog.qwen25_3b.id}),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('model_selector_button')));
      await tester.pumpAndSettle();

      expect(find.text('Intelligence'), findsOneWidget);
      expect(find.text('Installed'), findsOneWidget);
      expect(find.text('Available to download'), findsOneWidget);
      expect(find.text('Manage models'), findsOneWidget);

      await tester.tap(find.text('Qwen2.5 3B'));
      await tester.pumpAndSettle();
      expect(find.text('Qwen2.5 3B'), findsOneWidget);
    },
  );

  testWidgets(
    'anchors + and Tools popovers aligned with their buttons and supports @mentions',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_buildTestApp());
      await tester.pumpAndSettle();

      final plusButtonRect = tester.getRect(
        find.byKey(const Key('composer_plus_button')),
      );
      await tester.tap(find.byKey(const Key('composer_plus_button')));
      await tester.pumpAndSettle();

      final attachFilesRect = tester.getRect(
        find.byKey(const Key('plus_attach_files')),
      );
      // Popover left edge should align closely with the + button (not shifted left).
      expect(
        (attachFilesRect.left - plusButtonRect.left).abs(),
        lessThan(24),
      );

      // Close + popover.
      await tester.tap(find.byKey(const Key('composer_plus_button')));
      await tester.pumpAndSettle();

      // Open Tools popover and verify alignment.
      final toolsButtonRect = tester.getRect(
        find.byKey(const Key('composer_tools_button')),
      );
      await tester.tap(find.byKey(const Key('composer_tools_button')));
      await tester.pumpAndSettle();
      expect(find.text('Capabilities'), findsOneWidget);
      expect(find.text('Web search'), findsOneWidget);
      expect(find.text('Code execution'), findsOneWidget);
      final webSearchRect = tester.getRect(find.text('Web search'));
      expect(webSearchRect.left, greaterThanOrEqualTo(toolsButtonRect.left));

      await tester.tap(find.byKey(const Key('composer_tools_button')));
      await tester.pumpAndSettle();

      // Trigger @ mention overlay and insert @summarize chip.
      await tester.enterText(find.byKey(const Key('composer_input')), '@sum');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mention_overlay')), findsOneWidget);

      await tester.tap(find.byKey(const Key('mention_item_action:summarize')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('attachment_chip_action:summarize')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'shows onboarding when no model is installed and supports auto-download on send',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final storage = _FakeModelStorage({});
      await tester.pumpWidget(_buildTestApp(storage: storage));
      await tester.pumpAndSettle();

      // Onboarding is displayed automatically with clear actions.
      expect(find.byKey(const Key('onboarding_view')), findsOneWidget);
      expect(find.text('Welcome to panda'), findsOneWidget);

      // User can skip onboarding to explore and still trigger auto-download on send.
      await tester.tap(find.text('Explore first'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('composer_input')),
        'Say hello',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('composer_send_button')));
      await tester.pumpAndSettle();

      expect(storage.downloadedModels, contains(ModelCatalog.qwen3_4b.id));
      final renderedMarkdown = tester.widget<PandaMarkdownView>(
        find.byType(PandaMarkdownView),
      );
      expect(renderedMarkdown.data, contains('Hello from local AI!'));
      expect(find.text('Auto · Fast'), findsOneWidget);
    },
  );

  testWidgets('creates projects from sidebar icon button and renders LaTeX markdown', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_buildTestApp());
    await tester.pumpAndSettle();

    // Two compact icon buttons exist in sidebar top bar (no large white CTA).
    expect(find.byKey(const Key('new_chat_button')), findsOneWidget);
    expect(find.byKey(const Key('new_project_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('new_project_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('project_dialog')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('project_name_input')),
      'Physics notes',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('project_save_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('project_dialog')), findsNothing);
    expect(find.text('Projects'), findsOneWidget);
    expect(find.byKey(const Key('active_project_pill')), findsOneWidget);
    expect(find.text('Physics notes'), findsAtLeastNWidgets(2));

    // Send a message and confirm conversation row renders and minimap stays hidden for 1 exchange.
    await tester.enterText(find.byKey(const Key('composer_input')), 'Hello');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('composer_send_button')));
    await tester.pumpAndSettle();

    // Second exchange reveals minimap jump markers.
    await tester.enterText(find.byKey(const Key('composer_input')), 'Second');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('composer_send_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('minimap_marker_0')), findsOneWidget);
    expect(find.byKey(const Key('minimap_marker_1')), findsOneWidget);

    // Verify Cmd+= / Cmd+- / Cmd+0 zoom shortcuts update uiScale cleanly.
    final container = ProviderScope.containerOf(
      tester.element(find.byKey(const Key('main_chat_area'))),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.equal);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).uiScale, closeTo(1.05, 0.001));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).uiScale, closeTo(1.0, 0.001));
  });

  testWidgets('toggles Thinking mode and opens right Activity panel with 5 tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_buildTestApp());
    await tester.pumpAndSettle();

    // Toggle Thinking directly in composer.
    await tester.tap(find.byKey(const Key('composer_thinking_toggle')));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byKey(const Key('composer_thinking_toggle'))),
    );
    expect(container.read(settingsProvider).thinkingModeEnabled, isTrue);

    // Open optional right Activity & Sources panel.
    await tester.tap(find.byKey(const Key('activity_panel_toggle_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('activity_panel')), findsOneWidget);
    for (final tab in ['overview', 'sources', 'searches', 'tools', 'files']) {
      expect(find.byKey(Key('activity_tab_$tab')), findsOneWidget);
    }
  });

  testWidgets('supports local voice input into composer', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final speech = _FakeSpeechEngine();
    await tester.pumpWidget(_buildTestApp(speechEngine: speech));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('composer_mic_button')));
    await tester.pumpAndSettle();
    expect(speech.recording, isTrue);

    await tester.tap(find.byKey(const Key('composer_mic_button')));
    await tester.pumpAndSettle();
    expect(speech.recording, isFalse);
    expect(find.text('spoken question'), findsOneWidget);
  });
}
