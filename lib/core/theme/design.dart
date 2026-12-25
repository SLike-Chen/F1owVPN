import 'package:material_ui/material_ui.dart';

/// Shared visual tokens for F1ow — UI Moments Edition.
///
/// High-contrast monochrome Swiss editorial / tactile hardware aesthetic:
/// crisp 1px hairline borders, restrained luminance elevation, and physics-
/// driven micro-interactions.
abstract final class AppRadius {
  static const double card = 18;
  static const double block = 12;
  static const double chip = 10;
  static const double pill = 999;
}

abstract final class AppInfo {
  static const String version = '1.2.0';
}

abstract final class AppSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 28;
}

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration normal = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 360);
  static const Duration figure = Duration(milliseconds: 480);

  /// UI Moments primary ease-out: `cubic-bezier(.16, 1, .3, 1)`.
  static const Curve enter = Cubic(0.16, 1.0, 0.3, 1.0);

  /// UI Moments spring overshoot: `cubic-bezier(.3, 1.45, .5, 1)`.
  static const Curve spring = Cubic(0.3, 1.45, 0.5, 1.0);

  static const Curve exit = Curves.easeInCubic;
}

abstract final class AppColors {
  /// Monochrome high-contrast accents (kept under legacy names for callers).
  static const Color brandDeep = Color(0xFF18181B);
  static const Color brandSky = Color(0xFF96969D);
  static const Color accentLight = Color(0xFF18181B);
  static const Color accentDark = Color(0xFFFAFAFA);

  /// Semantic status indicators (color reserved strictly for meaning).
  static const Color connected = Color(0xFF2BB673);
  static const Color warning = Color(0xFFF3A21B);
  static const Color danger = Color(0xFFE5484D);
  static const Color info = Color(0xFF96969D);
  static const Color favorite = Color(0xFFF4B740);

  /// UI Moments exact dark/light luminance ladder.
  static const Color pageLight = Color(0xFFFAFAFA);
  static const Color pageDark = Color(0xFF0B0B0C);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardDark = Color(0xFF111113);
  static const Color surfaceLight = Color(0xFFF2F2F3);
  static const Color surfaceDark = Color(0xFF161618);
  static const Color toneLight = Color(0xFFE7E7E9);
  static const Color toneDark = Color(0xFF222225);
  static const Color separatorLight = Color(0xFF18181B);
  static const Color separatorDark = Color(0xFFFAFAFA);

  static Color tone(BuildContext context, double alpha) =>
      Theme.of(context).colorScheme.onSurface.withValues(alpha: alpha);
}

abstract final class AppShadows {
  /// Minimal crisp shadow matching UI Moments (`0 1px 2px` + subtle `0 8px 20px`).
  static List<BoxShadow> card(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const [
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 2,
          offset: Offset(0, 1),
        ),
        BoxShadow(
          color: Color(0x2E000000),
          blurRadius: 20,
          offset: Offset(0, 8),
        ),
      ];
    }
    return const [
      BoxShadow(
        color: Color(0x0D000000),
        blurRadius: 2,
        offset: Offset(0, 1),
      ),
      BoxShadow(
        color: Color(0x0B000000),
        blurRadius: 16,
        offset: Offset(0, 6),
      ),
    ];
  }

  static List<BoxShadow> glow(Color color, double strength) => [
    BoxShadow(
      color: color.withValues(alpha: 0.14 * strength),
      blurRadius: 28 * strength,
      spreadRadius: 1 * strength,
    ),
  ];
}

abstract final class AppGradients {
  /// Flat crisp monochrome canvas behind every page.
  static LinearGradient page(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? AppColors.pageDark : AppColors.pageLight;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [bg, bg],
    );
  }

  /// Flat monochrome card wash (no blue tint).
  static LinearGradient glass(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final surface = dark ? AppColors.cardDark : AppColors.cardLight;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [surface, surface],
    );
  }
}

/// Primary card surface one step above the page canvas.
Color appCardColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.cardDark
      : AppColors.cardLight;
}

/// Interactive demo / nested surface (`--c-surface`).
Color appSurfaceColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.surfaceDark
      : AppColors.surfaceLight;
}

/// 1px hairline border (`--c-line`: `0.09` alpha).
Color appCardBorder(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.separatorDark.withValues(alpha: 0.09)
      : AppColors.separatorLight.withValues(alpha: 0.09);
}

/// Stronger 1px hairline border (`--c-line-2`: `0.20` alpha).
Color appStrongBorder(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.separatorDark.withValues(alpha: 0.20)
      : AppColors.separatorLight.withValues(alpha: 0.20);
}

Color appToneColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.toneDark
      : AppColors.toneLight;
}

/// Hairline divider used inside grouped lists.
Color appSeparatorColor(BuildContext context) => appCardBorder(context);

/// High-contrast monochrome primary accent (`#FAFAFA` dark / `#18181B` light).
Color strongAccent(BuildContext context) =>
    Theme.of(context).colorScheme.primary;

/// Contrasting ink on top of [strongAccent].
Color strongOnAccent(BuildContext context) =>
    Theme.of(context).colorScheme.onPrimary;
