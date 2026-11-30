import 'package:flutter/material.dart';

abstract final class AppTypography {
  static TextTheme forColorScheme(ColorScheme colorScheme) => TextTheme(
    displaySmall: TextStyle(
      color: colorScheme.onSurface,
      fontSize: 32,
      height: 1.12,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.6,
    ),
    headlineMedium: TextStyle(
      color: colorScheme.onSurface,
      fontSize: 24,
      height: 1.2,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
    ),
    headlineSmall: TextStyle(
      color: colorScheme.onSurface,
      fontSize: 22,
      height: 1.25,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
    ),
    titleLarge: TextStyle(
      color: colorScheme.onSurface,
      fontSize: 18,
      height: 1.3,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: TextStyle(
      color: colorScheme.onSurface,
      fontSize: 16,
      height: 1.35,
      fontWeight: FontWeight.w600,
    ),
    titleSmall: TextStyle(
      color: colorScheme.onSurface,
      fontSize: 14,
      height: 1.35,
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: TextStyle(
      color: colorScheme.onSurface,
      fontSize: 16,
      height: 1.5,
    ),
    bodyMedium: TextStyle(
      color: colorScheme.onSurfaceVariant,
      fontSize: 14,
      height: 1.45,
    ),
    bodySmall: TextStyle(
      color: colorScheme.onSurfaceVariant,
      fontSize: 12,
      height: 1.4,
    ),
    labelLarge: TextStyle(
      fontSize: 14,
      height: 1.2,
      fontWeight: FontWeight.w600,
    ),
    labelMedium: TextStyle(
      color: colorScheme.onSurfaceVariant,
      fontSize: 12,
      height: 1.25,
      fontWeight: FontWeight.w600,
    ),
  );
}
