import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../core/models/ai_model.dart';
import '../../core/tools/tool_models.dart';
import 'ai_gradient.dart';

/// Smooth horizontal shimmer text used for real-time AI activity states
/// (`Thinking...`, `Downloading model...`, `Searching the web...`, etc.).
class ShimmerText extends StatefulWidget {
  const ShimmerText({
    super.key,
    required this.text,
    this.style,
    this.animate = true,
  });

  final String text;
  final TextStyle? style;
  final bool animate;

  @override
  State<ShimmerText> createState() => _ShimmerTextState();
}

class _ShimmerTextState extends State<ShimmerText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant ShimmerText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) _syncAnimation();
  }

  void _syncAnimation() {
    final disable = MediaQuery.disableAnimationsOf(context);
    if (widget.animate && !disable) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final baseStyle = widget.style ??
        theme.textTheme.small.copyWith(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: theme.colorScheme.foreground,
        );

    final mutedColor = theme.colorScheme.mutedForeground;
    final brightColor = theme.colorScheme.foreground;

    if (!widget.animate || MediaQuery.disableAnimationsOf(context)) {
      return Text(widget.text, style: baseStyle.copyWith(color: mutedColor));
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final progress = _controller.value;
        final slide = -1.0 + progress * 3.0;
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(slide - 0.8, 0),
              end: Alignment(slide + 0.8, 0),
              colors: [mutedColor, brightColor, mutedColor],
              stops: const [0.0, 0.5, 1.0],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: Text(widget.text, style: baseStyle),
    );
  }
}

/// Renders the live activity indicator inside an active assistant message slot,
/// including inline download progress and sensitive-action approval prompts.
class InlineActivityIndicator extends StatelessWidget {
  const InlineActivityIndicator({
    super.key,
    required this.phase,
    this.phaseDetail,
    this.inlineDownload,
    this.pendingApproval,
    this.onApprove,
    this.onDeny,
    this.animate = true,
  });

  final ChatActivityPhase phase;
  final String? phaseDetail;
  final ModelDownloadProgress? inlineDownload;
  final PendingToolApproval? pendingApproval;
  final VoidCallback? onApprove;
  final VoidCallback? onDeny;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);

    if (pendingApproval != null) {
      return _ApprovalCard(
        approval: pendingApproval!,
        onApprove: onApprove,
        onDeny: onDeny,
      );
    }

    final label = phase == ChatActivityPhase.idle
        ? ChatActivityPhase.thinking.label
        : phase.label;

    return Padding(
      key: const Key('inline_activity_indicator'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AiActivityOrb(size: 10, animate: animate),
              const SizedBox(width: 9),
              ShimmerText(text: label, animate: animate),
              if (phaseDetail != null &&
                  phaseDetail!.isNotEmpty &&
                  phase != ChatActivityPhase.downloadingModel) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    phaseDetail!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.muted.copyWith(fontSize: 12),
                  ),
                ),
              ],
            ],
          ),
          if (phase == ChatActivityPhase.downloadingModel &&
              inlineDownload != null) ...[
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.muted.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: theme.colorScheme.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            phaseDetail != null
                                ? 'Preparing $phaseDetail for offline use'
                                : 'Preparing your local assistant',
                            style: theme.textTheme.small.copyWith(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          inlineDownload!.percentageLabel,
                          style: theme.textTheme.small.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ShadProgress(value: inlineDownload!.fraction, minHeight: 5),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          inlineDownload!.sizeProgressLabel,
                          style: theme.textTheme.muted.copyWith(fontSize: 11.5),
                        ),
                        if (inlineDownload!.etaLabel != null)
                          Text(
                            inlineDownload!.etaLabel!,
                            style: theme.textTheme.muted.copyWith(
                              fontSize: 11.5,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({
    required this.approval,
    this.onApprove,
    this.onDeny,
  });

  final PendingToolApproval approval;
  final VoidCallback? onApprove;
  final VoidCallback? onDeny;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return Container(
      key: const Key('tool_approval_card'),
      constraints: const BoxConstraints(maxWidth: 440),
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.shieldAlert,
                size: 16,
                color: theme.colorScheme.foreground,
              ),
              const SizedBox(width: 8),
              Text(
                'Permission needed · ${approval.toolName}',
                style: theme.textTheme.small.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            approval.description,
            style: theme.textTheme.muted.copyWith(fontSize: 12.5),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: theme.colorScheme.muted,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              approval.targetSummary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.small.copyWith(
                fontFamily: 'GeistMono',
                fontSize: 11.5,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ShadButton.outline(
                key: const Key('tool_approval_deny'),
                size: ShadButtonSize.sm,
                onPressed: onDeny,
                child: const Text('Deny'),
              ),
              const SizedBox(width: 8),
              ShadButton(
                key: const Key('tool_approval_allow'),
                size: ShadButtonSize.sm,
                onPressed: onApprove,
                child: const Text('Allow once'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
