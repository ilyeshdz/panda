import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// Refined multicolor palette harmonized with Panda's violet-indigo brand mark.
class AiGradientPalette {
  const AiGradientPalette._();

  static const Color violet = Color(0xFF7C4DFF);
  static const Color indigo = Color(0xFF5B3EFF);
  static const Color lavender = Color(0xFFB484FF);
  static const Color sky = Color(0xFF38BDF8);
  static const Color rose = Color(0xFFFB7185);

  static const List<Color> flowing = [
    indigo,
    violet,
    lavender,
    sky,
    rose,
    indigo,
  ];
}

/// Custom minimal geometric adaptive-orbit icon representing **Auto** mode
/// (replaces the previous star icon with a cleaner, brand-aligned glyph).
class AutoModeIcon extends StatefulWidget {
  const AutoModeIcon({
    super.key,
    this.size = 16,
    this.animate = true,
  });

  final double size;
  final bool animate;

  @override
  State<AutoModeIcon> createState() => _AutoModeIconState();
}

class _AutoModeIconState extends State<AutoModeIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant AutoModeIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) {
      _syncAnimation();
    }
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
    return Semantics(
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              painter: _AdaptiveOrbitPainter(progress: _controller.value),
            ),
          );
        },
      ),
    );
  }
}

class _AdaptiveOrbitPainter extends CustomPainter {
  const _AdaptiveOrbitPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.42;
    final strokeWidth = math.max(1.6, size.shortestSide * 0.125);

    final shader = SweepGradient(
      transform: GradientRotation(progress * 2 * math.pi),
      colors: AiGradientPalette.flowing,
    ).createShader(rect);

    final ringPaint = Paint()
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Outer open adaptive ring with clean breathing gap.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      progress * 2 * math.pi,
      math.pi * 1.48,
      false,
      ringPaint,
    );

    // Inner balanced core dot.
    final corePaint = Paint()..shader = shader;
    canvas.drawCircle(center, size.shortestSide * 0.17, corePaint);
  }

  @override
  bool shouldRepaint(covariant _AdaptiveOrbitPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Flowing multicolor gradient orb paired with shimmer activity indicators.
class AiActivityOrb extends StatefulWidget {
  const AiActivityOrb({
    super.key,
    this.size = 11,
    this.animate = true,
  });

  final double size;
  final bool animate;

  @override
  State<AiActivityOrb> createState() => _AiActivityOrbState();
}

class _AiActivityOrbState extends State<AiActivityOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant AiActivityOrb oldWidget) {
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
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final angle = _controller.value * 2 * math.pi;
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(
              transform: GradientRotation(angle),
              colors: AiGradientPalette.flowing,
            ),
            boxShadow: [
              BoxShadow(
                color: AiGradientPalette.violet.withValues(alpha: 0.45),
                blurRadius: 8,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Slightly more visible yet refined multicolor ambient glow behind the empty
/// home hero, harmonized with Panda's violet logo.
class AmbientAiGlow extends StatefulWidget {
  const AmbientAiGlow({
    super.key,
    required this.enabled,
    required this.animate,
  });

  final bool enabled;
  final bool animate;

  @override
  State<AmbientAiGlow> createState() => _AmbientAiGlowState();
}

class _AmbientAiGlowState extends State<AmbientAiGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant AmbientAiGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate ||
        oldWidget.enabled != widget.enabled) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final disable = MediaQuery.disableAnimationsOf(context);
    if (widget.enabled && widget.animate && !disable) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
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
    if (!widget.enabled) return const SizedBox.shrink();
    final isDark = ShadTheme.of(context).brightness == Brightness.dark;
    final violetAlpha = isDark ? 0.24 : 0.27;
    final skyAlpha = isDark ? 0.16 : 0.20;
    final roseAlpha = isDark ? 0.14 : 0.18;

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final drift = (math.sin(_controller.value * math.pi) - 0.5) * 34;
          return SizedBox(
            width: 640,
            height: 400,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  left: 52 + drift,
                  top: 0,
                  child: _GlowBlob(
                    size: 320,
                    color: AiGradientPalette.violet.withValues(
                      alpha: violetAlpha,
                    ),
                  ),
                ),
                Positioned(
                  right: 48 - drift,
                  top: 32,
                  child: _GlowBlob(
                    size: 290,
                    color: AiGradientPalette.rose.withValues(alpha: roseAlpha),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  left: 168 - (drift * 0.65),
                  child: _GlowBlob(
                    size: 280,
                    color: AiGradientPalette.sky.withValues(alpha: skyAlpha),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _GlowBlob extends StatelessWidget {
  const _GlowBlob({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color,
            color.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

/// Official **Panda** app mark displaying `assets/images/panda_logo.png`.
class PandaLogoMark extends StatelessWidget {
  const PandaLogoMark({
    super.key,
    this.size = 56,
    this.withGlow = true,
  });

  final double size;
  final bool withGlow;

  @override
  Widget build(BuildContext context) {
    final isDark = ShadTheme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.24),
        boxShadow: withGlow
            ? [
                BoxShadow(
                  color: AiGradientPalette.violet.withValues(
                    alpha: isDark ? 0.36 : 0.24,
                  ),
                  blurRadius: size * 0.42,
                  offset: Offset(0, size * 0.14),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.24),
        child: Image.asset(
          'assets/images/panda_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          semanticLabel: 'Panda logo',
        ),
      ),
    );
  }
}
