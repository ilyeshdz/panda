import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../app/theme.dart';
import '../../app/widgets/ai_gradient.dart';
import '../../core/config/app_channel.dart';
import '../../core/memory/memory_providers.dart';
import '../../core/models/ai_model.dart';
import '../../core/models/model_catalog.dart';
import '../conversations/conversation_providers.dart';
import '../models/model_providers.dart';
import '../projects/project_dialog.dart';
import '../projects/project_providers.dart';
import 'about_pane.dart';
import 'settings_providers.dart';
import 'style_model.dart';

enum SettingsSection {
  general('General', LucideIcons.settings),
  appearance('Appearance', LucideIcons.palette),
  accessibility('Accessibility', LucideIcons.accessibility),
  personalization('Personalization', LucideIcons.userRound),
  models('Models', LucideIcons.layers),
  tools('Tools & Skills', LucideIcons.wrench),
  storage('Downloads & Storage', LucideIcons.hardDrive),
  privacy('Privacy', LucideIcons.shieldCheck),
  advanced('Advanced', LucideIcons.slidersHorizontal),
  about('About', LucideIcons.info);

  const SettingsSection(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Opens Panda's Settings window quickly (140ms) with a subtle frosted blur
/// so the underlying conversation remains faintly perceptible.
Future<void> showSettingsDialog(
  BuildContext context, {
  SettingsSection initialSection = SettingsSection.general,
}) {
  final reducedMotion = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close Settings',
    barrierColor: const Color(0x1E000000),
    transitionDuration: reducedMotion
        ? Duration.zero
        : InlineAiTheme.dialogDuration,
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      return SettingsDialog(initialSection: initialSection);
    },
    transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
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

class SettingsDialog extends ConsumerStatefulWidget {
  const SettingsDialog({
    super.key,
    this.initialSection = SettingsSection.general,
  });

  final SettingsSection initialSection;

  @override
  ConsumerState<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends ConsumerState<SettingsDialog> {
  late SettingsSection _section = widget.initialSection;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          key: const Key('settings_dialog'),
          constraints: const BoxConstraints(maxWidth: 850, maxHeight: 620),
          decoration: BoxDecoration(
            color: surfaces.canvas,
            borderRadius: BorderRadius.circular(InlineAiTheme.dialogRadius),
            border: Border.all(color: surfaces.hairline),
            boxShadow: [
              BoxShadow(
                color: surfaces.popoverShadow,
                blurRadius: 42,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              // Left category rail
              Container(
                width: 224,
                color: surfaces.sidebar,
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        button: true,
                        label: 'Close settings',
                        child: ShadIconButton.ghost(
                          key: const Key('settings_close_button'),
                          width: 30,
                          height: 30,
                          icon: Icon(
                            LucideIcons.x,
                            size: 16,
                            color: theme.colorScheme.mutedForeground,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final section in SettingsSection.values)
                            _SidebarCategoryTile(
                              key: Key('settings_tab_${section.name}'),
                              section: section,
                              selected: _section == section,
                              onTap: () => setState(() => _section = section),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, color: surfaces.hairline),
              // Right content pane
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 20, 28, 12),
                      child: Text(
                        _section.label,
                        style: theme.textTheme.h3.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 20,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    Container(height: 1, color: surfaces.hairline),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(28, 20, 28, 28),
                        child: switch (_section) {
                          SettingsSection.general => const _GeneralPane(),
                          SettingsSection.appearance => const _AppearancePane(),
                          SettingsSection.accessibility =>
                            const _AccessibilityPane(),
                          SettingsSection.personalization =>
                            const _PersonalizationPane(),
                          SettingsSection.models => const _ModelsPane(),
                          SettingsSection.tools => const _ToolsAndSkillsPane(),
                          SettingsSection.storage => const _StoragePane(),
                          SettingsSection.privacy => const _PrivacyPane(),
                          SettingsSection.advanced => const _AdvancedPane(),
                          SettingsSection.about => const AboutPane(),
                        },
                      ),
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

class _SidebarCategoryTile extends StatefulWidget {
  const _SidebarCategoryTile({
    super.key,
    required this.section,
    required this.selected,
    required this.onTap,
  });

  final SettingsSection section;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_SidebarCategoryTile> createState() => _SidebarCategoryTileState();
}

class _SidebarCategoryTileState extends State<_SidebarCategoryTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.section.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 110),
            margin: const EdgeInsets.only(bottom: 2),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7.5),
            decoration: BoxDecoration(
              color: widget.selected
                  ? surfaces.selectedFill
                  : (_hovered ? surfaces.hoverFill : null),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  widget.section.icon,
                  size: 15.5,
                  color: widget.selected
                      ? theme.colorScheme.foreground
                      : theme.colorScheme.mutedForeground,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.section.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.small.copyWith(
                      fontWeight: widget.selected
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: widget.selected
                          ? theme.colorScheme.foreground
                          : theme.colorScheme.foreground.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingToggleRow extends StatelessWidget {
  const _SettingToggleRow({
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: surfaces.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.small.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: theme.textTheme.muted.copyWith(fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Semantics(
            label: title,
            toggled: value,
            child: ShadSwitch(value: value, onChanged: onChanged),
          ),
        ],
      ),
    );
  }
}

class _GeneralPane extends ConsumerWidget {
  const _GeneralPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final projects = ref
        .watch(projectListProvider)
        .where((p) => !p.archived)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingToggleRow(
          title: 'Download models automatically',
          description:
              'When you send a message, panda automatically downloads the model it needs.',
          value: settings.autoDownloadModels,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(autoDownloadModels: v)),
        ),
        _SettingToggleRow(
          title: 'Press Enter to send',
          description:
              'Send messages with Return. Use Shift + Return to start a new line.',
          value: settings.enterToSend,
          onChanged: (v) => notifier.update((s) => s.copyWith(enterToSend: v)),
        ),
        _SettingToggleRow(
          title: 'Show technical details',
          description:
              'Display model context sizes, licenses, and hardware metrics.',
          value: settings.showTechnicalDetails,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(showTechnicalDetails: v)),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaces.sidebar,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: surfaces.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Default project',
                          style: theme.textTheme.small.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Automatically open panda inside a specific workspace on launch.',
                          style: theme.textTheme.muted.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  ShadButton.outline(
                    size: ShadButtonSize.sm,
                    leading: const Icon(LucideIcons.folderPlus, size: 13),
                    onPressed: () => showProjectDialog(context),
                    child: const Text('New'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  settings.defaultProjectId == null
                      ? ShadButton(
                          key: const Key('default_project_none'),
                          size: ShadButtonSize.sm,
                          onPressed: () {},
                          child: const Text('All chats'),
                        )
                      : ShadButton.outline(
                          key: const Key('default_project_none'),
                          size: ShadButtonSize.sm,
                          onPressed: () {
                            notifier.update(
                              (s) => s.copyWith(clearDefaultProjectId: true),
                            );
                            ref
                                .read(activeProjectIdProvider.notifier)
                                .select(null);
                          },
                          child: const Text('All chats'),
                        ),
                  for (final project in projects)
                    settings.defaultProjectId == project.id
                        ? ShadButton(
                            key: Key('default_project_${project.id}'),
                            size: ShadButtonSize.sm,
                            leading: Icon(
                              project.isolatedMemory
                                  ? LucideIcons.folderLock
                                  : LucideIcons.folder,
                              size: 13,
                            ),
                            onPressed: () {},
                            child: Text(project.name),
                          )
                        : ShadButton.outline(
                            key: Key('default_project_${project.id}'),
                            size: ShadButtonSize.sm,
                            leading: Icon(
                              project.isolatedMemory
                                  ? LucideIcons.folderLock
                                  : LucideIcons.folder,
                              size: 13,
                            ),
                            onPressed: () {
                              notifier.update(
                                (s) => s.copyWith(defaultProjectId: project.id),
                              );
                              ref
                                  .read(activeProjectIdProvider.notifier)
                                  .select(project.id);
                            },
                            child: Text(project.name),
                          ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AppearancePane extends ConsumerWidget {
  const _AppearancePane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ShadTheme.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Theme',
          style: theme.textTheme.small.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ThemeOptionCard(
                key: const Key('theme_option_system'),
                label: 'System',
                icon: LucideIcons.monitor,
                selected: settings.themeMode == ThemeMode.system,
                onTap: () => notifier.setThemeMode(ThemeMode.system),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ThemeOptionCard(
                key: const Key('theme_option_light'),
                label: 'Light',
                icon: LucideIcons.sun,
                selected: settings.themeMode == ThemeMode.light,
                onTap: () => notifier.setThemeMode(ThemeMode.light),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ThemeOptionCard(
                key: const Key('theme_option_dark'),
                label: 'Dark',
                icon: LucideIcons.moon,
                selected: settings.themeMode == ThemeMode.dark,
                onTap: () => notifier.setThemeMode(ThemeMode.dark),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _SettingToggleRow(
          title: 'Ambient glow on home screen',
          description:
              'Show the flowing multicolor aura behind Panda on the home screen.',
          value: settings.showAmbientGlow,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(showAmbientGlow: v)),
        ),
        _SettingToggleRow(
          title: 'Reduce motion',
          description:
              'Disable flowing gradients, shimmer sweeps, and streaming pacing.',
          value: settings.reducedMotion,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(reducedMotion: v)),
        ),
      ],
    );
  }
}

class _AccessibilityPane extends ConsumerWidget {
  const _AccessibilityPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Interface scale (Cmd+ / Cmd- / Cmd+0)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaces.sidebar,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: surfaces.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Interface size',
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${(settings.uiScale * 100).round()}%',
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Use ⌘+ / ⌘- to adjust or ⌘0 to reset at any time.',
                style: theme.textTheme.muted.copyWith(fontSize: 12),
              ),
              const SizedBox(height: 10),
              ShadSlider(
                initialValue: settings.uiScale,
                min: 0.85,
                max: 1.40,
                divisions: 11,
                onChanged: (v) =>
                    notifier.update((s) => s.copyWith(uiScale: v)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Independent conversation text size
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaces.sidebar,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: surfaces.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Conversation text size',
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${(settings.chatFontScale * 100).round()}%',
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Adjust message readability independently of sidebars and menus.',
                style: theme.textTheme.muted.copyWith(fontSize: 12),
              ),
              const SizedBox(height: 10),
              ShadSlider(
                initialValue: settings.chatFontScale,
                min: 0.85,
                max: 1.50,
                divisions: 13,
                onChanged: (v) =>
                    notifier.update((s) => s.copyWith(chatFontScale: v)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SettingToggleRow(
          title: 'High contrast',
          description:
              'Increase border visibility and text contrast across light and dark modes.',
          value: settings.highContrast,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(highContrast: v)),
        ),
        _SettingToggleRow(
          title: 'Always show keyboard focus outlines',
          description:
              'Keep clear focus rings visible when navigating controls with Tab.',
          value: settings.alwaysShowFocusRings,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(alwaysShowFocusRings: v)),
        ),
        _SettingToggleRow(
          title: 'Reduce animations',
          description:
              'Minimize motion and switch streaming to instant chunk updates.',
          value: settings.reducedMotion,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(reducedMotion: v)),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: ShadButton.outline(
            size: ShadButtonSize.sm,
            onPressed: () => notifier.update(
              (s) => s.copyWith(
                uiScale: 1.0,
                chatFontScale: 1.0,
                highContrast: false,
                alwaysShowFocusRings: false,
              ),
            ),
            child: const Text('Reset accessibility defaults'),
          ),
        ),
      ],
    );
  }
}

class _PersonalizationPane extends ConsumerStatefulWidget {
  const _PersonalizationPane();

  @override
  ConsumerState<_PersonalizationPane> createState() =>
      _PersonalizationPaneState();
}

class _PersonalizationPaneState extends ConsumerState<_PersonalizationPane> {
  late final TextEditingController _userNameCtrl = TextEditingController(
    text: ref.read(settingsProvider).userName,
  );
  late final TextEditingController _assistantNameCtrl = TextEditingController(
    text: ref.read(settingsProvider).assistantName,
  );
  late final TextEditingController _instructionsCtrl = TextEditingController(
    text: ref.read(settingsProvider).customInstructions,
  );
  final TextEditingController _newMemoryCtrl = TextEditingController();
  String _newMemoryCategory = 'preference';
  bool _addingStyle = false;
  final TextEditingController _styleNameCtrl = TextEditingController();
  final TextEditingController _styleGuidanceCtrl = TextEditingController();
  String _styleTone = 'warm';
  String _styleLength = 'medium';
  String _styleDetail = 'balanced';

  @override
  void dispose() {
    _userNameCtrl.dispose();
    _assistantNameCtrl.dispose();
    _instructionsCtrl.dispose();
    _newMemoryCtrl.dispose();
    _styleNameCtrl.dispose();
    _styleGuidanceCtrl.dispose();
    super.dispose();
  }

  void _saveCustomStyle() {
    final name = _styleNameCtrl.text.trim();
    if (name.isEmpty) return;
    final id = 'custom_${DateTime.now().millisecondsSinceEpoch}';
    final created = AiStyle(
      id: id,
      name: name,
      description: 'Custom style · $_styleTone, $_styleLength',
      tone: _styleTone,
      length: _styleLength,
      detailLevel: _styleDetail,
      instructions: _styleGuidanceCtrl.text.trim(),
    );
    ref.read(settingsProvider.notifier).update(
      (s) => s.copyWith(
        customStyles: [...s.customStyles, created],
        activeStyleId: id,
      ),
    );
    _styleNameCtrl.clear();
    _styleGuidanceCtrl.clear();
    setState(() => _addingStyle = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final memories = ref.watch(memoryProvider);
    final memoryNotifier = ref.read(memoryProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your name',
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ShadInput(
                    controller: _userNameCtrl,
                    placeholder: const Text('Optional'),
                    onChanged: (v) =>
                        notifier.update((s) => s.copyWith(userName: v)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Assistant name',
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ShadInput(
                    controller: _assistantNameCtrl,
                    placeholder: const Text('Panda'),
                    onChanged: (v) =>
                        notifier.update((s) => s.copyWith(assistantName: v)),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Writing style',
                style: theme.textTheme.small.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            ShadButton.outline(
              key: const Key('add_custom_style_button'),
              size: ShadButtonSize.sm,
              leading: const Icon(LucideIcons.plus, size: 13),
              onPressed: () => setState(() => _addingStyle = !_addingStyle),
              child: const Text('New style'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final style in settings.allStyles)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  settings.activeStyleId == style.id
                      ? ShadButton(
                          size: ShadButtonSize.sm,
                          onPressed: () {},
                          child: Text(style.name),
                        )
                      : ShadButton.outline(
                          size: ShadButtonSize.sm,
                          onPressed: () => notifier.update(
                            (s) => s.copyWith(activeStyleId: style.id),
                          ),
                          child: Text(style.name),
                        ),
                  if (!style.isBuiltIn)
                    ShadIconButton.ghost(
                      width: 24,
                      height: 24,
                      icon: Icon(
                        LucideIcons.x,
                        size: 12,
                        color: theme.colorScheme.mutedForeground,
                      ),
                      onPressed: () => notifier.update(
                        (s) => s.copyWith(
                          customStyles: s.customStyles
                              .where((c) => c.id != style.id)
                              .toList(),
                          activeStyleId: s.activeStyleId == style.id
                              ? 'balanced'
                              : s.activeStyleId,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
        if (_addingStyle) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surfaces.sidebar,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: surfaces.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ShadInput(
                  key: const Key('custom_style_name_input'),
                  controller: _styleNameCtrl,
                  placeholder: const Text('Style name (e.g., Study tutor)'),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final t in const ['warm', 'direct', 'neutral', 'professional', 'playful'])
                      GestureDetector(
                        onTap: () => setState(() => _styleTone = t),
                        child: _styleTone == t
                            ? ShadBadge(child: Text(t))
                            : ShadBadge.outline(child: Text(t)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final l in const ['short', 'medium', 'long'])
                      GestureDetector(
                        onTap: () => setState(() => _styleLength = l),
                        child: _styleLength == l
                            ? ShadBadge(child: Text('Length: $l'))
                            : ShadBadge.outline(child: Text('Length: $l')),
                      ),
                    for (final d in const ['concise', 'balanced', 'detailed'])
                      GestureDetector(
                        onTap: () => setState(() => _styleDetail = d),
                        child: _styleDetail == d
                            ? ShadBadge(child: Text('Detail: $d'))
                            : ShadBadge.outline(child: Text('Detail: $d')),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ShadInput(
                  controller: _styleGuidanceCtrl,
                  placeholder: const Text(
                    'Optional guidance (e.g., Use analogies and short bullet points)',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ShadButton.ghost(
                      size: ShadButtonSize.sm,
                      onPressed: () => setState(() => _addingStyle = false),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    ShadButton(
                      key: const Key('save_custom_style_button'),
                      size: ShadButtonSize.sm,
                      onPressed: _saveCustomStyle,
                      child: const Text('Save style'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Personality',
          style: theme.textTheme.small.copyWith(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in const [
              ('friendly', 'Friendly'),
              ('direct', 'Direct'),
              ('professional', 'Professional'),
              ('playful', 'Playful'),
            ])
              settings.personality == p.$1
                  ? ShadButton(
                      size: ShadButtonSize.sm,
                      onPressed: () {},
                      child: Text(p.$2),
                    )
                  : ShadButton.outline(
                      size: ShadButtonSize.sm,
                      onPressed: () => notifier.update(
                        (s) => s.copyWith(personality: p.$1),
                      ),
                      child: Text(p.$2),
                    ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tone',
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final t in const ['warm', 'neutral', 'concise'])
                        settings.tone == t
                            ? ShadButton(
                                size: ShadButtonSize.sm,
                                onPressed: () {},
                                child: Text(t[0].toUpperCase() + t.substring(1)),
                              )
                            : ShadButton.outline(
                                size: ShadButtonSize.sm,
                                onPressed: () => notifier.update(
                                  (s) => s.copyWith(tone: t),
                                ),
                                child: Text(t[0].toUpperCase() + t.substring(1)),
                              ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Language',
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final lang in const ['auto', 'English', 'Français'])
                        settings.preferredLanguage == lang
                            ? ShadButton(
                                size: ShadButtonSize.sm,
                                onPressed: () {},
                                child: Text(
                                  lang == 'auto' ? 'Auto' : lang,
                                ),
                              )
                            : ShadButton.outline(
                                size: ShadButtonSize.sm,
                                onPressed: () => notifier.update(
                                  (s) => s.copyWith(preferredLanguage: lang),
                                ),
                                child: Text(
                                  lang == 'auto' ? 'Auto' : lang,
                                ),
                              ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Custom instructions',
          style: theme.textTheme.small.copyWith(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 6),
        ShadInput(
          controller: _instructionsCtrl,
          maxLines: 3,
          placeholder: const Text(
            'Preferences or context Panda should always keep in mind…',
          ),
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(customInstructions: v)),
        ),
        const SizedBox(height: 22),
        // --- Local Persistent Memory ---
        Text(
          'Memory',
          style: theme.textTheme.h4.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        _SettingToggleRow(
          title: 'Use local memory',
          description:
              'Save helpful preferences between conversations strictly on your device.',
          value: settings.memoryEnabled,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(memoryEnabled: v)),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: ShadInput(
                key: const Key('new_memory_input'),
                controller: _newMemoryCtrl,
                placeholder: const Text(
                  'Add a memory (e.g., I prefer short answers in French)',
                ),
              ),
            ),
            const SizedBox(width: 8),
            ShadButton(
              key: const Key('add_memory_button'),
              size: ShadButtonSize.sm,
              onPressed: () async {
                final text = _newMemoryCtrl.text.trim();
                if (text.isEmpty) return;
                await memoryNotifier.add(
                  content: text,
                  category: _newMemoryCategory,
                );
                _newMemoryCtrl.clear();
              },
              child: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            for (final cat in const ['preference', 'profile', 'project', 'fact'])
              _newMemoryCategory == cat
                  ? ShadBadge(child: Text(cat))
                  : GestureDetector(
                      onTap: () => setState(() => _newMemoryCategory = cat),
                      child: ShadBadge.outline(child: Text(cat)),
                    ),
          ],
        ),
        const SizedBox(height: 12),
        if (memories.isEmpty)
          Text(
            'No saved memories yet.',
            style: theme.textTheme.muted.copyWith(fontSize: 12.5),
          )
        else ...[
          for (final item in memories)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: surfaces.hairline)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.content,
                          style: theme.textTheme.small.copyWith(fontSize: 13),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.category} · ${item.source}',
                          style: theme.textTheme.muted.copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  ShadIconButton.ghost(
                    width: 26,
                    height: 26,
                    icon: Icon(
                      LucideIcons.trash2,
                      size: 13.5,
                      color: theme.colorScheme.mutedForeground,
                    ),
                    onPressed: () => memoryNotifier.delete(item.id),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              ShadButton.outline(
                size: ShadButtonSize.sm,
                leading: const Icon(LucideIcons.download, size: 13),
                onPressed: () async {
                  final json = await memoryNotifier.exportJson();
                  await Clipboard.setData(ClipboardData(text: json));
                  if (context.mounted) {
                    ShadToaster.of(context).show(
                      const ShadToast(
                        description: Text('Memory exported to clipboard as JSON'),
                      ),
                    );
                  }
                },
                child: const Text('Export JSON'),
              ),
              const SizedBox(width: 8),
              ShadButton.ghost(
                size: ShadButtonSize.sm,
                onPressed: memoryNotifier.clearAll,
                child: Text(
                  'Clear all',
                  style: TextStyle(color: theme.colorScheme.destructive),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ThemeOptionCard extends StatelessWidget {
  const _ThemeOptionCard({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);

    return Semantics(
      button: true,
      selected: selected,
      label: '$label theme',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            decoration: BoxDecoration(
              color: selected ? surfaces.selectedFill : surfaces.sidebar,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? theme.colorScheme.ring.withValues(alpha: 0.7)
                    : surfaces.hairline,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.foreground),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: theme.textTheme.small.copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModelsPane extends ConsumerStatefulWidget {
  const _ModelsPane();

  @override
  ConsumerState<_ModelsPane> createState() => _ModelsPaneState();
}

class _ModelsPaneState extends ConsumerState<_ModelsPane> {
  bool _showOther = false;

  IconData _iconForModel(AiModel model) {
    return switch (model.role) {
      ModelRole.router => LucideIcons.route,
      ModelRole.fast => LucideIcons.zap,
      ModelRole.capable => LucideIcons.brain,
      ModelRole.speech => LucideIcons.mic,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final settings = ref.watch(settingsProvider);
    final profileAsync = ref.watch(hardwareProfileProvider);
    final recommendation = ref.watch(modelRecommendationProvider);
    final downloads = ref.watch(modelDownloadsProvider);
    final selection = ref.watch(modelSelectionProvider);

    final recommendedIds = recommendation?.modelIds ?? <String>{};
    final otherModels = ModelCatalog.allModels
        .where((m) => !recommendedIds.contains(m.id))
        .toList();

    final hasMissing = recommendation != null &&
        recommendation.allModels.any((m) => !downloads.isInstalled(m.id));
    final batch = downloads.batchProgress;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaces.sidebar,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: surfaces.hairline),
          ),
          child: profileAsync.when(
            data: (profile) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                        'Your computer is ready for local AI',
                        style: theme.textTheme.small.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    ShadBadge.secondary(child: Text(profile.tier.label)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  settings.showTechnicalDetails
                      ? '${profile.friendlySummary} · ${profile.tier.description}'
                      : 'Recommended Qwen3 models support both Thinking mode and built-in tools.',
                  style: theme.textTheme.muted.copyWith(fontSize: 12.5),
                ),
                if (batch != null) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${batch.statusMessage} (Step ${batch.currentStep} of ${batch.totalSteps})',
                          style: theme.textTheme.small.copyWith(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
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
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${ModelDownloadProgress.formatBytes(batch.downloadedBytes)} of ${ModelDownloadProgress.formatBytes(batch.totalBytes)}',
                        style: theme.textTheme.muted.copyWith(fontSize: 11.5),
                      ),
                      ShadButton.ghost(
                        size: ShadButtonSize.sm,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        onPressed: () => ref
                            .read(modelDownloadsProvider.notifier)
                            .cancelAllBatchDownloads(),
                        child: const Text('Cancel'),
                      ),
                    ],
                  ),
                ] else if (hasMissing) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      ShadButton(
                        size: ShadButtonSize.sm,
                        onPressed: () => ref
                            .read(modelDownloadsProvider.notifier)
                            .downloadRecommendedSetup(recommendation),
                        leading: const Icon(LucideIcons.download, size: 14),
                        child: const Text('Install recommended set'),
                      ),
                      const SizedBox(width: 8),
                      ShadButton.outline(
                        size: ShadButtonSize.sm,
                        onPressed: () => ref
                            .read(modelDownloadsProvider.notifier)
                            .downloadQuickStart(recommendation),
                        child: const Text('Quick start'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
            loading: () => const Text('Checking your device…'),
            error: (e, _) => Text('Could not inspect device: $e'),
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selection is AutoModelSelection
                ? surfaces.selectedFill
                : surfaces.canvas,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: surfaces.hairline),
          ),
          child: Row(
            children: [
              AutoModeIcon(size: 18, animate: !settings.reducedMotion),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Auto',
                          style: theme.textTheme.small.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const ShadBadge.secondary(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          child: Text(
                            'Recommended',
                            style: TextStyle(fontSize: 10),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Automatically balances speed and depth for every message.',
                      style: theme.textTheme.muted.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (selection is AutoModelSelection)
                const Icon(LucideIcons.check, size: 16)
              else
                ShadButton.outline(
                  size: ShadButtonSize.sm,
                  onPressed: () =>
                      ref.read(modelSelectionProvider.notifier).selectAuto(),
                  child: const Text('Use Auto'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (recommendation != null) ...[
          Text(
            'Recommended for you',
            style: theme.textTheme.small.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          for (final model in recommendation.allModels) ...[
            _ModelRow(
              model: model,
              icon: _iconForModel(model),
              isInstalled: downloads.isInstalled(model.id),
              progress: downloads.activeDownloads[model.id],
              showTechnical: settings.showTechnicalDetails,
              onDownload: () => ref
                  .read(modelDownloadsProvider.notifier)
                  .downloadModel(model),
              onCancel: () => ref
                  .read(modelDownloadsProvider.notifier)
                  .cancelDownload(model.id),
              onDelete: () =>
                  ref.read(modelDownloadsProvider.notifier).deleteModel(model),
            ),
            const SizedBox(height: 8),
          ],
        ],
        const SizedBox(height: 4),
        ShadButton.ghost(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          onPressed: () => setState(() => _showOther = !_showOther),
          trailing: Icon(
            _showOther ? LucideIcons.chevronUp : LucideIcons.chevronDown,
            size: 15,
          ),
          child: Text(
            'More models',
            style: theme.textTheme.small.copyWith(
              color: theme.colorScheme.mutedForeground,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (_showOther) ...[
          const SizedBox(height: 6),
          for (final model in otherModels) ...[
            _ModelRow(
              model: model,
              icon: _iconForModel(model),
              isInstalled: downloads.isInstalled(model.id),
              progress: downloads.activeDownloads[model.id],
              showTechnical: settings.showTechnicalDetails,
              onDownload: () => ref
                  .read(modelDownloadsProvider.notifier)
                  .downloadModel(model),
              onCancel: () => ref
                  .read(modelDownloadsProvider.notifier)
                  .cancelDownload(model.id),
              onDelete: () =>
                  ref.read(modelDownloadsProvider.notifier).deleteModel(model),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}

class _ModelRow extends StatelessWidget {
  const _ModelRow({
    required this.model,
    required this.icon,
    required this.isInstalled,
    required this.progress,
    required this.showTechnical,
    required this.onDownload,
    required this.onCancel,
    required this.onDelete,
  });

  final AiModel model;
  final IconData icon;
  final bool isInstalled;
  final ModelDownloadProgress? progress;
  final bool showTechnical;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final isDownloading = progress?.isDownloading ?? false;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surfaces.canvas,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: surfaces.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: surfaces.sidebar,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 16,
                  color: isInstalled
                      ? theme.colorScheme.foreground
                      : theme.colorScheme.mutedForeground,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          model.displayName,
                          style: theme.textTheme.small.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (model.supportsReasoning)
                          const ShadBadge.outline(
                            padding: EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            child: Text(
                              'Thinking',
                              style: TextStyle(fontSize: 10),
                            ),
                          ),
                        Text(
                          model.formattedSize,
                          style: theme.textTheme.muted.copyWith(fontSize: 11.5),
                        ),
                        if (showTechnical && model.contextLength > 0)
                          Text(
                            '· ${model.contextLength} ctx · ${model.license}',
                            style: theme.textTheme.muted.copyWith(fontSize: 11),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      model.plainSubtitle,
                      style: theme.textTheme.muted.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (isInstalled)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const ShadBadge.secondary(
                      padding: EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      child: Text('Installed', style: TextStyle(fontSize: 11)),
                    ),
                    const SizedBox(width: 4),
                    Semantics(
                      button: true,
                      label: 'Remove ${model.displayName}',
                      child: ShadIconButton.ghost(
                        width: 28,
                        height: 28,
                        icon: Icon(
                          LucideIcons.trash2,
                          size: 14,
                          color: theme.colorScheme.mutedForeground,
                        ),
                        onPressed: onDelete,
                      ),
                    ),
                  ],
                )
              else if (isDownloading)
                ShadButton.outline(
                  size: ShadButtonSize.sm,
                  onPressed: onCancel,
                  child: const Text('Cancel'),
                )
              else
                ShadButton.outline(
                  size: ShadButtonSize.sm,
                  onPressed: onDownload,
                  leading: const Icon(LucideIcons.download, size: 13),
                  child: const Text('Download'),
                ),
            ],
          ),
          if (isDownloading) ...[
            const SizedBox(height: 10),
            ShadProgress(value: progress!.fraction, minHeight: 5),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  progress!.sizeProgressLabel,
                  style: theme.textTheme.muted.copyWith(fontSize: 11.5),
                ),
                Text(
                  progress!.etaLabel ?? progress!.percentageLabel,
                  style: theme.textTheme.muted.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ] else if (progress?.error != null) ...[
            const SizedBox(height: 6),
            Text(
              progress!.error!,
              style: theme.textTheme.muted.copyWith(
                fontSize: 11.5,
                color: theme.colorScheme.destructive,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ToolsAndSkillsPane extends ConsumerStatefulWidget {
  const _ToolsAndSkillsPane();

  @override
  ConsumerState<_ToolsAndSkillsPane> createState() =>
      _ToolsAndSkillsPaneState();
}

class _ToolsAndSkillsPaneState extends ConsumerState<_ToolsAndSkillsPane> {
  bool _addingSkill = false;
  final _nameCtrl = TextEditingController();
  final _handleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _instrCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _handleCtrl.dispose();
    _descCtrl.dispose();
    _instrCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSkill() async {
    if (_nameCtrl.text.trim().isEmpty || _instrCtrl.text.trim().isEmpty) return;
    await ref.read(skillsProvider.notifier).addCustomSkill(
      name: _nameCtrl.text,
      handle: _handleCtrl.text.isEmpty ? _nameCtrl.text : _handleCtrl.text,
      description: _descCtrl.text,
      instructions: _instrCtrl.text,
    );
    _nameCtrl.clear();
    _handleCtrl.clear();
    _descCtrl.clear();
    _instrCtrl.clear();
    setState(() => _addingSkill = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final skills = ref.watch(skillsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Built-in tools',
          style: theme.textTheme.small.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        _SettingToggleRow(
          title: 'Code execution (Sandboxed)',
          description:
              'Enabled by default. Runs Python, JavaScript, and math safely in an isolated temporary folder.',
          value: settings.enableCodeExecution,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(enableCodeExecution: v)),
        ),
        _SettingToggleRow(
          title: 'Web search',
          description:
              'Search up-to-date answers privately via DuckDuckGo without an account.',
          value: settings.enableWebSearch,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(enableWebSearch: v)),
        ),
        _SettingToggleRow(
          title: 'Web page reader',
          description:
              'Read links pasted into a conversation and summarize their content.',
          value: settings.enableWebFetch,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(enableWebFetch: v)),
        ),
        _SettingToggleRow(
          title: 'File analysis',
          description:
              'Read attached documents, notes, and project folders locally.',
          value: settings.enableFileAnalysis,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(enableFileAnalysis: v)),
        ),
        _SettingToggleRow(
          title: 'Data processing',
          description:
              'Inspect CSV and JSON tables and compute statistics automatically.',
          value: settings.enableDataProcessing,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(enableDataProcessing: v)),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: Text(
                'Skills',
                style: theme.textTheme.small.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ShadButton.outline(
              size: ShadButtonSize.sm,
              leading: const Icon(LucideIcons.plus, size: 13),
              onPressed: () => setState(() => _addingSkill = !_addingSkill),
              child: const Text('Add skill'),
            ),
          ],
        ),
        if (_addingSkill) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surfaces.sidebar,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: surfaces.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ShadInput(
                  controller: _nameCtrl,
                  placeholder: const Text('Skill name (e.g., Meeting notes)'),
                ),
                const SizedBox(height: 8),
                ShadInput(
                  controller: _handleCtrl,
                  placeholder: const Text('Shortcut handle (e.g., meeting)'),
                ),
                const SizedBox(height: 8),
                ShadInput(
                  controller: _descCtrl,
                  placeholder: const Text('Short description'),
                ),
                const SizedBox(height: 8),
                ShadInput(
                  controller: _instrCtrl,
                  placeholder: const Text(
                    'Instructions for the assistant when this skill is used',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ShadButton.ghost(
                      size: ShadButtonSize.sm,
                      onPressed: () => setState(() => _addingSkill = false),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    ShadButton(
                      size: ShadButtonSize.sm,
                      onPressed: _saveSkill,
                      child: const Text('Save skill'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        for (final skill in skills)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: surfaces.hairline)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            skill.name,
                            style: theme.textTheme.small.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '@${skill.handle}',
                            style: theme.textTheme.muted.copyWith(
                              fontSize: 11.5,
                              fontFamily: 'GeistMono',
                            ),
                          ),
                        ],
                      ),
                      Text(
                        skill.description,
                        style: theme.textTheme.muted.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (!skill.isBuiltIn)
                  ShadIconButton.ghost(
                    width: 28,
                    height: 28,
                    icon: const Icon(LucideIcons.trash2, size: 14),
                    onPressed: () => ref
                        .read(skillsProvider.notifier)
                        .deleteCustomSkill(skill.id),
                  ),
                ShadSwitch(
                  value: skill.enabled,
                  onChanged: (v) =>
                      ref.read(skillsProvider.notifier).toggleSkill(skill.id, v),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _StoragePane extends ConsumerWidget {
  const _StoragePane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final downloads = ref.watch(modelDownloadsProvider);
    final installed = ModelCatalog.allModels
        .where((m) => downloads.isInstalled(m.id))
        .toList();

    final used = downloads.totalStorageBytes;
    const budget = 16 * 1024 * 1024 * 1024;
    final ratio = (used / budget).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaces.sidebar,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: surfaces.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Storage used by local models',
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    ModelDownloadProgress.formatBytes(used),
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ShadProgress(value: ratio, minHeight: 7),
              const SizedBox(height: 8),
              Text(
                '${installed.length} model${installed.length == 1 ? '' : 's'} stored locally on this device.',
                style: theme.textTheme.muted.copyWith(fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Downloaded models',
          style: theme.textTheme.small.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        if (installed.isEmpty)
          Text(
            'No models downloaded yet. Send a message or open Models to install one.',
            style: theme.textTheme.muted.copyWith(fontSize: 12.5),
          )
        else
          for (final model in installed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: surfaces.hairline)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          model.displayName,
                          style: theme.textTheme.small.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          '${model.role.label} · ${model.formattedSize}',
                          style: theme.textTheme.muted.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  ShadButton.outline(
                    size: ShadButtonSize.sm,
                    onPressed: () => ref
                        .read(modelDownloadsProvider.notifier)
                        .deleteModel(model),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

class _PrivacyPane extends ConsumerWidget {
  const _PrivacyPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaces.sidebar,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: surfaces.hairline),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(LucideIcons.lock, size: 17),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Conversations, memories, attachments, and voice recordings stay on your device. No account or telemetry is required.',
                  style: theme.textTheme.small.copyWith(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SettingToggleRow(
          title: 'Ask before accessing unattached files',
          description:
              'Prompt for permission before reading local folders or files you didn\'t attach directly.',
          value: settings.confirmSensitiveActions,
          onChanged: (v) =>
              notifier.update((s) => s.copyWith(confirmSensitiveActions: v)),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Delete all conversations',
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    'Permanently remove all saved chat history from this device.',
                    style: theme.textTheme.muted.copyWith(fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ShadButton.destructive(
              size: ShadButtonSize.sm,
              onPressed: () async {
                await ref.read(conversationListProvider.notifier).clearAll();
                if (context.mounted) {
                  ShadToaster.of(context).show(
                    const ShadToast(description: Text('All chats cleared')),
                  );
                }
              },
              child: const Text('Clear all'),
            ),
          ],
        ),
      ],
    );
  }
}

class _AdvancedPane extends ConsumerWidget {
  const _AdvancedPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ShadTheme.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Response style',
          style: theme.textTheme.small.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final style in const ['precise', 'balanced', 'creative']) ...[
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: style == 'creative' ? 0 : 8),
                  child: settings.responseStyle == style
                      ? ShadButton(
                          size: ShadButtonSize.sm,
                          onPressed: () {},
                          child: Text(
                            style[0].toUpperCase() + style.substring(1),
                          ),
                        )
                      : ShadButton.outline(
                          size: ShadButtonSize.sm,
                          onPressed: () => notifier.update(
                            (s) => s.copyWith(responseStyle: style),
                          ),
                          child: Text(
                            style[0].toUpperCase() + style.substring(1),
                          ),
                        ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 22),
        Text(
          'Context length',
          style: theme.textTheme.small.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          'Leave on Automatic unless you need longer documents in memory.',
          style: theme.textTheme.muted.copyWith(fontSize: 12),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in const [
              (0, 'Automatic'),
              (2048, '2K'),
              (4096, '4K'),
              (8192, '8K'),
            ])
              settings.contextLengthOverride == option.$1
                  ? ShadButton(
                      size: ShadButtonSize.sm,
                      onPressed: () {},
                      child: Text(option.$2),
                    )
                  : ShadButton.outline(
                      size: ShadButtonSize.sm,
                      onPressed: () => notifier.update(
                        (s) => s.copyWith(contextLengthOverride: option.$1),
                      ),
                      child: Text(option.$2),
                    ),
          ],
        ),
        if (AppChannel.current.isCanary) ...[
          const SizedBox(height: 26),
          Row(
            children: [
              Text(
                'Experimental',
                style: theme.textTheme.small.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              const ShadBadge.outline(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                child: Text('Canary only', style: TextStyle(fontSize: 10)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Early features available only in Panda Canary. Behavior may change or be less reliable.',
            style: theme.textTheme.muted.copyWith(fontSize: 12),
          ),
          const SizedBox(height: 6),
          _SettingToggleRow(
            title: 'Semantic memory ranking',
            description:
                'Blend local embedding similarity with keyword matching when recalling memories. May add slight latency.',
            value: settings.experimental.semanticMemorySearch,
            onChanged: (v) => notifier.update(
              (s) => s.copyWith(
                experimental: s.experimental.copyWith(semanticMemorySearch: v),
              ),
            ),
          ),
          _SettingToggleRow(
            title: 'Multi-step tool planner',
            description:
                'Allow deeper sequential tool planning on complex tasks. Uses more generation rounds.',
            value: settings.experimental.multiStepToolPlanner,
            onChanged: (v) => notifier.update(
              (s) => s.copyWith(
                experimental: s.experimental.copyWith(multiStepToolPlanner: v),
              ),
            ),
          ),
          _SettingToggleRow(
            title: 'Q4 KV cache compression',
            description:
                'Halve context memory footprint on 8 GB Macs. May slightly reduce accuracy on long chats.',
            value: settings.experimental.q4KvCache,
            onChanged: (v) => notifier.update(
              (s) => s.copyWith(
                experimental: s.experimental.copyWith(q4KvCache: v),
              ),
            ),
          ),
          _SettingToggleRow(
            title: 'Inline file diff preview',
            description:
                'Show before/after previews when editing files inside authorized project folders.',
            value: settings.experimental.inlineFileDiffPreview,
            onChanged: (v) => notifier.update(
              (s) => s.copyWith(
                experimental: s.experimental.copyWith(inlineFileDiffPreview: v),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
