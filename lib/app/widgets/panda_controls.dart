import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../theme.dart';
import 'ai_gradient.dart';

/// Unified interactive button modeled directly on Panda's `Tools` button design
/// so `+`, `Tools`, `Thinking`, `Auto`/model selector, `Mic`, and sidebar
/// icon actions share identical geometry, hover transitions, active tint, focus
/// ring, and accessibility semantics.
class PandaToolbarButton extends StatefulWidget {
  const PandaToolbarButton({
    super.key,
    this.icon,
    this.leading,
    this.label,
    this.trailing,
    this.onPressed,
    this.selected = false,
    this.enabled = true,
    this.accentActive = false,
    this.semanticLabel,
    this.height = 32,
    this.horizontalPadding,
    this.borderRadius = 10,
    this.isActiveBorder = false,
  });

  final IconData? icon;
  final Widget? leading;
  final String? label;
  final Widget? trailing;
  final VoidCallback? onPressed;
  final bool selected;
  final bool enabled;
  final bool accentActive;
  final String? semanticLabel;
  final double height;
  final double? horizontalPadding;
  final double borderRadius;
  final bool isActiveBorder;

  @override
  State<PandaToolbarButton> createState() => _PandaToolbarButtonState();
}

class _PandaToolbarButtonState extends State<PandaToolbarButton> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final isInteractive = widget.enabled && widget.onPressed != null;
    final hasLabel = widget.label != null && widget.label!.isNotEmpty;
    final effectivePad =
        widget.horizontalPadding ?? (hasLabel ? 9.0 : 0.0);

    final Color bg;
    if (widget.selected && widget.accentActive) {
      bg = AiGradientPalette.violet.withValues(alpha: 0.14);
    } else if (widget.selected) {
      bg = surfaces.selectedFill;
    } else if (_hovered && isInteractive) {
      bg = surfaces.hoverFill;
    } else {
      bg = const Color(0x00000000);
    }

    final Color borderColor;
    if (_focused) {
      borderColor = theme.colorScheme.ring;
    } else if ((widget.selected && widget.accentActive) ||
        widget.isActiveBorder) {
      borderColor = AiGradientPalette.violet.withValues(alpha: 0.45);
    } else {
      borderColor = const Color(0x00000000);
    }

    final Color fg;
    if (!isInteractive) {
      fg = theme.colorScheme.mutedForeground.withValues(alpha: 0.45);
    } else if (widget.selected && widget.accentActive) {
      fg = AiGradientPalette.violet;
    } else if (widget.selected) {
      fg = theme.colorScheme.foreground;
    } else {
      fg = theme.colorScheme.foreground.withValues(alpha: 0.88);
    }

    return Semantics(
      button: true,
      enabled: isInteractive,
      selected: widget.selected,
      label: widget.semanticLabel ?? widget.label,
      child: FocusableActionDetector(
        enabled: isInteractive,
        onShowHoverHighlight: (h) {
          if (_hovered != h) setState(() => _hovered = h);
        },
        onShowFocusHighlight: (f) {
          if (_focused != f) setState(() => _focused = f);
        },
        mouseCursor: isInteractive
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: isInteractive ? widget.onPressed : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            height: widget.height,
            width: hasLabel ? null : widget.height,
            padding: EdgeInsets.symmetric(horizontal: effectivePad),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(
                color: borderColor,
                width: _focused ? 1.5 : 1.0,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.leading != null)
                  widget.leading!
                else if (widget.icon != null)
                  Icon(widget.icon, size: 15, color: fg),
                if (hasLabel) ...[
                  if (widget.leading != null || widget.icon != null)
                    const SizedBox(width: 6),
                  Text(
                    widget.label!,
                    style: theme.textTheme.small.copyWith(
                      fontSize: 13,
                      fontWeight: widget.selected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ],
                if (widget.trailing != null) ...[
                  const SizedBox(width: 4),
                  widget.trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
