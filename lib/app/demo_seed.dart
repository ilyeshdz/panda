import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../core/events/generation_event.dart';
import '../core/inference/auto_router.dart';
import '../core/inference/inference_engine.dart';
import '../core/memory/memory_item.dart';
import '../core/memory/memory_providers.dart';
import '../core/memory/memory_repository.dart';
import '../core/models/model_catalog.dart';
import '../core/models/model_manager.dart';
import '../core/models/ai_model.dart';
import '../core/tools/tool_models.dart';
import '../features/conversations/conversation_models.dart';
import '../features/conversations/conversation_providers.dart';
import '../features/conversations/conversation_repository.dart';
import '../features/models/model_providers.dart';
import '../features/projects/project_models.dart';
import '../features/projects/project_providers.dart';
import '../features/projects/project_repository.dart';
import '../features/settings/settings_model.dart';
import '../features/settings/settings_providers.dart';
import 'package:dio/dio.dart';

/// Optional web-only demo scenario name (`home`, `chat`, `project`, `settings`)
/// read from `?demo=<name>` to capture crisp studio screenshots of real panda UI.
String? activeDemoScenario() {
  if (!kIsWeb) return null;
  final raw = Uri.base.queryParameters['demo']?.trim().toLowerCase();
  if (raw == null || raw.isEmpty) return null;
  return raw;
}

class _DemoModelStorage implements ModelStorage {
  final Set<String> _ids = {
    ModelCatalog.qwen3_4b.id,
    ModelCatalog.qwen3_8b.id,
    ModelCatalog.whisperBase.id,
  };

  @override
  Future<bool> isInstalled(AiModel model) async => _ids.contains(model.id);

  @override
  Future<String?> modelPath(AiModel model) async =>
      _ids.contains(model.id) ? '/demo/${model.fileName}' : null;

  @override
  Future<Set<String>> installedModelIds() async => Set.of(_ids);

  @override
  Future<void> downloadModel(
    AiModel model, {
    DownloadProgressCallback? onProgress,
    CancelToken? cancelToken,
  }) async {}

  @override
  Future<void> deleteModel(AiModel model) async {}

  @override
  Future<int> totalStorageUsedBytes() async => 7800000000;
}

class _DemoSettingsNotifier extends SettingsNotifier {
  _DemoSettingsNotifier(this._initial);
  final AppSettings _initial;

  @override
  AppSettings build() => _initial;
}

class _DemoMemoryRepo implements MemoryRepository {
  final Map<String, List<MemoryItem>> _stores = {
    '__global__': [
      MemoryItem(
        id: 'm1',
        content: 'Prefers concise explanations with LaTeX equations when solving math.',
        category: 'preference',
        createdAt: DateTime(2026, 12, 28),
        updatedAt: DateTime(2026, 12, 28),
      ),
    ],
  };

  @override
  Future<List<MemoryItem>> loadAll({String? projectId}) async =>
      List.of(_stores[projectId ?? '__global__'] ?? const []);

  @override
  Future<void> saveAll(List<MemoryItem> items, {String? projectId}) async {
    _stores[projectId ?? '__global__'] = List.of(items);
  }

  @override
  Future<void> deleteProjectStore(String projectId) async {
    _stores.remove(projectId);
  }

  @override
  Future<String> exportJson(List<MemoryItem> items) async => '[]';
}

class _DemoProjectsNotifier extends ProjectListNotifier {
  _DemoProjectsNotifier(this._seed);
  final List<Project> _seed;

  @override
  List<Project> build() => _seed;
}

class _DemoConversationsNotifier extends ConversationListNotifier {
  _DemoConversationsNotifier(this._seed);
  final List<Conversation> _seed;

  @override
  List<Conversation> build() => _seed;
}

class _DemoActiveConvNotifier extends ActiveConversationIdNotifier {
  _DemoActiveConvNotifier(this._id);
  final String? _id;

  @override
  String? build() => _id;
}

class _DemoActiveProjectNotifier extends ActiveProjectIdNotifier {
  _DemoActiveProjectNotifier(this._id);
  final String? _id;

  @override
  String? build() => _id;
}

/// Builds Riverpod overrides for a given `?demo=` scenario.
List<dynamic> buildDemoOverrides(String scenario) {
  final now = DateTime.now();
  final projectOutspawn = Project(
    id: 'proj-outspawn',
    name: 'Outspawn',
    customInstructions:
        'Keep technical architecture notes crisp, cite verified web sources, and never mix project memory with personal chats.',
    isolatedMemory: true,
    authorizedFolderPaths: const ['/Users/ilyes/Developer/outspawn'],
    attachedFilePaths: const ['/Users/ilyes/Developer/outspawn/architecture.md'],
    createdAt: now.subtract(const Duration(days: 3)),
    updatedAt: now.subtract(const Duration(hours: 2)),
  );
  final projectResearch = Project(
    id: 'proj-research',
    name: 'Quantum notes',
    customInstructions: 'Always show step-by-step LaTeX derivations.',
    isolatedMemory: true,
    authorizedFolderPaths: const ['/Users/ilyes/Documents/physics'],
    createdAt: now.subtract(const Duration(days: 7)),
    updatedAt: now.subtract(const Duration(days: 1)),
  );

  final mathChat = Conversation(
    id: 'conv-hero',
    title: 'Solve 20x + 2 = 22 & verify',
    projectId: 'proj-outspawn',
    createdAt: now.subtract(const Duration(minutes: 12)),
    updatedAt: now.subtract(const Duration(minutes: 2)),
    messages: [
      ChatMessage(
        id: 'u1',
        role: ChatRole.user,
        content: 'Solve 20x + 2 = 22 step by step and verify with Python.',
        createdAt: now.subtract(const Duration(minutes: 12)),
      ),
      ChatMessage(
        id: 'a1',
        role: ChatRole.assistant,
        modelDisplayName: 'Qwen3 8B',
        autoRouteTier: AutoRouteTier.capable,
        reasoningDurationMs: 1420,
        reasoningText:
            'Linear equation in x. Subtract 2 from both sides, divide by 20, then confirm numerically in the isolated Python sandbox.',
        toolRecords: const [
          ToolExecutionRecord(
            callId: 't1',
            toolId: 'code_execution',
            toolName: 'Code execution',
            summary: 'Ran Python in sandbox',
            language: 'python',
            code: 'x = (22 - 2) / 20\nassert 20 * x + 2 == 22\nprint(f"x = {x}")',
            output: 'x = 1.0',
            succeeded: true,
            status: ToolExecutionStatus.succeeded,
            durationMs: 182,
          ),
        ],
        content: r'''The solution to $20x + 2 = 22$ is **$x = 1$**.

### Step-by-step solution

1. Subtract 2 from both sides:
   $$
   20x = 22 - 2 \implies 20x = 20
   $$
2. Divide both sides by 20:
   $$
   x = \frac{20}{20} \implies x = 1
   $$

Confirmed in the local Python sandbox: `20 * 1 + 2 == 22`.''',
        createdAt: now.subtract(const Duration(minutes: 11)),
      ),
      ChatMessage(
        id: 'u2',
        role: ChatRole.user,
        content: 'Who created Geist font?',
        createdAt: now.subtract(const Duration(minutes: 4)),
      ),
      ChatMessage(
        id: 'a2',
        role: ChatRole.assistant,
        modelDisplayName: 'Qwen3 4B',
        autoRouteTier: AutoRouteTier.fast,
        sources: const [
          WebSource(
            title: 'Geist Font — Vercel',
            snippet: 'Geist is an open-source typeface family designed for developers and designers.',
            url: 'https://vercel.com/font',
          ),
          WebSource(
            title: 'Geist — Google Fonts',
            snippet: 'Geist Sans and Geist Mono on Google Fonts.',
            url: 'https://fonts.google.com/specimen/Geist',
          ),
        ],
        toolRecords: const [
          ToolExecutionRecord(
            callId: 't2',
            toolId: 'web_search',
            toolName: 'Web search',
            query: 'Who created Geist font',
            summary: 'Found 2 web results',
            output: 'Vercel designed Geist with Basement Studio.',
            succeeded: true,
            status: ToolExecutionStatus.succeeded,
            durationMs: 640,
            sources: [
              WebSource(
                title: 'Geist Font — Vercel',
                snippet: 'Open-source typeface family for developers.',
                url: 'https://vercel.com/font',
              ),
              WebSource(
                title: 'Geist — Google Fonts',
                snippet: 'Geist Sans and Geist Mono.',
                url: 'https://fonts.google.com/specimen/Geist',
              ),
            ],
          ),
        ],
        content:
            'The **Geist** typeface family (including **Geist Mono**) was created by **Vercel** in collaboration with **Basement Studio** and released as open source for developers and designers.',
        createdAt: now.subtract(const Duration(minutes: 3)),
      ),
    ],
  );

  final otherChat1 = Conversation(
    id: 'conv-arch',
    title: 'Local file index benchmarks',
    projectId: 'proj-outspawn',
    createdAt: now.subtract(const Duration(hours: 5)),
    updatedAt: now.subtract(const Duration(hours: 3)),
    messages: [
      ChatMessage(
        id: 'c1',
        role: ChatRole.user,
        content: 'Summarize folder indexing overhead on macOS.',
        createdAt: now.subtract(const Duration(hours: 5)),
      ),
    ],
  );
  final otherChat2 = Conversation(
    id: 'conv-notes',
    title: 'Summarize Q4 research paper',
    createdAt: now.subtract(const Duration(days: 1)),
    updatedAt: now.subtract(const Duration(days: 1)),
    messages: [
      ChatMessage(
        id: 'c2',
        role: ChatRole.user,
        content: 'Give me the key takeaways.',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ],
  );
  final otherChat3 = Conversation(
    id: 'conv-french',
    title: 'Draft release announcement',
    createdAt: now.subtract(const Duration(days: 2)),
    updatedAt: now.subtract(const Duration(days: 2)),
    messages: [
      ChatMessage(
        id: 'c3',
        role: ChatRole.user,
        content: 'Write a concise changelog note.',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ],
  );

  final settings = AppSettings(
    themeMode: ThemeMode.dark,
    reducedMotion: true,
    defaultProjectId: scenario == 'project' ? 'proj-outspawn' : null,
  );

  final activeConvId = scenario == 'chat' || scenario == 'settings'
      ? 'conv-hero'
      : null;
  final activeProjId =
      scenario == 'project' || scenario == 'chat' ? 'proj-outspawn' : null;

  return [
    modelStorageProvider.overrideWithValue(_DemoModelStorage()),
    conversationRepositoryProvider.overrideWithValue(
      InMemoryConversationRepository(),
    ),
    projectRepositoryProvider.overrideWithValue(InMemoryProjectRepository()),
    memoryRepositoryProvider.overrideWithValue(_DemoMemoryRepo()),
    settingsProvider.overrideWith(() => _DemoSettingsNotifier(settings)),
    projectListProvider.overrideWith(
      () => _DemoProjectsNotifier([projectOutspawn, projectResearch]),
    ),
    conversationListProvider.overrideWith(
      () => _DemoConversationsNotifier([
        mathChat,
        otherChat1,
        otherChat2,
        otherChat3,
      ]),
    ),
    activeConversationIdProvider.overrideWith(
      () => _DemoActiveConvNotifier(activeConvId),
    ),
    activeProjectIdProvider.overrideWith(
      () => _DemoActiveProjectNotifier(activeProjId),
    ),
  ];
}
