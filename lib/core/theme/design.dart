import 'package:material_ui/material_ui.dart';

/// Shared visual tokens for F1ow.
///
/// The app follows iOS conventions: inset grouped surfaces, continuous
/// rounded corners, hairline separators and restrained motion. Keep new UI on
/// these values instead of inventing one-off paddings, radii or durations.
abstract final class AppRadius {
  static const double card = 24;
  static const double block = 14;
  static const double chip = 10;
  static const double pill = 999;
}

abstract final class AppInfo {
  static const String version = '0.7.1';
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
  /// F1ow hand-drawn icon palette.
  static const Color brandDeep = Color(0xFF1B4FB5);
  static const Color brandSky = Color(0xFF3DA9FC);
  static const Color accentLight = brandDeep;
  static const Color accentDark = Color(0xFF3F86F5);

  static const Color connected = Color(0xFF2BB673);
  static const Color warning = Color(0xFFF3A21B);
  static const Color danger = Color(0xFFE5484D);
  static const Color info = brandSky;
  static const Color favorite = Color(0xFFF4B740);

  /// Cool light-blue page and translucent glass surfaces.
  static const Color pageLight = Color(0xFFF4F8FE);
  static const Color pageDark = Color(0xFF06111F);
  static const Color cardLight = Color(0xFFFBFDFF);
  static const Color cardDark = Color(0xFF0F1D2E);
  static const Color toneLight = Color(0xFFEDF3FB);
  static const Color toneDark = Color(0xFF182B41);
  static const Color separatorLight = Color(0xFF2457A6);
  static const Color separatorDark = Color(0xFF8FC2FF);

  static Color tone(BuildContext context, double alpha) =>
      Theme.of(context).colorScheme.onSurface.withValues(alpha: alpha);
}

abstract final class AppShadows {
  /// Diffuse sea-blue ambient shadow, softer than a conventional drop shadow.
  static List<BoxShadow> card(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 30,
          offset: Offset(0, 14),
        ),
        BoxShadow(
          color: Color(0x1A3DA9FC),
          blurRadius: 22,
          offset: Offset(0, 2),
        ),
      ];
    }
    return const [
      BoxShadow(
        color: Color(0x14215FAE),
        blurRadius: 32,
        offset: Offset(0, 14),
      ),
      BoxShadow(color: Color(0x0D3DA9FC), blurRadius: 12, offset: Offset(0, 3)),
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

abstract final class AppGradients {
  /// Very light cool-grey-blue wash behind every page.
  static LinearGradient page(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF081524), Color(0xFF0A192A), Color(0xFF06101C)],
        stops: [0, 0.48, 1],
      );
    }
    return const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFF9FCFF), Color(0xFFEEF4FD), Color(0xFFF6FBFF)],
      stops: [0, 0.52, 1],
    );
  }

  /// Frosted card wash laid over the blurred backdrop.
  static LinearGradient glass(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xE6122236), Color(0xD90C1B2C)],
      );
    }
    return const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xF2FFFFFF), Color(0xE6F6FAFF)],
    );
  }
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
      : AppColors.brandDeep.withValues(alpha: 0.07);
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
      : AppColors.separatorLight.withValues(alpha: 0.12);
}

/// Material You's dark palette can hand out a pastel primary. White content on
/// that is unreadable, so filled brand surfaces deepen it while keeping hue.
Color strongAccent(BuildContext context) {
  final primary = Theme.of(context).colorScheme.primary;
  if (primary.computeLuminance() <= 0.42) return primary;
  return Color.lerp(primary, Colors.black, 0.46)!;
}
