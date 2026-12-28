import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../app/theme.dart';
import '../../../app/widgets/ai_gradient.dart';
import '../../../app/widgets/panda_controls.dart';
import '../../../core/models/ai_model.dart';
import '../../../core/models/model_catalog.dart';
import '../../models/model_providers.dart';
import '../../settings/settings_dialog.dart';
import '../../settings/settings_providers.dart';

/// Redesigned pill model selector inspired by Screenshot 4:
/// - `AutoModeIcon` + `Auto ▾` by default
/// - Cleanly anchored directly to the button (no weird horizontal shift)
/// - Icons per model, subtle selected highlight, clear Installed vs Available split
class ModelSelector extends ConsumerStatefulWidget {
  const ModelSelector({super.key, this.preferBelow = false});

  final bool preferBelow;

  @override
  ConsumerState<ModelSelector> createState() => _ModelSelectorState();
}

class _ModelSelectorState extends ConsumerState<ModelSelector> {
  final ShadPopoverController _controller = ShadPopoverController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  IconData _iconFor(AiModel model) {
    return switch (model.role) {
      ModelRole.router => LucideIcons.route,
      ModelRole.fast => LucideIcons.zap,
      ModelRole.capable => LucideIcons.brain,
      ModelRole.speech => LucideIcons.mic,
    };
  }

  String _currentLabel(ModelSelection selection) {
    return switch (selection) {
      AutoModelSelection() => 'Auto',
      ManualModelSelection(:final modelId) =>
        ModelCatalog.findById(modelId)?.displayName ?? 'Auto',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final selection = ref.watch(modelSelectionProvider);
    final downloads = ref.watch(modelDownloadsProvider);
    final recommendation = ref.watch(modelRecommendationProvider);
    final settings = ref.watch(settingsProvider);

    final installed = ModelCatalog.chatModels
        .where((m) => downloads.isInstalled(m.id))
        .toList();
    final available = ModelCatalog.chatModels
        .where((m) => !downloads.isInstalled(m.id))
        .toList();

    final isAuto = selection is AutoModelSelection;
    final selectedManual = selection is ManualModelSelection
        ? ModelCatalog.findById(selection.modelId)
        : null;

    final anchor = widget.preferBelow
        ? const ShadAnchor(
            childAlignment: Alignment.topRight,
            overlayAlignment: Alignment.bottomRight,
            offset: Offset(0, 8),
          )
        : const ShadAnchor(
            childAlignment: Alignment.bottomRight,
            overlayAlignment: Alignment.topRight,
            offset: Offset(0, -8),
          );

    return ShadPopover(
      controller: _controller,
      anchor: anchor,
      padding: const EdgeInsets.all(6),
      reverseDuration: InlineAiTheme.menuReverseDuration,
      effects: const [
        FadeEffect(
          duration: InlineAiTheme.menuDuration,
          curve: Curves.easeOutCubic,
        ),
        ScaleEffect(
          begin: Offset(0.96, 0.96),
          end: Offset(1, 1),
          duration: InlineAiTheme.menuDuration,
          curve: Curves.easeOutCubic,
        ),
      ],
      decoration: ShadDecoration(
        color: surfaces.popover,
        border: ShadBorder.all(
          color: surfaces.hairline,
          radius: BorderRadius.circular(InlineAiTheme.popoverRadius),
        ),
        shadows: [
          BoxShadow(
            color: surfaces.popoverShadow,
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      popover: (popoverContext) {
        return ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 272, maxWidth: 296),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
                child: Text(
                  'Intelligence',
                  style: theme.textTheme.muted.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              _SelectorRow(
                leading: AutoModeIcon(
                  size: 16,
                  animate: !settings.reducedMotion,
                ),
                title: 'Auto',
                subtitle: 'Fast or deep, chosen for you',
                selected: isAuto,
                onTap: () {
                  ref.read(modelSelectionProvider.notifier).selectAuto();
                  _controller.hide();
                },
              ),
              if (installed.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 3),
                  child: Text(
                    'Installed',
                    style: theme.textTheme.muted.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                for (final model in installed)
                  _SelectorRow(
                    leading: Icon(
                      _iconFor(model),
                      size: 15,
                      color: theme.colorScheme.foreground,
                    ),
                    title: model.displayName,
                    trailingLabel: recommendation?.capableModel.id == model.id
                        ? 'Deep'
                        : 'Fast',
                    selected:
                        selection is ManualModelSelection &&
                        selection.modelId == model.id,
                    onTap: () {
                      ref
                          .read(modelSelectionProvider.notifier)
                          .selectModel(model.id);
                      _controller.hide();
                    },
                  ),
              ],
              if (available.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 3),
                  child: Text(
                    'Available to download',
                    style: theme.textTheme.muted.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                for (final model in available)
                  _SelectorRow(
                    muted: true,
                    leading: Icon(
                      _iconFor(model),
                      size: 15,
                      color: theme.colorScheme.mutedForeground,
                    ),
                    title: model.displayName,
                    trailingLabel: model.formattedSize,
                    trailingIcon: LucideIcons.download,
                    selected:
                        selection is ManualModelSelection &&
                        selection.modelId == model.id,
                    onTap: () {
                      ref
                          .read(modelSelectionProvider.notifier)
                          .selectModel(model.id);
                      _controller.hide();
                      if (!downloads.isInstalled(model.id)) {
                        ref
                            .read(modelDownloadsProvider.notifier)
                            .downloadModel(model);
                      }
                    },
                  ),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Container(height: 1, color: surfaces.hairline),
              ),
              _FooterLinkRow(
                label: 'Manage models',
                onTap: () {
                  _controller.hide();
                  showSettingsDialog(
                    context,
                    initialSection: SettingsSection.models,
                  );
                },
              ),
            ],
          ),
        );
      },
      child: PandaToolbarButton(
        key: const Key('model_selector_button'),
        semanticLabel: 'Select AI model, current: ${_currentLabel(selection)}',
        leading: isAuto
            ? AutoModeIcon(size: 14, animate: !settings.reducedMotion)
            : (selectedManual != null
                ? Icon(
                    _iconFor(selectedManual),
                    size: 13.5,
                    color: theme.colorScheme.foreground,
                  )
                : null),
        label: _currentLabel(selection),
        trailing: Icon(
          LucideIcons.chevronDown,
          size: 13,
          color: theme.colorScheme.mutedForeground,
        ),
        onPressed: _controller.toggle,
      ),
    );
  }
}

class _SelectorRow extends StatefulWidget {
  const _SelectorRow({
    required this.leading,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.trailingLabel,
    this.trailingIcon,
    this.muted = false,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final String? trailingLabel;
  final IconData? trailingIcon;
  final bool selected;
  final bool muted;
  final VoidCallback onTap;

  @override
  State<_SelectorRow> createState() => _SelectorRowState();
}

class _SelectorRowState extends State<_SelectorRow> {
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
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: widget.selected
                ? surfaces.selectedFill
                : (_hovered ? surfaces.hoverFill : null),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            children: [
              SizedBox(width: 20, child: Center(child: widget.leading)),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: theme.textTheme.small.copyWith(
                        fontSize: 13.5,
                        fontWeight: widget.selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: widget.muted
                            ? theme.colorScheme.mutedForeground
                            : theme.colorScheme.foreground,
                      ),
                    ),
                    if (widget.subtitle != null)
                      Text(
                        widget.subtitle!,
                        style: theme.textTheme.muted.copyWith(fontSize: 11.5),
                      ),
                  ],
                ),
              ),
              if (widget.trailingLabel != null) ...[
                const SizedBox(width: 6),
                Text(
                  widget.trailingLabel!,
                  style: theme.textTheme.muted.copyWith(fontSize: 11.5),
                ),
              ],
              if (widget.trailingIcon != null) ...[
                const SizedBox(width: 5),
                Icon(
                  widget.trailingIcon,
                  size: 13,
                  color: theme.colorScheme.mutedForeground,
                ),
              ],
              if (widget.selected) ...[
                const SizedBox(width: 6),
                Icon(
                  LucideIcons.check,
                  size: 14,
                  color: theme.colorScheme.foreground,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FooterLinkRow extends StatefulWidget {
  const _FooterLinkRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_FooterLinkRow> createState() => _FooterLinkRowState();
}

class _FooterLinkRowState extends State<_FooterLinkRow> {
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
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: _hovered ? surfaces.hoverFill : null,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  style: theme.textTheme.small.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 15,
                color: theme.colorScheme.mutedForeground,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
