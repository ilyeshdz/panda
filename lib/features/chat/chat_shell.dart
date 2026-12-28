import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme.dart';
import '../../../app/widgets/ai_gradient.dart';
import '../../../core/models/ai_model.dart';
import '../../../core/platform/window_controls.dart';
import '../conversations/conversation_models.dart';
import '../conversations/conversation_providers.dart';
import '../models/model_providers.dart';
import '../projects/project_dialog.dart';
import '../projects/project_models.dart';
import '../projects/project_providers.dart';
import '../settings/settings_dialog.dart';
import '../settings/settings_providers.dart';
import 'widgets/activity_panel.dart';
import 'widgets/composer_bar.dart';
import 'widgets/conversation_sidebar.dart';
import 'widgets/message_list.dart';
import 'widgets/onboarding_view.dart';

/// Main Panda application shell:
/// - Collapsible **left** sidebar (macOS traffic-light safe)
/// - Centered empty home hero with Panda logo & refined ambient glow
/// - Active conversation view with Thinking, tool cards & docked composer
/// - Optional collapsible **right** Activity & Sources panel (`⌘⇧I`)
/// - Browser-style zoom shortcuts (`⌘+`, `⌘-`, `⌘0`) + full native menu wiring
class ChatShell extends ConsumerStatefulWidget {
  const ChatShell({super.key});

  @override
  ConsumerState<ChatShell> createState() => _ChatShellState();
}

class _ChatShellState extends ConsumerState<ChatShell> {
  bool _sidebarOpen = true;
  bool _activityOpen = false;
  bool _onboardingDismissed = false;
  bool _appliedDefaultProject = false;

  @override
  void initState() {
    super.initState();
    WindowControls.registerCommandHandler(
      onOpenSettings: () {
        if (mounted) showSettingsDialog(context);
      },
      onOpenAbout: () {
        if (mounted) {
          showSettingsDialog(context, initialSection: SettingsSection.about);
        }
      },
      onNewChat: () {
        if (mounted) {
          ref.read(chatControllerProvider.notifier).startNewChat();
        }
      },
      onToggleSidebar: () {
        if (mounted) setState(() => _sidebarOpen = !_sidebarOpen);
      },
      onToggleActivityPanel: () {
        if (mounted) setState(() => _activityOpen = !_activityOpen);
      },
      onToggleThinking: _toggleThinking,
      onRegenerate: () {
        if (mounted) {
          ref.read(chatControllerProvider.notifier).regenerateLastResponse();
        }
      },
      onDeleteConversation: () {
        final activeId = ref.read(activeConversationIdProvider);
        if (mounted && activeId != null) {
          ref.read(conversationListProvider.notifier).delete(activeId);
        }
      },
      onZoomIn: () => _adjustZoom(0.05),
      onZoomOut: () => _adjustZoom(-0.05),
      onResetZoom: () => _setZoom(1.0),
      onOpenUrl: (url) async {
        final uri = Uri.tryParse(url);
        if (uri != null) {
          try {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } catch (_) {}
        }
      },
    );
  }

  void _toggleThinking() {
    if (!mounted) return;
    ref
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(thinkingModeEnabled: !s.thinkingModeEnabled));
  }

  void _adjustZoom(double delta) {
    if (!mounted) return;
    ref
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(uiScale: s.uiScale + delta));
  }

  void _setZoom(double scale) {
    if (!mounted) return;
    ref
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(uiScale: scale));
  }

  void _toggleSidebar(bool isWide) {
    if (isWide) {
      setState(() => _sidebarOpen = !_sidebarOpen);
    } else {
      showShadSheet<void>(
        context: context,
        side: ShadSheetSide.left,
        builder: (sheetContext) => SizedBox(
          width: InlineAiTheme.sidebarWidth,
          child: ConversationSidebar(
            onConversationSelected: () => Navigator.of(sheetContext).pop(),
          ),
        ),
      );
    }
  }

  void _toggleActivity(bool canDockRight) {
    if (canDockRight) {
      setState(() => _activityOpen = !_activityOpen);
    } else {
      showShadSheet<void>(
        context: context,
        side: ShadSheetSide.right,
        builder: (sheetContext) => SizedBox(
          width: InlineAiTheme.activityPanelWidth,
          child: ActivityPanel(
            onClose: () => Navigator.of(sheetContext).pop(),
          ),
        ),
      );
    }
  }

  KeyEventResult _handleGlobalKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final hw = HardwareKeyboard.instance;
    final hasPrimaryMod = WindowControls.isMacOSDesktop
        ? hw.isMetaPressed
        : (hw.isControlPressed || hw.isMetaPressed);
    if (!hasPrimaryMod) return KeyEventResult.ignored;

    final key = event.logicalKey;
    final ch = event.character;

    // Layout-safe browser-style zoom (works across AZERTY, QWERTY, QWERTZ)
    final isZoomIn =
        key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd ||
        ch == '+' ||
        ch == '=';
    if (isZoomIn) {
      _adjustZoom(0.05);
      return KeyEventResult.handled;
    }
    final isZoomOut =
        key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract ||
        ch == '-';
    if (isZoomOut) {
      _adjustZoom(-0.05);
      return KeyEventResult.handled;
    }
    final isZoomReset =
        key == LogicalKeyboardKey.digit0 ||
        key == LogicalKeyboardKey.numpad0 ||
        ch == '0';
    if (isZoomReset) {
      _setZoom(1.0);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.comma) {
      showSettingsDialog(context);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyN) {
      ref.read(chatControllerProvider.notifier).startNewChat();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backslash) {
      setState(() => _sidebarOpen = !_sidebarOpen);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyI && hw.isShiftPressed) {
      setState(() => _activityOpen = !_activityOpen);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyT && hw.isShiftPressed) {
      _toggleThinking();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyR && !hw.isShiftPressed) {
      ref.read(chatControllerProvider.notifier).regenerateLastResponse();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = SurfaceTokens.of(context);
    final activeConversation = ref.watch(activeConversationProvider);
    final activeProject = ref.watch(activeProjectProvider);
    final projects = ref.watch(projectListProvider);
    final defaultProjectId = ref.watch(settingsProvider).defaultProjectId;
    final downloads = ref.watch(modelDownloadsProvider);

    // Apply default project once on launch if configured and still present.
    if (!_appliedDefaultProject &&
        defaultProjectId != null &&
        projects.isNotEmpty) {
      _appliedDefaultProject = true;
      final match = projects
          .where((p) => p.id == defaultProjectId && !p.archived)
          .firstOrNull;
      if (match != null && ref.read(activeProjectIdProvider) == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref.read(activeProjectIdProvider.notifier).select(match.id);
          }
        });
      }
    }

    final hasMessages =
        activeConversation != null && activeConversation.messages.isNotEmpty;
    final showOnboarding =
        !hasMessages &&
        activeProject == null &&
        downloads.isLoaded &&
        !downloads.hasAnyChatModel &&
        !_onboardingDismissed;

    final activityCount = hasMessages
        ? activeConversation.messages.fold<int>(
            0,
            (sum, m) => sum + m.toolRecords.length + m.sources.length,
          )
        : 0;

    return Focus(
      autofocus: true,
      onKeyEvent: _handleGlobalKeyEvent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= InlineAiTheme.wideBreakpoint;
          final canDockRight =
              constraints.maxWidth >= InlineAiTheme.activityBreakpoint;
          final showLeftInset = !isWide || !_sidebarOpen;

          return DecoratedBox(
            decoration: BoxDecoration(color: surfaces.canvas),
            child: Row(
              children: [
                // Left-side conversation history sidebar
                if (isWide)
                  AnimatedContainer(
                    duration: InlineAiTheme.sidebarDuration,
                    curve: Curves.easeOutCubic,
                    width: _sidebarOpen ? InlineAiTheme.sidebarWidth : 0,
                    decoration: BoxDecoration(
                      border: _sidebarOpen
                          ? Border(
                              right: BorderSide(color: surfaces.hairline),
                            )
                          : null,
                    ),
                    child: _sidebarOpen
                        ? ClipRect(
                            child: ConversationSidebar(
                              onCollapse: () =>
                                  setState(() => _sidebarOpen = false),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                // Main conversation area
                Expanded(
                  key: const Key('main_chat_area'),
                  child: Column(
                    children: [
                      _MainTopBar(
                        showLeftInset: showLeftInset,
                        showSidebarButton: showLeftInset,
                        activeProject: activeProject,
                        title: hasMessages ? activeConversation.title : null,
                        activityCount: activityCount,
                        activityOpen: _activityOpen && canDockRight,
                        onOpenSidebar: () => _toggleSidebar(isWide),
                        onToggleActivity: () => _toggleActivity(canDockRight),
                        onNewChat: () => ref
                            .read(chatControllerProvider.notifier)
                            .startNewChat(projectId: activeProject?.id),
                        onEditProject: activeProject == null
                            ? null
                            : () => showProjectDialog(
                                context,
                                existing: activeProject,
                              ),
                        onExitProject: activeProject == null
                            ? null
                            : () {
                                ref
                                    .read(activeProjectIdProvider.notifier)
                                    .select(null);
                                ref
                                    .read(activeConversationIdProvider.notifier)
                                    .select(null);
                              },
                      ),
                      Expanded(
                        child: hasMessages
                            ? Column(
                                children: [
                                  const Expanded(child: MessageList()),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      8,
                                      20,
                                      18,
                                    ),
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: InlineAiTheme.maxContentWidth,
                                      ),
                                      child: ComposerBar(
                                        hintText: activeProject != null
                                            ? 'Ask anything in ${activeProject.name}...'
                                            : null,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : (activeProject != null
                                  ? _ProjectWorkspaceHero(
                                      project: activeProject,
                                      onExit: () => ref
                                          .read(
                                            activeProjectIdProvider.notifier,
                                          )
                                          .select(null),
                                    )
                                  : (showOnboarding
                                        ? OnboardingView(
                                            onSkip: () => setState(
                                              () => _onboardingDismissed = true,
                                            ),
                                          )
                                        : const _EmptyHomeHero())),
                      ),
                    ],
                  ),
                ),
                // Optional collapsible right-side Activity & Sources panel
                if (canDockRight)
                  AnimatedContainer(
                    duration: InlineAiTheme.sidebarDuration,
                    curve: Curves.easeOutCubic,
                    width: _activityOpen
                        ? InlineAiTheme.activityPanelWidth
                        : 0,
                    decoration: BoxDecoration(
                      border: _activityOpen
                          ? Border(left: BorderSide(color: surfaces.hairline))
                          : null,
                    ),
                    child: _activityOpen
                        ? ClipRect(
                            child: ActivityPanel(
                              onClose: () =>
                                  setState(() => _activityOpen = false),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MainTopBar extends StatelessWidget {
  const _MainTopBar({
    required this.showLeftInset,
    required this.showSidebarButton,
    required this.activityCount,
    required this.activityOpen,
    required this.onOpenSidebar,
    required this.onToggleActivity,
    required this.onNewChat,
    this.activeProject,
    this.onEditProject,
    this.onExitProject,
    this.title,
  });

  final bool showLeftInset;
  final bool showSidebarButton;
  final int activityCount;
  final bool activityOpen;
  final VoidCallback onOpenSidebar;
  final VoidCallback onToggleActivity;
  final VoidCallback onNewChat;
  final Project? activeProject;
  final VoidCallback? onEditProject;
  final VoidCallback? onExitProject;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final leftPadding = showLeftInset
        ? WindowControls.trafficLightInset + 10
        : 14.0;

    return WindowDragArea(
      child: SizedBox(
        height: InlineAiTheme.titleBarHeight,
        child: Padding(
          padding: EdgeInsets.only(left: leftPadding, right: 12),
          child: Row(
            children: [
              if (showSidebarButton) ...[
                Semantics(
                  button: true,
                  label: 'Show sidebar',
                  child: ShadIconButton.ghost(
                    key: const Key('sidebar_toggle_button'),
                    width: 28,
                    height: 28,
                    icon: Icon(
                      LucideIcons.panelLeft,
                      size: 16,
                      color: theme.colorScheme.mutedForeground,
                    ),
                    onPressed: onOpenSidebar,
                  ),
                ),
                const SizedBox(width: 2),
                Semantics(
                  button: true,
                  label: 'New chat',
                  child: ShadIconButton.ghost(
                    width: 28,
                    height: 28,
                    icon: Icon(
                      LucideIcons.squarePen,
                      size: 15.5,
                      color: theme.colorScheme.mutedForeground,
                    ),
                    onPressed: onNewChat,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (activeProject != null) ...[
                Container(
                  key: const Key('active_project_pill'),
                  height: 28,
                  padding: const EdgeInsets.only(left: 9, right: 4),
                  decoration: BoxDecoration(
                    color: surfaces.sidebar,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: theme.colorScheme.ring.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        activeProject!.isolatedMemory
                            ? LucideIcons.folderLock
                            : LucideIcons.folder,
                        size: 12.5,
                        color: theme.colorScheme.foreground,
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 180),
                        child: Text(
                          activeProject!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.small.copyWith(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (activeProject!.isolatedMemory) ...[
                        const SizedBox(width: 6),
                        Text(
                          'Isolated',
                          style: theme.textTheme.muted.copyWith(fontSize: 10.5),
                        ),
                      ],
                      if (onEditProject != null) ...[
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: onEditProject,
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: Icon(
                              LucideIcons.slidersHorizontal,
                              size: 11.5,
                              color: theme.colorScheme.mutedForeground,
                            ),
                          ),
                        ),
                      ],
                      if (onExitProject != null)
                        GestureDetector(
                          onTap: onExitProject,
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: Icon(
                              LucideIcons.x,
                              size: 11.5,
                              color: theme.colorScheme.mutedForeground,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
              ],
              if (title != null)
                Expanded(
                  child: Text(
                    title!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.small.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.foreground.withValues(
                        alpha: 0.85,
                      ),
                    ),
                  ),
                )
              else
                const Spacer(),
              // Optional right-side Activity & Sources panel button
              Semantics(
                button: true,
                toggled: activityOpen,
                label: 'Toggle activity and sources panel',
                child: GestureDetector(
                  key: const Key('activity_panel_toggle_button'),
                  onTap: onToggleActivity,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: activityOpen ? surfaces.selectedFill : null,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.panelRight,
                            size: 16,
                            color: activityOpen
                                ? theme.colorScheme.foreground
                                : theme.colorScheme.mutedForeground,
                          ),
                          if (activityCount > 0) ...[
                            const SizedBox(width: 5),
                            Text(
                              '$activityCount',
                              style: theme.textTheme.muted.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyHomeHero extends ConsumerWidget {
  const _EmptyHomeHero();

  static const _starterPrompts = [
    'Summarize a document',
    'Explain a topic simply',
    'Analyze a CSV table',
    'Brainstorm ideas',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ShadTheme.of(context);
    final settings = ref.watch(settingsProvider);
    final downloads = ref.watch(modelDownloadsProvider);
    final recommendation = ref.watch(modelRecommendationProvider);
    final surfaces = SurfaceTokens.of(context);

    final needsSetup = downloads.isLoaded && !downloads.hasAnyChatModel;
    final batch = downloads.batchProgress;

    return Stack(
      alignment: Alignment.center,
      children: [
        AmbientAiGlow(
          enabled: settings.showAmbientGlow,
          animate: !settings.reducedMotion,
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 48),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: InlineAiTheme.heroComposerWidth,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'How can I help?',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.h1.copyWith(
                    fontSize: 30,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.7,
                  ),
                ),
                const SizedBox(height: 24),
                const ComposerBar(openPopoversBelow: true),
                const SizedBox(height: 14),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.lock,
                      size: 12,
                      color: theme.colorScheme.mutedForeground,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '100% private · Runs locally on your device',
                      style: theme.textTheme.muted.copyWith(fontSize: 12),
                    ),
                  ],
                ),
                if (batch != null) ...[
                  const SizedBox(height: 22),
                  _SetupProgressCard(
                    batch: batch,
                    onCancel: () => ref
                        .read(modelDownloadsProvider.notifier)
                        .cancelAllBatchDownloads(),
                  ),
                ] else if (needsSetup && recommendation != null) ...[
                  const SizedBox(height: 22),
                  Container(
                    key: const Key('first_run_setup_card'),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surfaces.composer.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: surfaces.hairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.circleCheck,
                              size: 16,
                              color: Color(0xFF16A34A),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Your device is ready for Panda',
                                style: theme.textTheme.small.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              ModelDownloadProgress.formatBytes(
                                recommendation.fastModel.estimatedSizeBytes,
                              ),
                              style: theme.textTheme.muted.copyWith(
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Start typing to download automatically, or install the recommended setup once so Panda works offline.',
                          style: theme.textTheme.muted.copyWith(fontSize: 12.5),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ShadButton(
                              size: ShadButtonSize.sm,
                              leading: const Icon(
                                LucideIcons.download,
                                size: 13.5,
                              ),
                              onPressed: () => ref
                                  .read(modelDownloadsProvider.notifier)
                                  .downloadRecommendedSetup(recommendation),
                              child: const Text('Install recommended'),
                            ),
                            ShadButton.outline(
                              size: ShadButtonSize.sm,
                              onPressed: () => ref
                                  .read(modelDownloadsProvider.notifier)
                                  .downloadQuickStart(recommendation),
                              child: const Text('Quick start'),
                            ),
                            ShadButton.ghost(
                              size: ShadButtonSize.sm,
                              onPressed: () => showSettingsDialog(
                                context,
                                initialSection: SettingsSection.models,
                              ),
                              child: const Text('Details'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final prompt in _starterPrompts)
                        ShadButton.outline(
                          size: ShadButtonSize.sm,
                          decoration: ShadDecoration(
                            border: ShadBorder.all(
                              color: surfaces.hairline,
                              radius: BorderRadius.circular(999),
                            ),
                          ),
                          onPressed: () => ref
                              .read(chatControllerProvider.notifier)
                              .sendMessage(text: prompt),
                          child: Text(
                            prompt,
                            style: theme.textTheme.small.copyWith(
                              fontSize: 12.5,
                              color: theme.colorScheme.mutedForeground,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProjectWorkspaceHero extends ConsumerWidget {
  const _ProjectWorkspaceHero({
    required this.project,
    required this.onExit,
  });

  final Project project;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final settings = ref.watch(settingsProvider);
    final projectChats = ref
        .watch(conversationListProvider)
        .where((c) => c.projectId == project.id && !c.archived)
        .take(5)
        .toList();

    return Stack(
      alignment: Alignment.center,
      children: [
        AmbientAiGlow(
          enabled: settings.showAmbientGlow,
          animate: !settings.reducedMotion,
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: InlineAiTheme.heroComposerWidth,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: surfaces.sidebar,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: surfaces.hairline),
                      ),
                      child: Icon(
                        project.isolatedMemory
                            ? LucideIcons.folderLock
                            : LucideIcons.folder,
                        size: 16,
                        color: theme.colorScheme.foreground,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        project.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.h2.copyWith(
                          fontSize: 28,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.6,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    ShadBadge.secondary(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      child: Text(
                        project.isolatedMemory
                            ? 'Isolated memory'
                            : 'Shared memory',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    for (final folder in project.authorizedFolderPaths.take(3))
                      ShadBadge.outline(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: Text(
                          folder.split('/').last,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
                if (project.customInstructions.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    project.customInstructions.trim(),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.muted.copyWith(fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 22),
                ComposerBar(
                  openPopoversBelow: true,
                  hintText: 'Ask anything in ${project.name}...',
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ShadButton.ghost(
                      size: ShadButtonSize.sm,
                      leading: const Icon(
                        LucideIcons.slidersHorizontal,
                        size: 13,
                      ),
                      onPressed: () =>
                          showProjectDialog(context, existing: project),
                      child: const Text('Project settings'),
                    ),
                    const SizedBox(width: 6),
                    ShadButton.ghost(
                      size: ShadButtonSize.sm,
                      onPressed: onExit,
                      child: const Text('All chats'),
                    ),
                  ],
                ),
                if (projectChats.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  Text(
                    'Chats in ${project.name}',
                    style: theme.textTheme.muted.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final conv in projectChats)
                    _ProjectChatCard(
                      conversation: conv,
                      onTap: () => ref
                          .read(activeConversationIdProvider.notifier)
                          .select(conv.id),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProjectChatCard extends StatefulWidget {
  const _ProjectChatCard({required this.conversation, required this.onTap});

  final Conversation conversation;
  final VoidCallback onTap;

  @override
  State<_ProjectChatCard> createState() => _ProjectChatCardState();
}

class _ProjectChatCardState extends State<_ProjectChatCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: _hovered
                ? surfaces.hoverFill
                : surfaces.sidebar.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: surfaces.hairline),
          ),
          child: Row(
            children: [
              Icon(
                LucideIcons.messageSquare,
                size: 14,
                color: theme.colorScheme.mutedForeground,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.conversation.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.small.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 14,
                color: theme.colorScheme.mutedForeground,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SetupProgressCard extends StatelessWidget {
  const _SetupProgressCard({required this.batch, required this.onCancel});

  final BatchInstallProgress batch;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    return Container(
      key: const Key('setup_progress_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaces.composer,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: surfaces.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  batch.statusMessage,
                  style: theme.textTheme.small.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${batch.percent}%',
                style: theme.textTheme.small.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ShadProgress(value: batch.fraction, minHeight: 6),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Step ${batch.currentStep} of ${batch.totalSteps} · '
                  '${ModelDownloadProgress.formatBytes(batch.downloadedBytes)} of '
                  '${ModelDownloadProgress.formatBytes(batch.totalBytes)}'
                  '${batch.etaLabel != null ? ' · ${batch.etaLabel}' : ''}',
                  style: theme.textTheme.muted.copyWith(fontSize: 11.5),
                ),
              ),
              ShadButton.ghost(
                size: ShadButtonSize.sm,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                onPressed: onCancel,
                child: const Text('Cancel'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
