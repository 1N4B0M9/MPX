import 'package:flutter/material.dart';

/// Shared visual design tokens and [ThemeData] for the Color Scan app.
class AppTheme {
  const AppTheme._();

  static const Color _surface = Color(0xFFFAFAFC);
  static const Color _surfaceContainerLow = Color(0xFFF1F3F8);
  static const Color _surfaceContainer = Color(0xFFEAEEF6);
  static const Color _onSurface = Color(0xFF111827);
  static const Color _onSurfaceVariant = Color(0xFF4B5563);
  static const Color _primary = Color(0xFF1E40AF);
  static const Color _onPrimary = Color(0xFFFFFFFF);
  static const Color _error = Color(0xFFB91C1C);
  static const Color _onError = Color(0xFFFFFFFF);
  static const Color _outline = Color(0xFF6B7280);
  static const Color _outlineVariant = Color(0xFFCBD5E1);

  /// Light [ThemeData] tuned for >= 4.5:1 text and control contrast.
  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: _primary,
      onPrimary: _onPrimary,
      secondary: _primary,
      onSecondary: _onPrimary,
      error: _error,
      onError: _onError,
      surface: _surface,
      onSurface: _onSurface,
      onSurfaceVariant: _onSurfaceVariant,
      surfaceContainerLow: _surfaceContainerLow,
      surfaceContainer: _surfaceContainer,
      outline: _outline,
      outlineVariant: _outlineVariant,
    );

    final base = ThemeData(useMaterial3: true, colorScheme: colorScheme);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );

    return base.copyWith(
      scaffoldBackgroundColor: _surface,
      appBarTheme: const AppBarTheme(
        backgroundColor: _surface,
        foregroundColor: _onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: _surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
          backgroundColor: _primary,
          foregroundColor: _onPrimary,
          textStyle: base.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
          foregroundColor: _primary,
          side: const BorderSide(color: _outline),
          textStyle: base.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _surfaceContainerLow,
        labelStyle: const TextStyle(color: _onSurfaceVariant),
        errorStyle: const TextStyle(color: _error, fontWeight: FontWeight.w500),
        errorMaxLines: 2,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _error, width: 1.5),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: _onSurface,
        contentTextStyle: TextStyle(color: _surface),
      ),
      textTheme: base.textTheme.copyWith(
        labelMedium: base.textTheme.labelMedium?.copyWith(
          color: _onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
