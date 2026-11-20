import 'package:material_ui/material_ui.dart';

/// Shared visual tokens for F1ow.
///
/// The app follows iOS conventions: inset grouped surfaces, continuous
/// rounded corners, hairline separators and restrained motion. Keep new UI on
/// these values instead of inventing one-off paddings, radii or durations.
abstract final class AppRadius {
  static const double card = 22;
  static const double block = 14;
  static const double chip = 10;
  static const double pill = 999;
}

abstract final class AppInfo {
  static const String version = '0.2';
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
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 380);
  static const Duration figure = Duration(milliseconds: 560);

  static const Curve enter = Curves.easeOutCubic;
  static const Curve spring = Curves.easeOutBack;
  static const Curve exit = Curves.easeInCubic;
}

abstract final class AppColors {
  /// iOS system blue.
  static const Color accentLight = Color(0xFF007AFF);
  static const Color accentDark = Color(0xFF0A84FF);

  /// iOS system semantic colours.
  static const Color connected = Color(0xFF34C759);
  static const Color warning = Color(0xFFFF9F0A);
  static const Color danger = Color(0xFFFF3B30);
  static const Color info = Color(0xFF0A84FF);
  static const Color favorite = Color(0xFFFF9F0A);

  /// iOS grouped surfaces.
  static const Color pageLight = Color(0xFFF2F2F7);
  static const Color pageDark = Color(0xFF000000);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardDark = Color(0xFF1C1C1E);
  static const Color toneLight = Color(0xFFEFEFF4);
  static const Color toneDark = Color(0xFF2C2C2E);
  static const Color separatorLight = Color(0xFF3C3C43);
  static const Color separatorDark = Color(0xFF545458);

  static Color tone(BuildContext context, double alpha) =>
      Theme.of(context).colorScheme.onSurface.withValues(alpha: alpha);
}

abstract final class AppShadows {
  /// iOS cards barely lift off the page; dark mode relies on surface contrast.
  static List<BoxShadow> card(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) return const [];
    return const [
      BoxShadow(
        color: Color(0x0A000000),
        blurRadius: 18,
        offset: Offset(0, 6),
      ),
      BoxShadow(
        color: Color(0x05000000),
        blurRadius: 2,
        offset: Offset(0, 1),
      ),
    ];
  }

  static List<BoxShadow> glow(Color color, double strength) => [
        BoxShadow(
          color: color.withValues(alpha: 0.16 * strength),
          blurRadius: 34 * strength,
          spreadRadius: 1 * strength,
        ),
      ];
}

/// Card surface one step above the page in both light and dark mode.
Color appCardColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.cardDark
      : AppColors.cardLight;
}

Color appCardBorder(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? Colors.white.withValues(alpha: 0.06)
      : Colors.black.withValues(alpha: 0.04);
}

Color appToneColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.toneDark
      : AppColors.toneLight;
}

/// Hairline used inside grouped lists (not around cards).
Color appSeparatorColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.separatorDark.withValues(alpha: 0.6)
      : AppColors.separatorLight.withValues(alpha: 0.14);
}

/// Material You's dark palette can hand out a pastel primary. White content on
/// that is unreadable, so filled brand surfaces deepen it while keeping hue.
Color strongAccent(BuildContext context) {
  final primary = Theme.of(context).colorScheme.primary;
  if (primary.computeLuminance() <= 0.42) return primary;
  return Color.lerp(primary, Colors.black, 0.46)!;
}
