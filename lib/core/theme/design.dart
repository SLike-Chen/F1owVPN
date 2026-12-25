import 'package:material_ui/material_ui.dart';

/// Shared visual tokens for F1ow — Slate Editorial Depth (L0 -> L3).
///
/// Four-tier spatial depth ladder with cool slate neutral canvas, crisp pure
/// cards, recessed inner slots, and frosted floating navigation.
abstract final class AppRadius {
  static const double card = 20;
  static const double block = 12;
  static const double chip = 10;
  static const double pill = 999;
}

abstract final class AppInfo {
  static const String version = '1.4.0';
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

  /// Primary ease-out: `cubic-bezier(.16, 1, .3, 1)`.
  static const Curve enter = Cubic(0.16, 1.0, 0.3, 1.0);

  /// Spring overshoot: `cubic-bezier(.3, 1.45, .5, 1)`.
  static const Curve spring = Cubic(0.3, 1.45, 0.5, 1.0);

  static const Curve exit = Curves.easeInCubic;
}

abstract final class AppColors {
  /// High-contrast slate editorial accents.
  static const Color brandDeep = Color(0xFF111827);
  static const Color brandSky = Color(0xFF64748B);
  static const Color accentLight = Color(0xFF111827);
  static const Color accentDark = Color(0xFFF8FAFC);

  /// Semantic status indicators (color reserved strictly for meaning).
  static const Color connected = Color(0xFF10B981);
  static const Color warning = Color(0xFFF3A21B);
  static const Color danger = Color(0xFFE5484D);
  static const Color info = Color(0xFF64748B);
  static const Color favorite = Color(0xFFF4B740);

  /// L0 -> L3 Slate Editorial Depth luminance ladder.
  static const Color pageLight = Color(0xFFEEF1F6);
  static const Color pageLightTop = Color(0xFFE8ECF3);
  static const Color pageLightBottom = Color(0xFFEBEEF4);
  static const Color pageDark = Color(0xFF090C12);
  static const Color pageDarkBottom = Color(0xFF0B0F17);

  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardDark = Color(0xFF131822);

  static const Color surfaceLight = Color(0xFFF1F4F9);
  static const Color surfaceDark = Color(0xFF0D1119);

  static const Color badgeLight = Color(0xFFEFF3F8);
  static const Color badgeDark = Color(0xFF1B2230);

  static const Color toneLight = Color(0xFFE2E8F0);
  static const Color toneDark = Color(0xFF232C3D);

  static const Color separatorLight = Color(0xFF0F172A);
  static const Color separatorDark = Color(0xFF94A3B8);

  static Color tone(BuildContext context, double alpha) =>
      Theme.of(context).colorScheme.onSurface.withValues(alpha: alpha);
}

abstract final class AppShadows {
  /// L1 Card dual-layer elevation (crisp close rim + soft ambient spread).
  static List<BoxShadow> card(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const [
        BoxShadow(
          color: Color(0x8C000000),
          blurRadius: 24,
          offset: Offset(0, 8),
        ),
      ];
    }
    return [
      BoxShadow(
        color: AppColors.separatorLight.withValues(alpha: 0.05),
        blurRadius: 2,
        offset: const Offset(0, 1),
      ),
      BoxShadow(
        color: AppColors.separatorLight.withValues(alpha: 0.08),
        blurRadius: 24,
        spreadRadius: -6,
        offset: const Offset(0, 8),
      ),
    ];
  }

  /// Hero StatusCard elevation: deeper than L1, with emerald aura when live.
  static List<BoxShadow> hero(BuildContext context, {bool connected = false}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return [
        const BoxShadow(
          color: Color(0xA6000000),
          blurRadius: 28,
          offset: Offset(0, 10),
        ),
        if (connected)
          BoxShadow(
            color: AppColors.connected.withValues(alpha: 0.14),
            blurRadius: 28,
            spreadRadius: -4,
            offset: const Offset(0, 8),
          ),
      ];
    }
    return [
      BoxShadow(
        color: AppColors.separatorLight.withValues(alpha: 0.06),
        blurRadius: 3,
        offset: const Offset(0, 1),
      ),
      BoxShadow(
        color: AppColors.separatorLight.withValues(alpha: 0.11),
        blurRadius: 28,
        spreadRadius: -6,
        offset: const Offset(0, 10),
      ),
      if (connected)
        BoxShadow(
          color: AppColors.connected.withValues(alpha: 0.18),
          blurRadius: 28,
          spreadRadius: -6,
          offset: const Offset(0, 10),
        ),
    ];
  }

  /// L3 Floating surface (bottom navigation capsule).
  static List<BoxShadow> floating(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const [
        BoxShadow(
          color: Color(0xA6000000),
          blurRadius: 32,
          offset: Offset(0, 12),
        ),
      ];
    }
    return [
      BoxShadow(
        color: AppColors.separatorLight.withValues(alpha: 0.16),
        blurRadius: 32,
        offset: const Offset(0, 12),
      ),
    ];
  }

  /// Subtle lift shadow for active pills, segmented thumbs, and selected cards.
  static List<BoxShadow> pill(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const [
        BoxShadow(
          color: Color(0x52000000),
          blurRadius: 10,
          offset: Offset(0, 3),
        ),
      ];
    }
    return [
      BoxShadow(
        color: AppColors.separatorLight.withValues(alpha: 0.08),
        blurRadius: 10,
        offset: const Offset(0, 3),
      ),
    ];
  }

  static List<BoxShadow> glow(Color color, double strength) => [
    BoxShadow(
      color: color.withValues(alpha: 0.18 * strength),
      blurRadius: 24 * strength,
      spreadRadius: 1 * strength,
      offset: Offset(0, 6 * strength),
    ),
  ];
}

abstract final class AppGradients {
  /// L0 Cool Slate Canvas gradient behind every page.
  static LinearGradient page(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AppColors.pageDark, AppColors.pageDarkBottom],
      );
    }
    return const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0.0, 0.32, 1.0],
      colors: [
        AppColors.pageLightTop,
        AppColors.pageLight,
        AppColors.pageLightBottom,
      ],
    );
  }

  /// Hero StatusCard vertical wash for connected vs idle states.
  static LinearGradient hero(
    BuildContext context, {
    required bool connected,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (connected) {
      if (dark) {
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.46, 1.0],
          colors: [Color(0xFF102620), Color(0xFF141B26), AppColors.cardDark],
        );
      }
      return const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0.0, 0.26, 0.56],
        colors: [Color(0xFFECFDF5), Color(0xFFF7FEFA), AppColors.cardLight],
      );
    }
    if (dark) {
      return const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF171D2A), AppColors.cardDark],
      );
    }
    return const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFF8FAFC), AppColors.cardLight],
    );
  }

  /// Subtle top-lit card surface gradient (adds top highlight feel in dark mode).
  static LinearGradient glass(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0.0, 0.18, 1.0],
        colors: [Color(0xFF181F2C), AppColors.cardDark, AppColors.cardDark],
      );
    }
    return const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [AppColors.cardLight, AppColors.cardLight],
    );
  }
}

/// L1 Primary card surface one step above the L0 canvas.
Color appCardColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.cardDark
      : AppColors.cardLight;
}

/// L2 Recessed inner surface inside cards (inputs, speed tiles, footer bars).
Color appSurfaceColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.surfaceDark
      : AppColors.surfaceLight;
}

/// Soft rounded icon badge backdrop.
Color appBadgeColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.badgeDark
      : AppColors.badgeLight;
}

/// L1 Card 1px hairline border (`#0F172A @ 6%` light / `#94A3B8 @ 10%` dark).
Color appCardBorder(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.separatorDark.withValues(alpha: 0.10)
      : AppColors.separatorLight.withValues(alpha: 0.06);
}

/// L2 Recessed slot 1px border (`#0F172A @ 6%` light / `#94A3B8 @ 7%` dark).
Color appRecessedBorder(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.separatorDark.withValues(alpha: 0.07)
      : AppColors.separatorLight.withValues(alpha: 0.06);
}

/// Stronger 1px hairline border for elevated controls and badges.
Color appStrongBorder(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.separatorDark.withValues(alpha: 0.16)
      : AppColors.separatorLight.withValues(alpha: 0.12);
}

Color appToneColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.toneDark
      : AppColors.toneLight;
}

/// Hairline divider used inside grouped lists (`#0F172A @ 6%` / `#94A3B8 @ 8%`).
Color appSeparatorColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.brightness == Brightness.dark
      ? AppColors.separatorDark.withValues(alpha: 0.08)
      : AppColors.separatorLight.withValues(alpha: 0.06);
}

/// High-contrast primary accent (`#F8FAFC` dark / `#111827` light).
Color strongAccent(BuildContext context) =>
    Theme.of(context).colorScheme.primary;

/// Contrasting ink on top of [strongAccent].
Color strongOnAccent(BuildContext context) =>
    Theme.of(context).colorScheme.onPrimary;
