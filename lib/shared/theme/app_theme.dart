import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_radius.dart';
import 'app_typography.dart';

abstract final class AppTheme {
  static final ThemeData light = _create(Brightness.light);
  static final ThemeData dark = _create(Brightness.dark);

  static ThemeData _create(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.cobalt,
          brightness: brightness,
        ).copyWith(
          primary: isDark ? AppColors.darkCobalt : AppColors.cobalt,
          onPrimary: isDark ? AppColors.ink : AppColors.surface,
          secondary: isDark ? AppColors.darkSlate : AppColors.slate,
          onSecondary: isDark ? AppColors.darkCanvas : AppColors.surface,
          tertiary: isDark ? AppColors.darkAccent : AppColors.accent,
          onTertiary: AppColors.ink,
          surface: isDark ? AppColors.darkSurface : AppColors.surface,
          onSurface: isDark ? AppColors.darkInk : AppColors.ink,
          onSurfaceVariant: isDark ? AppColors.darkSlate : AppColors.slate,
          outline: isDark ? AppColors.darkLine : AppColors.line,
          error: isDark ? AppColors.darkError : AppColors.error,
        );
    final canvas = isDark ? AppColors.darkCanvas : AppColors.canvas;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final line = isDark ? AppColors.darkLine : AppColors.line;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvas,
      textTheme: AppTypography.forColorScheme(colorScheme),
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: isDark
            ? const Color(0xFF2B3B56)
            : const Color(0xFFE8EEFC),
        elevation: 0,
        height: 72,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: canvas,
        indicatorColor: isDark
            ? const Color(0xFF2B3B56)
            : const Color(0xFFE8EEFC),
      ),
    );
  }
}
