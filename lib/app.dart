import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'navigation/auth_gate.dart';
import 'providers/app_providers.dart';

class F1owApp extends ConsumerWidget {
  const F1owApp({super.key});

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
          title: 'F1ow',
          debugShowCheckedModeBanner: false,
          themeMode: themeMode,
          theme: light,
          darkTheme: dark,
          themeAnimationDuration: const Duration(milliseconds: 320),
          themeAnimationCurve: Curves.easeOutCubic,
          builder: (context, child) {
            final dark = Theme.of(context).brightness == Brightness.dark;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: (dark
                      ? SystemUiOverlayStyle.light
                      : SystemUiOverlayStyle.dark)
                  .copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarIconBrightness:
                    dark ? Brightness.light : Brightness.dark,
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const AuthGate(),
        );
      },
    );
  }
}
