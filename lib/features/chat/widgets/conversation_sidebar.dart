import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../app/theme.dart';
import '../../../app/widgets/panda_controls.dart';
import '../../../core/config/app_channel.dart';
import '../../../core/platform/window_controls.dart';
import '../../conversations/conversation_models.dart';
import '../../conversations/conversation_providers.dart';
import '../../models/model_providers.dart';
import '../../projects/project_dialog.dart';
import '../../projects/project_models.dart';
import '../../projects/project_providers.dart';
import '../../settings/settings_dialog.dart';

/// Left-side conversation & project workspace sidebar:
/// - macOS traffic-light safe zone + two compact icon buttons (New chat / New project)
/// - Projects section with isolated-memory indicator and edit modal trigger
/// - Fixed-height rows so hover actions never cause vertical glitches
/// - Per-conversation popover menu: Rename, Move to project, Archive, Delete
class ConversationSidebar extends ConsumerStatefulWidget {
  const ConversationSidebar({
    super.key,
    this.onConversationSelected,
    this.onCollapse,
  });

  final VoidCallback? onConversationSelected;
  final VoidCallback? onCollapse;

  @override
  ConsumerState<ConversationSidebar> createState() =>
      _ConversationSidebarState();
}

class _ConversationSidebarState extends ConsumerState<ConversationSidebar> {
  String _searchQuery = '';
  bool _showArchived = false;

  Map<String, List<Conversation>> _groupConversations(
    List<Conversation> conversations,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final lastWeek = today.subtract(const Duration(days: 7));

    final groups = <String, List<Conversation>>{
      'Today': [],
      'Yesterday': [],
      'Previous 7 days': [],
      'Earlier': [],
    };

    for (final conv in conversations) {
      final date = DateTime(
        conv.updatedAt.year,
        conv.updatedAt.month,
        conv.updatedAt.day,
      );
      if (!date.isBefore(today)) {
        groups['Today']!.add(conv);
      } else if (!date.isBefore(yesterday)) {
        groups['Yesterday']!.add(conv);
      } else if (!date.isBefore(lastWeek)) {
        groups['Previous 7 days']!.add(conv);
      } else {
        groups['Earlier']!.add(conv);
      }
    }

    groups.removeWhere((_, items) => items.isEmpty);
    return groups;
  }

  Future<void> _promptRename(Conversation conv) async {
    final ctrl = TextEditingController(text: conv.title);
    final newTitle = await showShadDialog<String?>(
      context: context,
      builder: (dialogCtx) => ShadDialog(
        title: const Text('Rename chat'),
        actions: [
          ShadButton.ghost(
            size: ShadButtonSize.sm,
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          ShadButton(
            size: ShadButtonSize.sm,
            onPressed: () => Navigator.of(dialogCtx).pop(ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: ShadInput(
            controller: ctrl,
            autofocus: true,
            onSubmitted: (v) => Navigator.of(dialogCtx).pop(v.trim()),
          ),
        ),
      ),
    );
    ctrl.dispose();
    if (newTitle != null && newTitle.isNotEmpty) {
      await ref
          .read(conversationListProvider.notifier)
          .rename(conv.id, newTitle);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final allConversations = ref.watch(conversationListProvider);
    final activeId = ref.watch(activeConversationIdProvider);
    final projects = ref.watch(projectListProvider);
    final activeProjectId = ref.watch(activeProjectIdProvider);
    final downloads = ref.watch(modelDownloadsProvider);

    final visibleProjects = projects.where((p) => !p.archived).toList();
    final archivedCount = allConversations.where((c) => c.archived).length;

    final scoped = allConversations.where((conv) {
      if (conv.archived != _showArchived) return false;
      if (activeProjectId != null && conv.projectId != activeProjectId) {
        return false;
      }
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return conv.title.toLowerCase().contains(q) ||
          conv.messages.any((m) => m.content.toLowerCase().contains(q));
    }).toList();

    final grouped = _groupConversations(scoped);
    final batch = downloads.batchProgress;
    final activeSingle = downloads.activeDownloads.values
        .where((p) => p.isDownloading)
        .firstOrNull;

    return Container(
      key: const Key('conversation_sidebar'),
      color: surfaces.sidebar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top drag bar with macOS traffic-light safe zone + compact New chat & New project icon buttons
          WindowDragArea(
            child: SizedBox(
              height: InlineAiTheme.titleBarHeight,
              child: Padding(
                padding: EdgeInsets.only(
                  left: WindowControls.trafficLightInset + 8,
                  right: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    PandaToolbarButton(
                      key: const Key('new_chat_button'),
                      semanticLabel: 'New chat',
                      icon: LucideIcons.squarePen,
                      height: 28,
                      borderRadius: 8,
                      onPressed: () {
                        ref
                            .read(chatControllerProvider.notifier)
                            .startNewChat(projectId: activeProjectId);
                        widget.onConversationSelected?.call();
                      },
                    ),
                    const SizedBox(width: 2),
                    PandaToolbarButton(
                      key: const Key('new_project_button'),
                      semanticLabel: 'New project',
                      icon: LucideIcons.folderPlus,
                      height: 28,
                      borderRadius: 8,
                      onPressed: () => showProjectDialog(context),
                    ),
                    if (widget.onCollapse != null) ...[
                      const SizedBox(width: 2),
                      PandaToolbarButton(
                        key: const Key('sidebar_collapse_button'),
                        semanticLabel: 'Collapse sidebar',
                        icon: LucideIcons.panelLeft,
                        height: 28,
                        borderRadius: 8,
                        onPressed: widget.onCollapse,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          // Compact rounded search field
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
            child: ShadInput(
              placeholder: const Text('Search…'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: ShadDecoration(
                color: surfaces.hoverFill,
                border: ShadBorder.all(
                  color: const Color(0x00000000),
                  radius: BorderRadius.circular(10),
                ),
              ),
              leading: Icon(
                LucideIcons.search,
                size: 13.5,
                color: theme.colorScheme.mutedForeground,
              ),
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
          ),
          // Projects & grouped conversation history
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              children: [
                if (visibleProjects.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Projects',
                            style: theme.textTheme.muted.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (activeProjectId != null)
                          GestureDetector(
                            onTap: () => ref
                                .read(activeProjectIdProvider.notifier)
                                .select(null),
                            child: Text(
                              'All chats',
                              style: theme.textTheme.muted.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (final project in visibleProjects)
                    _ProjectRow(
                      project: project,
                      selected: project.id == activeProjectId,
                      onTap: () {
                        final notifier =
                            ref.read(activeProjectIdProvider.notifier);
                        notifier.select(
                          project.id == activeProjectId ? null : project.id,
                        );
                      },
                      onEdit: () =>
                          showProjectDialog(context, existing: project),
                    ),
                  const SizedBox(height: 8),
                ],
                if (scoped.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      _showArchived
                          ? 'No archived chats'
                          : (_searchQuery.isEmpty
                              ? 'Your chats appear here'
                              : 'No matching chats'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.muted.copyWith(fontSize: 12),
                    ),
                  )
                else
                  for (final entry in grouped.entries) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                      child: Text(
                        entry.key,
                        style: theme.textTheme.muted.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    for (final conv in entry.value)
                      _ConversationRow(
                        conversation: conv,
                        projects: visibleProjects,
                        selected: conv.id == activeId,
                        onTap: () {
                          ref
                              .read(activeConversationIdProvider.notifier)
                              .select(conv.id);
                          widget.onConversationSelected?.call();
                        },
                        onRename: () => _promptRename(conv),
                        onMoveToProject: (projectId) => ref
                            .read(conversationListProvider.notifier)
                            .moveToProject(conv.id, projectId),
                        onToggleArchive: () => ref
                            .read(conversationListProvider.notifier)
                            .toggleArchive(conv.id),
                        onDelete: () => ref
                            .read(conversationListProvider.notifier)
                            .delete(conv.id),
                      ),
                  ],
                if (archivedCount > 0 || _showArchived) ...[
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: _FixedActionRow(
                      icon: _showArchived
                          ? LucideIcons.messageSquare
                          : LucideIcons.archive,
                      label: _showArchived
                          ? 'Back to chats'
                          : 'Archived ($archivedCount)',
                      onTap: () =>
                          setState(() => _showArchived = !_showArchived),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Optional subtle download status pill (only while downloading)
          if (batch != null || activeSingle != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
              child: GestureDetector(
                onTap: () => showSettingsDialog(
                  context,
                  initialSection: SettingsSection.models,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: surfaces.hoverFill,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            LucideIcons.download,
                            size: 12.5,
                            color: theme.colorScheme.mutedForeground,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              batch != null
                                  ? 'Downloading model… (${batch.currentStep}/${batch.totalSteps})'
                                  : 'Downloading model…',
                              style: theme.textTheme.small.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            batch != null
                                ? '${batch.percent}%'
                                : activeSingle!.percentageLabel,
                            style: theme.textTheme.muted.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ShadProgress(
                        value: batch != null
                            ? batch.fraction
                            : activeSingle!.fraction,
                        minHeight: 3,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          // Minimal footer: Settings (+ subtle Canary badge in Canary builds)
          Container(height: 1, color: surfaces.hairline),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
            child: Row(
              children: [
                Expanded(
                  child: _FixedActionRow(
                    key: const Key('sidebar_settings_button'),
                    icon: LucideIcons.settings,
                    label: 'Settings',
                    shortcutHint: WindowControls.isMacOSDesktop ? '⌘,' : null,
                    onTap: () => showSettingsDialog(context),
                  ),
                ),
                if (AppChannel.current.isCanary) ...[
                  const SizedBox(width: 6),
                  const ShadBadge.outline(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text('Canary', style: TextStyle(fontSize: 10)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FixedActionRow extends StatefulWidget {
  const _FixedActionRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.shortcutHint,
  });

  final IconData icon;
  final String label;
  final String? shortcutHint;
  final VoidCallback onTap;

  @override
  State<_FixedActionRow> createState() => _FixedActionRowState();
}

class _FixedActionRowState extends State<_FixedActionRow> {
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
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: _hovered ? surfaces.hoverFill : null,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 15,
                color: theme.colorScheme.foreground.withValues(alpha: 0.78),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.small.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: theme.colorScheme.foreground.withValues(alpha: 0.88),
                  ),
                ),
              ),
              if (widget.shortcutHint != null)
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 100),
                  opacity: _hovered ? 1.0 : 0.0,
                  child: Text(
                    widget.shortcutHint!,
                    style: theme.textTheme.muted.copyWith(fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectRow extends StatefulWidget {
  const _ProjectRow({
    required this.project,
    required this.selected,
    required this.onTap,
    required this.onEdit,
  });

  final Project project;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onEdit;

  @override
  State<_ProjectRow> createState() => _ProjectRowState();
}

class _ProjectRowState extends State<_ProjectRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final showEdit = _hovered || widget.selected;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          key: Key('project_row_${widget.project.id}'),
          height: 34,
          margin: const EdgeInsets.only(bottom: 1),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: widget.selected
                ? surfaces.selectedFill
                : (_hovered ? surfaces.hoverFill : null),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                widget.project.isolatedMemory
                    ? LucideIcons.folderLock
                    : LucideIcons.folder,
                size: 14.5,
                color: theme.colorScheme.mutedForeground,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.project.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.small.copyWith(
                    fontSize: 13,
                    fontWeight: widget.selected
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
              ),
              IgnorePointer(
                ignoring: !showEdit,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 100),
                  opacity: showEdit ? 1.0 : 0.0,
                  child: GestureDetector(
                    onTap: widget.onEdit,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        LucideIcons.slidersHorizontal,
                        size: 12.5,
                        color: theme.colorScheme.mutedForeground,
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

class _ConversationRow extends StatefulWidget {
  const _ConversationRow({
    required this.conversation,
    required this.projects,
    required this.selected,
    required this.onTap,
    required this.onRename,
    required this.onMoveToProject,
    required this.onToggleArchive,
    required this.onDelete,
  });

  final Conversation conversation;
  final List<Project> projects;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final ValueChanged<String?> onMoveToProject;
  final VoidCallback onToggleArchive;
  final VoidCallback onDelete;

  @override
  State<_ConversationRow> createState() => _ConversationRowState();
}

class _ConversationRowState extends State<_ConversationRow> {
  final ShadPopoverController _menuController = ShadPopoverController();
  bool _hovered = false;

  @override
  void dispose() {
    _menuController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final showMenu = _hovered || widget.selected;

    // Strictly fixed height (34 px) with trailing icon always mounted so
    // hovering NEVER shifts row height or sibling conversations.
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          key: Key('conversation_row_${widget.conversation.id}'),
          height: 34,
          margin: const EdgeInsets.only(bottom: 1),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: widget.selected
                ? surfaces.selectedFill
                : (_hovered ? surfaces.hoverFill : null),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.conversation.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.small.copyWith(
                    fontSize: 13,
                    fontWeight: widget.selected
                        ? FontWeight.w500
                        : FontWeight.w400,
                    color: theme.colorScheme.foreground.withValues(
                      alpha: widget.selected ? 1.0 : 0.85,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IgnorePointer(
                ignoring: !showMenu,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 100),
                  opacity: showMenu ? 1.0 : 0.0,
                  child: ShadPopover(
                    controller: _menuController,
                    anchor: const ShadAnchor(
                      childAlignment: Alignment.topRight,
                      overlayAlignment: Alignment.bottomRight,
                      offset: Offset(0, 4),
                    ),
                    padding: const EdgeInsets.all(5),
                    decoration: ShadDecoration(
                      color: surfaces.popover,
                      border: ShadBorder.all(
                        color: surfaces.hairline,
                        radius: BorderRadius.circular(12),
                      ),
                    ),
                    popover: (_) => SizedBox(
                      width: 186,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _MenuTile(
                            icon: LucideIcons.pencil,
                            label: 'Rename',
                            onTap: () {
                              _menuController.hide();
                              widget.onRename();
                            },
                          ),
                          if (widget.projects.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              child: Text(
                                'Move to project',
                                style: theme.textTheme.muted.copyWith(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            if (widget.conversation.projectId != null)
                              _MenuTile(
                                icon: LucideIcons.inbox,
                                label: 'No project',
                                onTap: () {
                                  _menuController.hide();
                                  widget.onMoveToProject(null);
                                },
                              ),
                            for (final p in widget.projects)
                              _MenuTile(
                                icon: p.id == widget.conversation.projectId
                                    ? LucideIcons.check
                                    : LucideIcons.folder,
                                label: p.name,
                                onTap: () {
                                  _menuController.hide();
                                  widget.onMoveToProject(p.id);
                                },
                              ),
                          ],
                          _MenuTile(
                            icon: widget.conversation.archived
                                ? LucideIcons.archiveRestore
                                : LucideIcons.archive,
                            label: widget.conversation.archived
                                ? 'Unarchive'
                                : 'Archive',
                            onTap: () {
                              _menuController.hide();
                              widget.onToggleArchive();
                            },
                          ),
                          Container(
                            height: 1,
                            margin: const EdgeInsets.symmetric(vertical: 3),
                            color: surfaces.hairline,
                          ),
                          _MenuTile(
                            icon: LucideIcons.trash2,
                            label: 'Delete',
                            destructive: true,
                            onTap: () {
                              _menuController.hide();
                              widget.onDelete();
                            },
                          ),
                        ],
                      ),
                    ),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _menuController.toggle,
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: Center(
                          child: Icon(
                            LucideIcons.ellipsis,
                            size: 14,
                            color: theme.colorScheme.mutedForeground,
                          ),
                        ),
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

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final color = destructive
        ? theme.colorScheme.destructive
        : theme.colorScheme.foreground;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        child: Row(
          children: [
            Icon(icon, size: 13.5, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.small.copyWith(
                  fontSize: 12.5,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
