import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../app/theme.dart';
import '../../../app/widgets/ai_gradient.dart';
import '../../../app/widgets/shimmer_status.dart';

/// Expandable reasoning card shown only when a model genuinely produces
/// chain-of-thought reasoning (e.g., Qwen3 with Thinking mode enabled).
class ReasoningCard extends StatefulWidget {
  const ReasoningCard({
    super.key,
    required this.reasoningText,
    required this.isActive,
    this.startedAt,
    this.durationMs,
    this.fontScale = 1.0,
    this.animate = true,
  });

  final String reasoningText;
  final bool isActive;
  final DateTime? startedAt;
  final int? durationMs;
  final double fontScale;
  final bool animate;

  @override
  State<ReasoningCard> createState() => _ReasoningCardState();
}

class _ReasoningCardState extends State<ReasoningCard> {
  bool _expanded = false;
  Timer? _ticker;
  int _elapsedMs = 0;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant ReasoningCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive ||
        oldWidget.startedAt != widget.startedAt) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _ticker?.cancel();
    if (widget.isActive && widget.startedAt != null) {
      _elapsedMs = DateTime.now().difference(widget.startedAt!).inMilliseconds;
      _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (!mounted || widget.startedAt == null) return;
        setState(() {
          _elapsedMs =
              DateTime.now().difference(widget.startedAt!).inMilliseconds;
        });
      });
    } else if (widget.durationMs != null) {
      _elapsedMs = widget.durationMs!;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _formatDuration(int ms) {
    final seconds = (ms / 1000).clamp(0.1, 999.0);
    return seconds < 10
        ? '${seconds.toStringAsFixed(1)}s'
        : '${seconds.round()}s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final hasText = widget.reasoningText.trim().isNotEmpty;
    if (!widget.isActive && !hasText) return const SizedBox.shrink();

    final displayMs = widget.isActive ? _elapsedMs : (widget.durationMs ?? 0);
    final headerText = widget.isActive
        ? 'Thinking… ${displayMs > 0 ? _formatDuration(displayMs) : ''}'.trim()
        : (displayMs > 0
              ? 'Thought for ${_formatDuration(displayMs)}'
              : 'Reasoning');

    return Semantics(
      button: true,
      expanded: _expanded,
      label: headerText,
      child: Container(
        key: const Key('reasoning_card'),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: surfaces.sidebar.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: surfaces.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    if (widget.isActive)
                      AiActivityOrb(size: 10, animate: widget.animate)
                    else
                      Icon(
                        LucideIcons.brain,
                        size: 13.5,
                        color: theme.colorScheme.mutedForeground,
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: widget.isActive
                          ? ShimmerText(
                              text: headerText,
                              animate: widget.animate,
                              style: theme.textTheme.small.copyWith(
                                fontSize: 12.5 * widget.fontScale,
                                fontWeight: FontWeight.w500,
                              ),
                            )
                          : Text(
                              headerText,
                              style: theme.textTheme.small.copyWith(
                                fontSize: 12.5 * widget.fontScale,
                                fontWeight: FontWeight.w500,
                                color: theme.colorScheme.mutedForeground,
                              ),
                            ),
                    ),
                    Icon(
                      _expanded
                          ? LucideIcons.chevronUp
                          : LucideIcons.chevronDown,
                      size: 14,
                      color: theme.colorScheme.mutedForeground,
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded && hasText) ...[
              Container(height: 1, color: surfaces.hairline),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Text(
                  widget.reasoningText.trim(),
                  style: theme.textTheme.muted.copyWith(
                    fontSize: 12.5 * widget.fontScale,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
