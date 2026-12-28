import 'dart:ui' show ImageFilter;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../app/theme.dart';
import '../settings/settings_providers.dart';
import 'project_models.dart';
import 'project_providers.dart';

/// Opens Panda's project workspace configuration dialog with subtle blur.
Future<Project?> showProjectDialog(
  BuildContext context, {
  Project? existing,
}) {
  final reducedMotion = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<Project?>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close project dialog',
    barrierColor: const Color(0x1E000000),
    transitionDuration: reducedMotion
        ? Duration.zero
        : InlineAiTheme.dialogDuration,
    pageBuilder: (dialogContext, _, _) => ProjectDialog(existing: existing),
    transitionBuilder: (dialogContext, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      if (reducedMotion) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 3.5, sigmaY: 3.5),
          child: child,
        );
      }
      return AnimatedBuilder(
        animation: curved,
        builder: (context, _) {
          final blur = 3.5 * curved.value;
          return BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: FadeTransition(
              opacity: curved,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.97, end: 1.0).animate(curved),
                child: child,
              ),
            ),
          );
        },
      );
    },
  );
}

class ProjectDialog extends ConsumerStatefulWidget {
  const ProjectDialog({super.key, this.existing});

  final Project? existing;

  @override
  ConsumerState<ProjectDialog> createState() => _ProjectDialogState();
}

class _ProjectDialogState extends ConsumerState<ProjectDialog> {
  late final TextEditingController _nameCtrl = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _instructionsCtrl = TextEditingController(
    text: widget.existing?.customInstructions ?? '',
  );
  late bool _isolatedMemory = widget.existing?.isolatedMemory ?? true;
  late String? _styleId = widget.existing?.styleId;
  late final List<String> _attachedFiles = List<String>.from(
    widget.existing?.attachedFilePaths ?? const [],
  );
  late final List<String> _authorizedFolders = List<String>.from(
    widget.existing?.authorizedFolderPaths ?? const [],
  );
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _instructionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _addFiles() async {
    try {
      final picked = await FilePicker.pickFiles();
      if (picked.isEmpty) return;
      setState(() {
        for (final file in picked) {
          final path = file.path;
          if (path != null && path.isNotEmpty && !_attachedFiles.contains(path)) {
            _attachedFiles.add(path);
          }
        }
      });
    } catch (_) {}
  }

  Future<void> _addFolder() async {
    try {
      final uri = await FilePicker.pickDirectory();
      if (uri == null) return;
      final path = uri.scheme == 'file' ? uri.toFilePath() : uri.toString();
      if (path.isNotEmpty && !_authorizedFolders.contains(path)) {
        setState(() => _authorizedFolders.add(path));
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() => _saving = true);

    final notifier = ref.read(projectListProvider.notifier);
    Project result;
    if (widget.existing == null) {
      result = await notifier.create(
        name: name,
        customInstructions: _instructionsCtrl.text.trim(),
        isolatedMemory: _isolatedMemory,
        attachedFilePaths: _attachedFiles,
        authorizedFolderPaths: _authorizedFolders,
        styleId: _styleId,
      );
      ref.read(activeProjectIdProvider.notifier).select(result.id);
    } else {
      result = widget.existing!.copyWith(
        name: name,
        customInstructions: _instructionsCtrl.text.trim(),
        isolatedMemory: _isolatedMemory,
        attachedFilePaths: _attachedFiles,
        authorizedFolderPaths: _authorizedFolders,
        styleId: _styleId,
        clearStyleId: _styleId == null,
      );
      await notifier.updateProject(result);
    }
    if (mounted) Navigator.of(context).pop(result);
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    await ref.read(projectListProvider.notifier).delete(existing.id);
    if (mounted) Navigator.of(context).pop(null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final styles = ref.watch(settingsProvider).allStyles;
    final isEditing = widget.existing != null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          key: const Key('project_dialog'),
          constraints: const BoxConstraints(maxWidth: 540, maxHeight: 620),
          decoration: BoxDecoration(
            color: surfaces.canvas,
            borderRadius: BorderRadius.circular(InlineAiTheme.dialogRadius),
            border: Border.all(color: surfaces.hairline),
            boxShadow: [
              BoxShadow(
                color: surfaces.popoverShadow,
                blurRadius: 36,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 14, 14),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.folderKanban,
                      size: 18,
                      color: theme.colorScheme.foreground,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        isEditing ? 'Edit project' : 'New project',
                        style: theme.textTheme.h4.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    ShadIconButton.ghost(
                      width: 28,
                      height: 28,
                      icon: Icon(
                        LucideIcons.x,
                        size: 15,
                        color: theme.colorScheme.mutedForeground,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Container(height: 1, color: surfaces.hairline),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Project name',
                        style: theme.textTheme.small.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ShadInput(
                        key: const Key('project_name_input'),
                        controller: _nameCtrl,
                        autofocus: true,
                        placeholder: const Text('e.g., Research notes, Tax 2026'),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Project instructions',
                        style: theme.textTheme.small.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Rules or context Panda should keep in mind for every chat in this project.',
                        style: theme.textTheme.muted.copyWith(fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      ShadInput(
                        key: const Key('project_instructions_input'),
                        controller: _instructionsCtrl,
                        maxLines: 3,
                        placeholder: const Text(
                          'Optional instructions for this workspace…',
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: surfaces.sidebar,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: surfaces.hairline),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Isolated memory',
                                    style: theme.textTheme.small.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _isolatedMemory
                                        ? 'Stored separately. Memories stay strictly inside this project.'
                                        : 'Shares Panda\'s main memory across conversations.',
                                    style: theme.textTheme.muted.copyWith(
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            ShadSwitch(
                              key: const Key('project_isolated_memory_switch'),
                              value: _isolatedMemory,
                              onChanged: (v) =>
                                  setState(() => _isolatedMemory = v),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Response style',
                        style: theme.textTheme.small.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _styleId == null
                              ? ShadButton(
                                  size: ShadButtonSize.sm,
                                  onPressed: () {},
                                  child: const Text('Default'),
                                )
                              : ShadButton.outline(
                                  size: ShadButtonSize.sm,
                                  onPressed: () =>
                                      setState(() => _styleId = null),
                                  child: const Text('Default'),
                                ),
                          for (final style in styles)
                            _styleId == style.id
                                ? ShadButton(
                                    size: ShadButtonSize.sm,
                                    onPressed: () {},
                                    child: Text(style.name),
                                  )
                                : ShadButton.outline(
                                    size: ShadButtonSize.sm,
                                    onPressed: () =>
                                        setState(() => _styleId = style.id),
                                    child: Text(style.name),
                                  ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Authorized local folders',
                              style: theme.textTheme.small.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          ShadButton.outline(
                            size: ShadButtonSize.sm,
                            leading: const Icon(LucideIcons.folderPlus, size: 13),
                            onPressed: _addFolder,
                            child: const Text('Add folder'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Panda can search, read, and (with confirmation) edit files only inside these folders. Type # in chat to reference them.',
                        style: theme.textTheme.muted.copyWith(fontSize: 11.5),
                      ),
                      if (_authorizedFolders.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        for (final folder in _authorizedFolders)
                          _PathRow(
                            icon: LucideIcons.folder,
                            label: p.basename(folder),
                            subtitle: folder,
                            onRemove: () => setState(
                              () => _authorizedFolders.remove(folder),
                            ),
                          ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Attached files',
                              style: theme.textTheme.small.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          ShadButton.outline(
                            size: ShadButtonSize.sm,
                            leading: const Icon(LucideIcons.paperclip, size: 13),
                            onPressed: _addFiles,
                            child: const Text('Add file'),
                          ),
                        ],
                      ),
                      if (_attachedFiles.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        for (final file in _attachedFiles)
                          _PathRow(
                            icon: LucideIcons.fileText,
                            label: p.basename(file),
                            subtitle: file,
                            onRemove: () =>
                                setState(() => _attachedFiles.remove(file)),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              Container(height: 1, color: surfaces.hairline),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 14),
                child: Row(
                  children: [
                    if (isEditing)
                      ShadButton.ghost(
                        size: ShadButtonSize.sm,
                        onPressed: _delete,
                        child: Text(
                          'Delete project',
                          style: TextStyle(color: theme.colorScheme.destructive),
                        ),
                      ),
                    const Spacer(),
                    ShadButton.ghost(
                      size: ShadButtonSize.sm,
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    ShadButton(
                      key: const Key('project_save_button'),
                      size: ShadButtonSize.sm,
                      enabled: _nameCtrl.text.trim().isNotEmpty && !_saving,
                      onPressed: _save,
                      child: Text(isEditing ? 'Save changes' : 'Create project'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PathRow extends StatelessWidget {
  const _PathRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onRemove,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: surfaces.sidebar,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: surfaces.hairline),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.mutedForeground),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.small.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.muted.copyWith(fontSize: 10.5),
                ),
              ],
            ),
          ),
          ShadIconButton.ghost(
            width: 24,
            height: 24,
            icon: Icon(
              LucideIcons.x,
              size: 12.5,
              color: theme.colorScheme.mutedForeground,
            ),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
