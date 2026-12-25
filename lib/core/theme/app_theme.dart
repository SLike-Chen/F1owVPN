import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'design.dart';

const double kRadius = AppRadius.card;

/// Slate Editorial Depth theme system: four-tier spatial hierarchy (L0 -> L3),
/// cool slate canvas, crisp white/slate cards, recessed slots, and restrained
/// semantic accents.
ThemeData buildAppTheme({required Brightness brightness}) {
  final isDark = brightness == Brightness.dark;
  final primary = isDark ? AppColors.accentDark : AppColors.accentLight;
  final onPrimary = isDark ? const Color(0xFF0F172A) : const Color(0xFFFFFFFF);
  final pageColor = isDark ? AppColors.pageDark : AppColors.pageLight;
  final cardColor = isDark ? AppColors.cardDark : AppColors.cardLight;
  final surfaceColor = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
  final fieldColor = isDark ? AppColors.toneDark : AppColors.toneLight;
  final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF111827);
  final fgMuted = isDark ? const Color(0xFF8B9BB4) : const Color(0xFF64748B);
  final outline = isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
  final outlineVariant = isDark
      ? const Color(0xFF1E293B)
      : const Color(0xFFE2E8F0);
  final line = (isDark ? AppColors.separatorDark : AppColors.separatorLight)
      .withValues(alpha: isDark ? 0.10 : 0.06);
  final recessedLine =
      (isDark ? AppColors.separatorDark : AppColors.separatorLight)
          .withValues(alpha: isDark ? 0.07 : 0.06);
  final lineStrong =
      (isDark ? AppColors.separatorDark : AppColors.separatorLight)
          .withValues(alpha: isDark ? 0.16 : 0.12);

  final scheme = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: brightness,
  ).copyWith(
    primary: primary,
    onPrimary: onPrimary,
    primaryContainer: surfaceColor,
    onPrimaryContainer: fg,
    secondary: fgMuted,
    onSecondary: onPrimary,
    secondaryContainer: fieldColor,
    onSecondaryContainer: fg,
    surface: cardColor,
    onSurface: fg,
    onSurfaceVariant: fgMuted,
    outline: outline,
    outlineVariant: outlineVariant,
    surfaceContainerHighest: fieldColor,
    error: AppColors.danger,
    onError: Colors.white,
    errorContainer: isDark
        ? const Color(0xFF331416)
        : const Color(0xFFFFEBEB),
    onErrorContainer: isDark
        ? const Color(0xFFFFC1C4)
        : const Color(0xFF9E1C21),
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    splashFactory: InkSparkle.splashFactory,
  );

  TextStyle? title(TextStyle? style) => style?.copyWith(
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    color: scheme.onSurface,
  );

  return base.copyWith(
    scaffoldBackgroundColor: pageColor,
    canvasColor: pageColor,
    cardTheme: CardThemeData(
      elevation: 0,
      color: cardColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: line),
      ),
      margin: EdgeInsets.zero,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: pageColor,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: scheme.onSurface,
      systemOverlayStyle: isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      titleTextStyle: title(base.textTheme.titleLarge),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      backgroundColor: cardColor,
      indicatorColor: fg.withValues(alpha: 0.10),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surfaceColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        borderSide: BorderSide(color: recessedLine),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        borderSide: BorderSide(color: recessedLine),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        borderSide: BorderSide(color: primary, width: 1.5),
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
        backgroundColor: primary,
        foregroundColor: onPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.block),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: fg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.block),
        ),
        side: BorderSide(color: lineStrong),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: fg,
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
      color: line,
      space: 1,
      thickness: 1,
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark ? const Color(0xFF1F1F23) : const Color(0xFF18181B),
      contentTextStyle: const TextStyle(color: Color(0xFFFAFAFA)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        side: BorderSide(color: lineStrong),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: surfaceColor,
      selectedColor: fg.withValues(alpha: isDark ? 0.14 : 0.10),
      side: BorderSide(color: line),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cardColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: lineStrong),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cardColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: line),
      ),
      showDragHandle: true,
    ),
  );
}
