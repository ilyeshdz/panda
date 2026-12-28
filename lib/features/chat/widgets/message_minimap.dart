import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../app/theme.dart';

/// ChatGPT-style right-edge vertical rail of tiny horizontal dash indicators
/// allowing quick, keyboard-accessible jumping between conversation exchanges.
class MessageMinimap extends StatefulWidget {
  const MessageMinimap({
    super.key,
    required this.prompts,
    required this.activeIndex,
    required this.onJumpTo,
  });

  final List<String> prompts;
  final int activeIndex;
  final ValueChanged<int> onJumpTo;

  @override
  State<MessageMinimap> createState() => _MessageMinimapState();
}

class _MessageMinimapState extends State<MessageMinimap> {
  int? _hoveredIndex;

  @override
  Widget build(BuildContext context) {
    if (widget.prompts.length < 2) return const SizedBox.shrink();
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);

    return Semantics(
      label: 'Conversation jump navigation',
      child: Padding(
        padding: const EdgeInsets.only(right: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < widget.prompts.length; i++)
              _MinimapDash(
                key: Key('minimap_marker_$i'),
                prompt: widget.prompts[i],
                active: i == widget.activeIndex,
                hovered: i == _hoveredIndex,
                surfaceColor: surfaces.popover,
                borderColor: surfaces.hairline,
                activeColor: theme.colorScheme.foreground,
                inactiveColor: theme.colorScheme.mutedForeground.withValues(
                  alpha: 0.42,
                ),
                textStyle: theme.textTheme.small.copyWith(fontSize: 12),
                onHover: (hovering) => setState(
                  () => _hoveredIndex = hovering ? i : null,
                ),
                onTap: () => widget.onJumpTo(i),
              ),
          ],
        ),
      ),
    );
  }
}

class _MinimapDash extends StatelessWidget {
  const _MinimapDash({
    super.key,
    required this.prompt,
    required this.active,
    required this.hovered,
    required this.surfaceColor,
    required this.borderColor,
    required this.activeColor,
    required this.inactiveColor,
    required this.textStyle,
    required this.onHover,
    required this.onTap,
  });

  final String prompt;
  final bool active;
  final bool hovered;
  final Color surfaceColor;
  final Color borderColor;
  final Color activeColor;
  final Color inactiveColor;
  final TextStyle textStyle;
  final ValueChanged<bool> onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final preview = prompt.replaceAll(RegExp(r'\s+'), ' ').trim();
    final clipped =
        preview.length > 56 ? '${preview.substring(0, 56)}…' : preview;

    return Semantics(
      button: true,
      label: 'Jump to message: $clipped',
      child: FocusableActionDetector(
        onShowHoverHighlight: onHover,
        mouseCursor: SystemMouseCursors.click,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            height: 16,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hovered) ...[
                  Container(
                    constraints: const BoxConstraints(maxWidth: 210),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Text(
                      clipped,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textStyle,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: active || hovered ? 18 : 10,
                  height: active ? 2.6 : 2.0,
                  decoration: BoxDecoration(
                    color: active || hovered ? activeColor : inactiveColor,
                    borderRadius: BorderRadius.circular(999),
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
