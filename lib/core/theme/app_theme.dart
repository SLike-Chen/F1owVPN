import 'package:material_ui/material_ui.dart';

/// Six built-in theme presets. Material You dynamic color is applied on top when
/// the device supports it and the user enables it.
class ThemePreset {
  final String name;
  final Color seed;
  const ThemePreset(this.name, this.seed);
}

const List<ThemePreset> kThemePresets = <ThemePreset>[
  ThemePreset('深海蓝', Color(0xFF2E6BFF)),
  ThemePreset('极光青', Color(0xFF00BFA6)),
  ThemePreset('暮光紫', Color(0xFF7C4DFF)),
  ThemePreset('熔岩橙', Color(0xFFFF6D3B)),
  ThemePreset('樱绯红', Color(0xFFFF4D8D)),
  ThemePreset('石墨灰', Color(0xFF607D8B)),
];

const double kRadius = 20;

ThemeData buildAppTheme({required Color seed, required Brightness brightness}) {
  final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
  return buildFromScheme(scheme);
}

ThemeData buildFromScheme(ColorScheme scheme) {
  final isDark = scheme.brightness == Brightness.dark;
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  return base.copyWith(
    scaffoldBackgroundColor: isDark ? const Color(0xFF0E1116) : scheme.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      color: isDark ? const Color(0xFF171B22) : scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadius)),
      margin: EdgeInsets.zero,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      foregroundColor: scheme.onSurface,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: isDark ? const Color(0xFF12161C) : scheme.surfaceContainer,
      indicatorColor: scheme.primary.withValues(alpha: 0.18),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
