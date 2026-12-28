import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'widgets/ai_gradient.dart';

/// Unified design tokens for Panda — clean, rounded, accessible, and native to
/// macOS in both standard and high-contrast light/dark modes.
class InlineAiTheme {
  const InlineAiTheme._();

  static const double composerRadius = 24.0;
  static const double popoverRadius = 18.0;
  static const double cardRadius = 14.0;
  static const double dialogRadius = 20.0;
  static const double maxContentWidth = 740.0;
  static const double heroComposerWidth = 660.0;
  static const double sidebarWidth = 264.0;
  static const double activityPanelWidth = 340.0;
  static const double wideBreakpoint = 820.0;
  static const double activityBreakpoint = 1140.0;
  static const double titleBarHeight = 46.0;
  static const Duration sidebarDuration = Duration(milliseconds: 190);
  static const Duration menuDuration = Duration(milliseconds: 120);
  static const Duration menuReverseDuration = Duration(milliseconds: 85);
  static const Duration dialogDuration = Duration(milliseconds: 140);
  static const Duration dialogReverseDuration = Duration(milliseconds: 100);

  static ShadThemeData light({bool highContrast = false}) {
    return ShadThemeData(
      brightness: Brightness.light,
      colorScheme: highContrast
          ? const ShadZincColorScheme.light(
              background: Color(0xFFFFFFFF),
              foreground: Color(0xFF000000),
              card: Color(0xFFFFFFFF),
              cardForeground: Color(0xFF000000),
              primary: Color(0xFF4C2BFF),
              primaryForeground: Color(0xFFFFFFFF),
              muted: Color(0xFFE7E9F0),
              mutedForeground: Color(0xFF333845),
              border: Color(0xFF9EA5B5),
              secondary: Color(0xFFEBEDF3),
              accent: Color(0xFFE1E4EE),
              ring: Color(0xFF4C2BFF),
            )
          : const ShadZincColorScheme.light(
              background: Color(0xFFFFFFFF),
              card: Color(0xFFFFFFFF),
              primary: Color(0xFF1E1B2E),
              muted: Color(0xFFF3F4F8),
              border: Color(0xFFE4E6EE),
              secondary: Color(0xFFF2F3F8),
              accent: Color(0xFFECEEF5),
              ring: AiGradientPalette.violet,
            ),
      radius: BorderRadius.circular(12),
      textTheme: ShadTextTheme(family: 'Geist'),
    );
  }

  static ShadThemeData dark({bool highContrast = false}) {
    return ShadThemeData(
      brightness: Brightness.dark,
      colorScheme: highContrast
          ? const ShadZincColorScheme.dark(
              background: Color(0xFF000000),
              foreground: Color(0xFFFFFFFF),
              card: Color(0xFF0D0E14),
              cardForeground: Color(0xFFFFFFFF),
              primary: Color(0xFFA78BFA),
              primaryForeground: Color(0xFF000000),
              muted: Color(0xFF1E222E),
              mutedForeground: Color(0xFFD2D6E2),
              border: Color(0xFF6B7285),
              secondary: Color(0xFF1D202B),
              accent: Color(0xFF282C3B),
              ring: Color(0xFFA78BFA),
            )
          : const ShadZincColorScheme.dark(
              background: Color(0xFF111217),
              card: Color(0xFF181A22),
              muted: Color(0xFF20232E),
              border: Color(0xFF2B2F3D),
              secondary: Color(0xFF212431),
              accent: Color(0xFF252938),
              ring: AiGradientPalette.lavender,
            ),
      radius: BorderRadius.circular(12),
      textTheme: ShadTextTheme(family: 'Geist'),
    );
  }
}

/// Elevated surface tokens shared across sidebar, composer, popovers, and cards.
class SurfaceTokens {
  const SurfaceTokens({
    required this.canvas,
    required this.sidebar,
    required this.composer,
    required this.composerBorder,
    required this.composerShadow,
    required this.popover,
    required this.popoverShadow,
    required this.hairline,
    required this.hoverFill,
    required this.selectedFill,
    required this.userBubble,
  });

  final Color canvas;
  final Color sidebar;
  final Color composer;
  final Color composerBorder;
  final Color composerShadow;
  final Color popover;
  final Color popoverShadow;
  final Color hairline;
  final Color hoverFill;
  final Color selectedFill;
  final Color userBubble;

  factory SurfaceTokens.of(BuildContext context) {
    final theme = ShadTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    if (isDark) {
      return SurfaceTokens(
        canvas: theme.colorScheme.background,
        sidebar: const Color(0xFF161820),
        composer: const Color(0xFF1B1E28),
        composerBorder: theme.colorScheme.border,
        composerShadow: const Color(0x4A000000),
        popover: const Color(0xFF1B1E28),
        popoverShadow: const Color(0x5A000000),
        hairline: theme.colorScheme.border,
        hoverFill: const Color(0x14FFFFFF),
        selectedFill: const Color(0x21FFFFFF),
        userBubble: const Color(0xFF232735),
      );
    }
    return SurfaceTokens(
      canvas: theme.colorScheme.background,
      sidebar: const Color(0xFFF5F5FA),
      composer: const Color(0xFFFFFFFF),
      composerBorder: theme.colorScheme.border,
      composerShadow: const Color(0x141E1B2E),
      popover: const Color(0xFFFFFFFF),
      popoverShadow: const Color(0x1A1E1B2E),
      hairline: theme.colorScheme.border,
      hoverFill: const Color(0x0B1E1B2E),
      selectedFill: const Color(0x137C4DFF),
      userBubble: const Color(0xFFF2F2F8),
    );
  }
}
