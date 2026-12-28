import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/context/attachment.dart';
import '../../core/context/context_reader.dart';
import '../../core/events/generation_event.dart';
import '../../core/inference/auto_router.dart';
import '../../core/inference/inference_engine.dart';
import '../../core/inference/llamadart_engine.dart';
import '../../core/inference/stream_smoother.dart';
import '../../core/memory/memory_item.dart';
import '../../core/memory/memory_providers.dart';
import '../../core/memory/memory_retriever.dart';
import '../../core/models/ai_model.dart';
import '../../core/models/model_catalog.dart';
import '../../core/speech/speech_engine.dart';
import '../../core/speech/whisper_speech_engine.dart';
import '../../core/tools/builtin/memory_tools.dart';
import '../../core/tools/tool_models.dart';
import '../../core/tools/tool_orchestrator.dart';
import '../../core/tools/tool_registry.dart';
import '../models/model_providers.dart';
import '../projects/project_models.dart';
import '../projects/project_providers.dart';
import '../settings/settings_model.dart';
import '../settings/settings_providers.dart';
import 'conversation_models.dart';
import 'conversation_repository.dart';

const _uuid = Uuid();

final conversationRepositoryProvider = Provider<ConversationRepository>(
  (ref) => createConversationRepository(),
);

final contextReaderProvider = Provider<ContextReader>(
  (ref) => const ContextReader(),
);

/// Primary engine reserved for the main chat model so Auto routing never
/// forces unnecessary reloads of the active chat weights.
final inferenceEngineProvider = Provider<InferenceEngine>((ref) {
  final engine = LlamadartEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

/// Dedicated lightweight engine used exclusively by [AutoModelRouter].
final routerEngineProvider = Provider<InferenceEngine>((ref) {
  final engine = LlamadartEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

final toolOrchestratorProvider = Provider<ToolOrchestrator>((ref) {
  final memoryNotifier = ref.read(memoryProvider.notifier);
  return ToolOrchestrator(
    contextReader: ref.watch(contextReaderProvider),
    memorySearchTool: MemorySearchTool((query) => memoryNotifier.search(query)),
    memoryCreateTool: MemoryCreateTool(
      (content, category) => memoryNotifier.add(
        content: content,
        category: category,
        source: 'assistant',
      ),
    ),
    memoryUpdateTool: MemoryUpdateTool(
      (id, content, category) => memoryNotifier.update(
        id: id,
        content: content,
        category: category,
      ),
    ),
    memoryDeleteTool: MemoryDeleteTool((id) => memoryNotifier.delete(id)),
  );
});

final speechEngineProvider = Provider<SpeechToTextEngine>((ref) {
  final engine = createSpeechToTextEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

class ConversationListNotifier extends Notifier<List<Conversation>> {
  bool _loaded = false;
  bool _mutated = false;

  @override
  List<Conversation> build() {
    Future.microtask(load);
    return const [];
  }

  Future<void> load() async {
    if (_loaded) return;
    final repo = ref.read(conversationRepositoryProvider);
    final loaded = await repo.loadAll();
    _loaded = true;
    if (!_mutated) {
      state = loaded;
    }
  }

  Future<void> upsert(Conversation conversation) async {
    _mutated = true;
    final repo = ref.read(conversationRepositoryProvider);
    final next = [
      conversation,
      ...state.where((c) => c.id != conversation.id),
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    state = next;
    await repo.save(conversation);
  }

  Future<void> delete(String conversationId) async {
    _mutated = true;
    final repo = ref.read(conversationRepositoryProvider);
    state = state.where((c) => c.id != conversationId).toList();
    if (ref.read(activeConversationIdProvider) == conversationId) {
      ref.read(activeConversationIdProvider.notifier).select(null);
    }
    await repo.delete(conversationId);
  }

  Future<void> rename(String conversationId, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    final target = state.where((c) => c.id == conversationId).firstOrNull;
    if (target == null) return;
    await upsert(target.copyWith(title: trimmed, updatedAt: DateTime.now()));
  }

  Future<void> moveToProject(String conversationId, String? projectId) async {
    final target = state.where((c) => c.id == conversationId).firstOrNull;
    if (target == null) return;
    await upsert(
      projectId == null
          ? target.copyWith(clearProjectId: true, updatedAt: DateTime.now())
          : target.copyWith(projectId: projectId, updatedAt: DateTime.now()),
    );
  }

  Future<void> toggleArchive(String conversationId) async {
    final target = state.where((c) => c.id == conversationId).firstOrNull;
    if (target == null) return;
    await upsert(
      target.copyWith(archived: !target.archived, updatedAt: DateTime.now()),
    );
  }

  Future<void> clearAll() async {
    _mutated = true;
    final repo = ref.read(conversationRepositoryProvider);
    final existingIds = state.map((c) => c.id).toList();
    state = const [];
    ref.read(activeConversationIdProvider.notifier).select(null);
    for (final id in existingIds) {
      await repo.delete(id);
    }
  }
}

final conversationListProvider =
    NotifierProvider<ConversationListNotifier, List<Conversation>>(
      ConversationListNotifier.new,
    );

class ActiveConversationIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? id) => state = id;
}

final activeConversationIdProvider =
    NotifierProvider<ActiveConversationIdNotifier, String?>(
      ActiveConversationIdNotifier.new,
    );

final activeConversationProvider = Provider<Conversation?>((ref) {
  final id = ref.watch(activeConversationIdProvider);
  if (id == null) return null;
  final list = ref.watch(conversationListProvider);
  for (final conv in list) {
    if (conv.id == id) return conv;
  }
  return null;
});

class ChatRunState {
  const ChatRunState({
    this.isGenerating = false,
    this.phase = ChatActivityPhase.idle,
    this.phaseDetail,
    this.inlineDownload,
    this.pendingApproval,
    this.liveReasoning = '',
    this.isReasoningActive = false,
    this.reasoningStartedAt,
    this.liveEvents = const [],
    this.liveToolRecords = const [],
    this.error,
  });

  final bool isGenerating;
  final ChatActivityPhase phase;
  final String? phaseDetail;
  final ModelDownloadProgress? inlineDownload;
  final PendingToolApproval? pendingApproval;
  final String liveReasoning;
  final bool isReasoningActive;
  final DateTime? reasoningStartedAt;
  final List<GenerationEvent> liveEvents;
  final List<ToolExecutionRecord> liveToolRecords;
  final String? error;

  String? get statusLabel =>
      phase == ChatActivityPhase.idle ? null : phase.label;
}

class ChatController extends Notifier<ChatRunState> {
  bool _stopRequested = false;

  @override
  ChatRunState build() => const ChatRunState();

  void startNewChat({String? projectId}) {
    if (projectId != null) {
      ref.read(activeProjectIdProvider.notifier).select(projectId);
    }
    ref.read(activeConversationIdProvider.notifier).select(null);
    state = const ChatRunState();
  }

  void resolvePendingApproval(bool approved) {
    final pending = state.pendingApproval;
    if (pending == null) return;
    pending.resolve(approved);
    state = ChatRunState(
      isGenerating: state.isGenerating,
      phase: ChatActivityPhase.thinking,
      liveReasoning: state.liveReasoning,
      liveEvents: state.liveEvents,
      liveToolRecords: state.liveToolRecords,
    );
  }

  Future<void> stopGeneration() async {
    _stopRequested = true;
    state.pendingApproval?.resolve(false);
    await ref.read(inferenceEngineProvider).stopGeneration();
    state = const ChatRunState();
  }

  List<ToolExecutionRecord> _mergeLiveToolRecord(
    List<ToolExecutionRecord> current,
    ToolExecutionRecord updated,
  ) {
    final key = updated.callId;
    if (key == null) return [...current, updated];
    final idx = current.indexWhere((r) => r.callId == key);
    if (idx == -1) return [...current, updated];
    final copy = List<ToolExecutionRecord>.from(current);
    copy[idx] = updated;
    return copy;
  }

  Future<void> sendMessage({
    required String text,
    List<ChatAttachment> attachments = const [],
  }) async {
    final trimmed = text.trim();
    if ((trimmed.isEmpty && attachments.isEmpty) || state.isGenerating) return;

    _stopRequested = false;
    final now = DateTime.now();
    final existing = ref.read(activeConversationProvider);
    final activeProject = _resolveProjectFor(existing);
    final conversationId = existing?.id ?? _uuid.v4();
    final promptText = trimmed.isEmpty
        ? attachments.map((a) => a.label).join(' ')
        : trimmed;

    final userMessage = ChatMessage(
      id: _uuid.v4(),
      role: ChatRole.user,
      content: promptText,
      createdAt: now,
      attachments: attachments,
    );

    final assistantId = _uuid.v4();
    final placeholderAssistant = ChatMessage(
      id: assistantId,
      role: ChatRole.assistant,
      content: '',
      createdAt: now,
    );

    var conversation = (existing ??
            Conversation(
              id: conversationId,
              title: Conversation.titleFromPrompt(promptText),
              createdAt: now,
              updatedAt: now,
              projectId: activeProject?.id,
            ))
        .copyWith(
          updatedAt: now,
          messages: [
            ...?existing?.messages,
            userMessage,
            placeholderAssistant,
          ],
        );

    ref.read(activeConversationIdProvider.notifier).select(conversationId);
    await ref.read(conversationListProvider.notifier).upsert(conversation);

    final initialDownloads = ref.read(modelDownloadsProvider);
    final willNeedDownload = !initialDownloads.hasAnyChatModel;
    state = ChatRunState(
      isGenerating: true,
      phase: willNeedDownload
          ? ChatActivityPhase.downloadingModel
          : ChatActivityPhase.thinking,
    );

    final recordedEvents = <GenerationEvent>[];
    var liveRecords = <ToolExecutionRecord>[];

    try {
      final settings = ref.read(settingsProvider);
      var downloads = ref.read(modelDownloadsProvider);
      final hardwareProfile = await ref.read(hardwareProfileProvider.future);
      final recommendation =
          ref.read(modelRecommendationProvider) ??
          ModelCatalog.recommendFor(hardwareProfile);
      final selection = ref.read(modelSelectionProvider);
      final storage = ref.read(modelStorageProvider);
      final engine = ref.read(inferenceEngineProvider);
      final routerEngine = ref.read(routerEngineProvider);

      // 1. Resolve model (preferring reasoning model when Thinking mode is on).
      AiModel selectedModel;
      AutoRouteTier? autoRouteTier;

      if (selection is ManualModelSelection) {
        final manual = ModelCatalog.findById(selection.modelId);
        if (manual == null) {
          throw StateError('The selected model could not be found.');
        }
        if (!downloads.isInstalled(manual.id)) {
          if (!settings.autoDownloadModels) {
            throw StateError(
              '${manual.displayName} is not downloaded yet. Open Settings → Models to install it.',
            );
          }
          await _downloadInline(manual);
          downloads = ref.read(modelDownloadsProvider);
        }
        selectedModel = manual;
      } else {
        if (!downloads.hasAnyChatModel) {
          if (!settings.autoDownloadModels) {
            throw StateError(
              'No local assistant is installed yet. Open Settings → Models to download one.',
            );
          }
          final target = settings.thinkingModeEnabled
              ? recommendation.capableModel
              : recommendation.fastModel;
          await _downloadInline(target);
          downloads = ref.read(modelDownloadsProvider);
        }

        final router = AutoModelRouter(
          routerEngine: routerEngine,
          resolveModelPath: storage.modelPath,
        );
        final decision = await router.decide(
          prompt: promptText,
          attachments: attachments,
          recommendation: recommendation,
          installedModelIds: downloads.installedModelIds,
          preferReasoning: settings.thinkingModeEnabled,
        );
        selectedModel = decision.model;
        autoRouteTier = decision.tier;

        // Free router memory on devices with < 12 GB RAM.
        if (hardwareProfile.totalRamGb < 12 &&
            routerEngine.loadedModelPath != null) {
          await routerEngine.unload();
        }
      }

      if (_stopRequested) {
        state = const ChatRunState();
        return;
      }

      final modelPath = await storage.modelPath(selectedModel);
      if (modelPath == null) {
        throw StateError(
          'Could not locate ${selectedModel.displayName} on this device.',
        );
      }

      final canThink =
          settings.thinkingModeEnabled && selectedModel.supportsReasoning;

      conversation = _replaceMessage(
        conversation,
        assistantId,
        placeholderAssistant.copyWith(
          modelDisplayName: selectedModel.displayName,
          autoRouteTier: autoRouteTier,
        ),
      );
      await ref.read(conversationListProvider.notifier).upsert(conversation);

      // Build physically scoped memory orchestrator when the project uses isolated memory.
      final memoryScopeId =
          (activeProject != null && activeProject.isolatedMemory)
          ? activeProject.id
          : null;
      final authorizedFolders =
          activeProject?.authorizedFolderPaths ?? const <String>[];
      final memoryNotifier = ref.read(memoryProvider.notifier);
      var scopedMemories = settings.memoryEnabled
          ? await memoryNotifier.loadForScope(projectId: memoryScopeId)
          : const <MemoryItem>[];

      final orchestrator = ToolOrchestrator(
        contextReader: ref.read(contextReaderProvider),
        memorySearchTool: MemorySearchTool(
          (query) => MemoryRetriever.retrieveRelevant(
            query: query,
            memories: scopedMemories,
          ),
        ),
        memoryCreateTool: MemoryCreateTool((content, category) async {
          final created = await memoryNotifier.add(
            content: content,
            category: category,
            source: 'assistant',
            projectId: memoryScopeId,
          );
          scopedMemories = [created, ...scopedMemories];
          return created;
        }),
        memoryUpdateTool: MemoryUpdateTool((id, content, category) async {
          final updated = await memoryNotifier.update(
            id: id,
            content: content,
            category: category,
            projectId: memoryScopeId,
          );
          if (updated != null) {
            scopedMemories = [
              for (final m in scopedMemories)
                if (m.id == id) updated else m,
            ];
          }
          return updated;
        }),
        memoryDeleteTool: MemoryDeleteTool((id) async {
          await memoryNotifier.delete(id, projectId: memoryScopeId);
          scopedMemories = scopedMemories.where((m) => m.id != id).toList();
        }),
      );

      // Include project-attached files when preparing context (if any).
      final mergedAttachments = <ChatAttachment>[
        ...attachments,
        if (activeProject != null)
          for (final filePath in activeProject.attachedFilePaths)
            if (!attachments.any((a) => a.path == filePath))
              ChatAttachment(
                id: 'project_file:$filePath',
                type: AttachmentType.file,
                label: filePath.split('/').last,
                path: filePath,
              ),
      ];

      final reasoningBuf = StringBuffer();
      DateTime? reasoningStartedAt;

      void updateToolRecord(ToolExecutionRecord record) {
        if (_stopRequested) return;
        liveRecords = _mergeLiveToolRecord(liveRecords, record);
        state = ChatRunState(
          isGenerating: true,
          phase: record.status.isActive ? state.phase : state.phase,
          phaseDetail: record.status.isActive
              ? record.toolName
              : state.phaseDetail,
          liveReasoning: reasoningBuf.toString(),
          isReasoningActive: state.isReasoningActive,
          reasoningStartedAt: reasoningStartedAt,
          liveEvents: List.unmodifiable(recordedEvents),
          liveToolRecords: List.unmodifiable(liveRecords),
        );
      }

      // 2. Run proactive direct tool preparation (attachments, URLs, CSV/JSON, explicit math/code).
      final toolBundle = await orchestrator.prepareContext(
        prompt: promptText,
        attachments: mergedAttachments,
        settings: settings,
        authorizedFolders: authorizedFolders,
        onPhase: (phase, detail) {
          if (!_stopRequested) {
            state = ChatRunState(
              isGenerating: true,
              phase: phase,
              phaseDetail: detail,
              liveEvents: List.unmodifiable(recordedEvents),
              liveToolRecords: List.unmodifiable(liveRecords),
            );
          }
        },
        onApprovalRequired: (approval) {
          state = ChatRunState(
            isGenerating: true,
            phase: ChatActivityPhase.analyzingFiles,
            pendingApproval: approval,
            liveEvents: List.unmodifiable(recordedEvents),
            liveToolRecords: List.unmodifiable(liveRecords),
          );
          return approval.decision;
        },
        onEvent: (event) {
          recordedEvents.add(event);
        },
        onToolRecordUpdate: updateToolRecord,
      );

      if (_stopRequested) {
        state = const ChatRunState();
        return;
      }

      // 3. Load main chat model locally with llama.cpp optimizations.
      state = ChatRunState(
        isGenerating: true,
        phase: ChatActivityPhase.loadingModel,
        phaseDetail: selectedModel.displayName,
        liveEvents: List.unmodifiable(recordedEvents),
        liveToolRecords: List.unmodifiable(liveRecords),
      );
      final contextSize = settings.contextLengthOverride > 0
          ? settings.contextLengthOverride
          : selectedModel.contextLength;
      await engine.loadModel(modelPath, contextSize: contextSize);

      // 4. Contextual local memory retrieval (strictly scoped to global or isolated project).
      final queryEmbedding = settings.memoryEnabled
          ? await engine.embedText(promptText)
          : null;
      final relevantMemories = settings.memoryEnabled
          ? MemoryRetriever.retrieveRelevant(
              query: promptText,
              memories: scopedMemories,
              queryEmbedding: queryEmbedding,
              limit: 4,
            )
          : const <MemoryItem>[];

      final activeTools = selectedModel.supportsNativeTools
          ? ToolRegistry.activeToolSpecs(
              settings,
              hasAuthorizedFolders: authorizedFolders.isNotEmpty,
            )
          : const <ToolSpec>[];
      final systemPrompt = PersonalizationPromptBuilder.build(
        settings: settings,
        relevantMemories: relevantMemories,
        projectInstructions: activeProject?.customInstructions,
        projectStyleId: activeProject?.styleId,
        authorizedFolders: authorizedFolders,
        toolGuidance: ToolRegistry.buildToolGuidance(activeTools),
      );

      final historyMessages = conversation.messages
          .where((m) => m.id != assistantId && !m.isError)
          .toList();

      final inferenceMessages = <InferenceMessage>[
        InferenceMessage(role: ChatRole.system, content: systemPrompt),
        for (var i = 0; i < historyMessages.length; i++)
          InferenceMessage(
            role: historyMessages[i].role,
            content: i == historyMessages.length - 1
                ? toolBundle.enrichedPrompt
                : historyMessages[i].content,
          ),
      ];

      // 5. Multi-round structured tool loop with adaptive smooth streaming.
      final useSmoother = !settings.reducedMotion;
      StreamController<String>? deltaController;
      Completer<void>? smoothDone;
      StreamSubscription<String>? smoothSub;
      final smoothBuffer = StringBuffer();

      void emitTextSlice(String slice) {
        smoothBuffer.write(slice);
        conversation = _replaceMessage(
          conversation,
          assistantId,
          placeholderAssistant.copyWith(
            content: smoothBuffer.toString(),
            toolRecords: List.unmodifiable(liveRecords),
            reasoningText: state.liveReasoning.isNotEmpty
                ? state.liveReasoning
                : null,
            modelDisplayName: selectedModel.displayName,
            autoRouteTier: autoRouteTier,
          ),
        );
        unawaited(
          ref.read(conversationListProvider.notifier).upsert(conversation),
        );
      }

      if (useSmoother) {
        deltaController = StreamController<String>();
        smoothDone = Completer<void>();
        smoothSub = smoothTextStream(deltaController.stream).listen(
          emitTextSlice,
          onDone: () {
            if (!smoothDone!.isCompleted) smoothDone.complete();
          },
          onError: (_) {
            if (!smoothDone!.isCompleted) smoothDone.complete();
          },
        );
      }

      state = ChatRunState(
        isGenerating: true,
        phase: canThink
            ? ChatActivityPhase.thinking
            : ChatActivityPhase.preparingResponse,
        liveEvents: List.unmodifiable(recordedEvents),
        liveToolRecords: List.unmodifiable(liveRecords),
      );

      final turnResult = await orchestrator.runToolLoop(
        engine: engine,
        initialMessages: inferenceMessages,
        settings: settings,
        contextTokens: contextSize,
        enableThinking: canThink,
        useNativeTools: selectedModel.supportsNativeTools,
        authorizedFolders: authorizedFolders,
        initialRecords: toolBundle.records,
        isCancelled: () => _stopRequested,
        onPhase: (phase, detail) {
          if (!_stopRequested) {
            state = ChatRunState(
              isGenerating: true,
              phase: phase,
              phaseDetail: detail,
              liveReasoning: reasoningBuf.toString(),
              isReasoningActive: state.isReasoningActive,
              reasoningStartedAt: reasoningStartedAt,
              liveEvents: List.unmodifiable(recordedEvents),
              liveToolRecords: List.unmodifiable(liveRecords),
            );
          }
        },
        onApprovalRequired: (approval) {
          state = ChatRunState(
            isGenerating: true,
            phase: ChatActivityPhase.analyzingFiles,
            pendingApproval: approval,
            liveReasoning: reasoningBuf.toString(),
            liveEvents: List.unmodifiable(recordedEvents),
            liveToolRecords: List.unmodifiable(liveRecords),
          );
          return approval.decision;
        },
        onEvent: (event) {
          recordedEvents.add(event);
          if (event is ReasoningStartedEvent) {
            reasoningStartedAt = DateTime.now();
            state = ChatRunState(
              isGenerating: true,
              phase: ChatActivityPhase.thinking,
              isReasoningActive: true,
              reasoningStartedAt: reasoningStartedAt,
              liveReasoning: reasoningBuf.toString(),
              liveEvents: List.unmodifiable(recordedEvents),
              liveToolRecords: List.unmodifiable(liveRecords),
            );
          } else if (event is ReasoningDeltaEvent) {
            reasoningBuf.write(event.delta);
            state = ChatRunState(
              isGenerating: true,
              phase: ChatActivityPhase.thinking,
              isReasoningActive: true,
              reasoningStartedAt: reasoningStartedAt,
              liveReasoning: reasoningBuf.toString(),
              liveEvents: List.unmodifiable(recordedEvents),
              liveToolRecords: List.unmodifiable(liveRecords),
            );
          } else if (event is ReasoningCompletedEvent) {
            state = ChatRunState(
              isGenerating: true,
              phase: ChatActivityPhase.preparingResponse,
              isReasoningActive: false,
              reasoningStartedAt: reasoningStartedAt,
              liveReasoning: reasoningBuf.toString(),
              liveEvents: List.unmodifiable(recordedEvents),
              liveToolRecords: List.unmodifiable(liveRecords),
            );
          } else if (event is ResponseDeltaEvent) {
            if (deltaController != null) {
              if (!deltaController.isClosed) {
                deltaController.add(event.delta);
              }
            } else {
              emitTextSlice(event.delta);
            }
          }
        },
        onToolRecordUpdate: updateToolRecord,
      );

      if (deltaController != null && smoothDone != null && smoothSub != null) {
        unawaited(deltaController.close());
        await smoothDone.future;
        await smoothSub.cancel();
      }

      final finalText = smoothBuffer.isNotEmpty
          ? smoothBuffer.toString()
          : turnResult.text;

      conversation = _replaceMessage(
        conversation,
        assistantId,
        placeholderAssistant.copyWith(
          content: finalText.isEmpty && !_stopRequested
              ? 'I could not generate a response. Please try again.'
              : finalText,
          toolRecords: turnResult.records,
          sources: turnResult.sources,
          reasoningText: turnResult.reasoningText,
          reasoningDurationMs: turnResult.reasoningDurationMs,
          modelDisplayName: selectedModel.displayName,
          autoRouteTier: autoRouteTier,
          isError: finalText.isEmpty && !_stopRequested,
        ),
      );
      await ref.read(conversationListProvider.notifier).upsert(conversation);
      state = const ChatRunState();
    } catch (error) {
      final message = error is StateError
          ? error.message
          : 'Something went wrong while running locally: $error';
      conversation = _replaceMessage(
        conversation,
        assistantId,
        placeholderAssistant.copyWith(content: message, isError: true),
      );
      await ref.read(conversationListProvider.notifier).upsert(conversation);
      state = ChatRunState(error: message);
    }
  }

  Project? _resolveProjectFor(Conversation? existing) {
    final targetId = existing?.projectId ?? ref.read(activeProjectIdProvider);
    if (targetId == null) return null;
    for (final project in ref.read(projectListProvider)) {
      if (project.id == targetId) return project;
    }
    return null;
  }

  Future<void> _downloadInline(AiModel model) async {
    state = ChatRunState(
      isGenerating: true,
      phase: ChatActivityPhase.downloadingModel,
      phaseDetail: model.displayName,
      inlineDownload: ModelDownloadProgress(
        modelId: model.id,
        receivedBytes: 0,
        totalBytes: model.estimatedSizeBytes,
      ),
    );
    await ref.read(modelDownloadsProvider.notifier).downloadModel(
      model,
      onProgress: (progress) {
        if (_stopRequested) return;
        state = ChatRunState(
          isGenerating: true,
          phase: ChatActivityPhase.downloadingModel,
          phaseDetail: model.displayName,
          inlineDownload: progress,
        );
      },
    );
  }

  Future<void> regenerateLastResponse() async {
    final conv = ref.read(activeConversationProvider);
    if (conv == null || conv.messages.isEmpty || state.isGenerating) return;

    final lastUserIndex = conv.messages.lastIndexWhere(
      (m) => m.role == ChatRole.user,
    );
    if (lastUserIndex == -1) return;

    final lastUser = conv.messages[lastUserIndex];
    final trimmed = conv.copyWith(
      messages: conv.messages.sublist(0, lastUserIndex),
      updatedAt: DateTime.now(),
    );
    await ref.read(conversationListProvider.notifier).upsert(trimmed);
    await sendMessage(
      text: lastUser.content,
      attachments: lastUser.attachments,
    );
  }

  Conversation _replaceMessage(
    Conversation conversation,
    String messageId,
    ChatMessage updated,
  ) {
    final nextMessages = [
      for (final msg in conversation.messages)
        if (msg.id == messageId) updated else msg,
    ];
    return conversation.copyWith(
      messages: nextMessages,
      updatedAt: DateTime.now(),
    );
  }
}

final chatControllerProvider = NotifierProvider<ChatController, ChatRunState>(
  ChatController.new,
);
