import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../theme.dart';

/// Declarative entry inside a native macOS-inspired [showPandaContextMenu].
class PandaMenuEntry {
  const PandaMenuEntry.item({
    required String this.label,
    required VoidCallback this.onTap,
    this.icon,
    this.trailing,
    this.destructive = false,
  }) : isDivider = false,
       sectionHeader = null;

  const PandaMenuEntry.divider()
    : isDivider = true,
      sectionHeader = null,
      label = null,
      onTap = null,
      icon = null,
      trailing = null,
      destructive = false;

  const PandaMenuEntry.header(String this.sectionHeader)
    : isDivider = false,
      label = null,
      onTap = null,
      icon = null,
      trailing = null,
      destructive = false;

  final bool isDivider;
  final String? sectionHeader;
  final String? label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Widget? trailing;
  final bool destructive;
}

/// Shows a crisp, left-aligned native macOS-style context menu at [globalPosition]
/// (e.g., from a right-click `onSecondaryTapDown` or trailing `⋯` icon button).
Future<void> showPandaContextMenu({
  required BuildContext context,
  required Offset globalPosition,
  required List<PandaMenuEntry> entries,
  double width = 208,
}) {
  final overlayBox = Overlay.of(context).context.findRenderObject() as RenderBox;
  final size = overlayBox.size;

  // Estimate height so the menu flips cleanly near bottom edges.
  var estimatedHeight = 12.0;
  for (final e in entries) {
    if (e.isDivider) {
      estimatedHeight += 9.0;
    } else if (e.sectionHeader != null) {
      estimatedHeight += 22.0;
    } else {
      estimatedHeight += 30.0;
    }
  }

  final left = math.max(
    8.0,
    math.min(globalPosition.dx, size.width - width - 8.0),
  );
  final top = math.max(
    8.0,
    math.min(globalPosition.dy, size.height - estimatedHeight - 8.0),
  );

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss menu',
    barrierColor: const Color(0x00000000),
    transitionDuration: const Duration(milliseconds: 110),
    pageBuilder: (dialogCtx, _, _) {
      return Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: width,
            child: _PandaContextMenuSurface(
              entries: entries,
              onClose: () => Navigator.of(dialogCtx).pop(),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          alignment: Alignment.topLeft,
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _PandaContextMenuSurface extends StatelessWidget {
  const _PandaContextMenuSurface({
    required this.entries,
    required this.onClose,
  });

  final List<PandaMenuEntry> entries;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);

    return Container(
      key: const Key('panda_context_menu'),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: surfaces.popover,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: surfaces.hairline),
        boxShadow: [
          BoxShadow(
            color: surfaces.popoverShadow,
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final entry in entries)
            if (entry.isDivider)
              Container(
                height: 1,
                margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                color: surfaces.hairline,
              )
            else if (entry.sectionHeader != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 6, 9, 3),
                child: Text(
                  entry.sectionHeader!,
                  textAlign: TextAlign.left,
                  style: theme.textTheme.muted.copyWith(
                    fontFamily: 'Geist',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.2,
                  ),
                ),
              )
            else
              _PandaMenuRow(
                entry: entry,
                onTap: () {
                  onClose();
                  entry.onTap?.call();
                },
              ),
        ],
      ),
    );
  }
}

class _PandaMenuRow extends StatefulWidget {
  const _PandaMenuRow({required this.entry, required this.onTap});

  final PandaMenuEntry entry;
  final VoidCallback onTap;

  @override
  State<_PandaMenuRow> createState() => _PandaMenuRowState();
}

class _PandaMenuRowState extends State<_PandaMenuRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final destructive = widget.entry.destructive;
    final fg = destructive
        ? theme.colorScheme.destructive
        : theme.colorScheme.foreground;
    final hoverBg = destructive
        ? theme.colorScheme.destructive.withValues(alpha: 0.12)
        : surfaces.hoverFill;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: _hovered ? hoverBg : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (widget.entry.icon != null) ...[
                Icon(
                  widget.entry.icon,
                  size: 13.5,
                  color: destructive
                      ? theme.colorScheme.destructive
                      : theme.colorScheme.mutedForeground,
                ),
                const SizedBox(width: 9),
              ],
              Expanded(
                child: Text(
                  widget.entry.label ?? '',
                  textAlign: TextAlign.left,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.small.copyWith(
                    fontFamily: 'Geist',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w400,
                    color: fg,
                  ),
                ),
              ),
              if (widget.entry.trailing != null) ...[
                const SizedBox(width: 8),
                widget.entry.trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
