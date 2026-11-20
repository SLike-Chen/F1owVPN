import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'design.dart';

const double kRadius = AppRadius.card;

/// Two appearances, one brand colour. Light and dark share the same iOS-style
/// neutral surfaces so the app reads as a native system app in both modes.
ThemeData buildAppTheme({required Brightness brightness}) {
  final isDark = brightness == Brightness.dark;
  final accent = isDark ? AppColors.accentDark : AppColors.accentLight;
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: brightness,
  ).copyWith(
    primary: accent,
    onPrimary: Colors.white,
    primaryContainer:
        isDark ? const Color(0xFF0B2E4F) : const Color(0xFFDCEBFF),
    onPrimaryContainer:
        isDark ? const Color(0xFFB9DAFF) : const Color(0xFF003A70),
    secondary: accent,
    onSecondary: Colors.white,
    surface: isDark ? AppColors.cardDark : AppColors.cardLight,
    onSurface: isDark ? const Color(0xFFF5F5F7) : const Color(0xFF1C1C1E),
    onSurfaceVariant:
        isDark ? const Color(0xFF98989F) : const Color(0xFF6C6C70),
    outline: isDark ? const Color(0xFF636366) : const Color(0xFFAEAEB2),
    outlineVariant: isDark ? const Color(0xFF38383A) : const Color(0xFFD1D1D6),
    surfaceContainerHighest:
        isDark ? AppColors.toneDark : AppColors.toneLight,
    error: AppColors.danger,
    onError: Colors.white,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    splashFactory: InkSparkle.splashFactory,
  );
  final cardColor = isDark ? AppColors.cardDark : AppColors.cardLight;
  final fieldColor = isDark ? AppColors.toneDark : AppColors.toneLight;

  TextStyle? title(TextStyle? style) => style?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: scheme.onSurface,
      );

  return base.copyWith(
    scaffoldBackgroundColor:
        isDark ? AppColors.pageDark : AppColors.pageLight,
    canvasColor: isDark ? AppColors.pageDark : AppColors.pageLight,
    cardTheme: CardThemeData(
      elevation: 0,
      color: cardColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.04),
        ),
      ),
      margin: EdgeInsets.zero,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor:
          isDark ? AppColors.pageDark : AppColors.pageLight,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: scheme.onSurface,
      systemOverlayStyle:
          isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      titleTextStyle: title(base.textTheme.titleLarge),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      backgroundColor: cardColor,
      indicatorColor: accent.withValues(alpha: 0.12),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: fieldColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        borderSide: BorderSide(color: scheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        borderSide: BorderSide(color: scheme.error, width: 1.5),
      ),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
      hintStyle: TextStyle(color: scheme.outline),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.block),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.block),
        ),
        side: BorderSide(color: scheme.outlineVariant),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
        ),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: isDark
          ? AppColors.separatorDark.withValues(alpha: 0.6)
          : AppColors.separatorLight.withValues(alpha: 0.14),
      space: 1,
      thickness: 0.6,
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: accent),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      showDragHandle: true,
    ),
  );
}
