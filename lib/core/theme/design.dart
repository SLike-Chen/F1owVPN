import 'package:material_ui/material_ui.dart';

/// Shared visual tokens for F1ow. Keep new UI on these values instead of
/// inventing one-off paddings, radii or durations.
abstract final class AppRadius {
  static const double card = 24;
  static const double block = 18;
  static const double chip = 12;
  static const double pill = 999;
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
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration figure = Duration(milliseconds: 620);

  static const Curve enter = Curves.easeOutCubic;
  static const Curve spring = Curves.easeOutBack;
  static const Curve exit = Curves.easeInCubic;
}

abstract final class AppColors {
  static const Color connected = Color(0xFF2FBF71);
  static const Color warning = Color(0xFFF5A524);
  static const Color danger = Color(0xFFEF5350);
  static const Color info = Color(0xFF4C8DFF);

  static Color tone(BuildContext context, double alpha) =>
      Theme.of(context).colorScheme.onSurface.withValues(alpha: alpha);
}

abstract final class AppShadows {
  static List<BoxShadow> card(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 24,
          offset: Offset(0, 10),
        ),
      ];
    }
    return const [
      BoxShadow(
        color: Color(0x0D111827),
        blurRadius: 22,
        offset: Offset(0, 8),
      ),
      BoxShadow(
        color: Color(0x08000000),
        blurRadius: 3,
        offset: Offset(0, 1),
      ),
    ];
  }

  static List<BoxShadow> glow(Color color, double strength) => [
        BoxShadow(
          color: color.withValues(alpha: 0.20 * strength),
          blurRadius: 40 * strength,
          spreadRadius: 2 * strength,
        ),
      ];
}

/// Card surface that is one step above the page in both light and dark mode.
Color appCardColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? const Color(0xFF14181F)
      : scheme.surface;
}

Color appCardBorder(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? Colors.white.withValues(alpha: 0.07)
      : scheme.outlineVariant.withValues(alpha: 0.42);
}

Color appToneColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? Colors.white.withValues(alpha: 0.045)
      : scheme.surfaceContainerHighest.withValues(alpha: 0.55);
}

/// Material You's dark palette hands out a pastel primary. White content on
/// that is unreadable, so filled brand surfaces deepen it while keeping hue.
Color strongAccent(BuildContext context) {
  final primary = Theme.of(context).colorScheme.primary;
  if (primary.computeLuminance() <= 0.42) return primary;
  return Color.lerp(primary, Colors.black, 0.46)!;
}
