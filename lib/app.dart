import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'navigation/auth_gate.dart';
import 'providers/app_providers.dart';

class FlowVpnApp extends ConsumerWidget {
  const FlowVpnApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final presetIndex = ref.watch(themePresetIndexProvider);
    final useDynamic = ref.watch(dynamicColorEnabledProvider);
    final preset = kThemePresets[presetIndex.clamp(0, kThemePresets.length - 1)];

    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        ThemeData light;
        ThemeData dark;
        if (useDynamic && lightDynamic != null && darkDynamic != null) {
          light = buildFromScheme(lightDynamic);
          dark = buildFromScheme(darkDynamic);
        } else {
          light = buildAppTheme(seed: preset.seed, brightness: Brightness.light);
          dark = buildAppTheme(seed: preset.seed, brightness: Brightness.dark);
        }
        return MaterialApp(
          title: 'FlowVPN',
          debugShowCheckedModeBanner: false,
          themeMode: themeMode,
          theme: light,
          darkTheme: dark,
          themeAnimationDuration: const Duration(milliseconds: 320),
          themeAnimationCurve: Curves.easeOutCubic,
          home: const AuthGate(),
        );
      },
    );
  }
}
