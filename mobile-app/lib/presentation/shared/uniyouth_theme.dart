import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'uniyouth_motion.dart';

class UniYouthTheme {
  UniYouthTheme._();

  static const primary = Color(0xFF2459D4);
  static const navy = Color(0xFF152649);
  static const teal = Color(0xFF087F83);
  static const canvas = Color(0xFFF5F7FC);
  static const ink = Color(0xFF1E293B);
  static const muted = Color(0xFF4E6080);
  static const line = Color(0xFFE2E8F0);
  static const primaryLight = Color(0xFFEAF0FF);
  static const success = Color(0xFF137846);
  static const danger = Color(0xFFBA2538);
  static const mintSurface = Color(0xFFE7F8F3);
  static const lilacSurface = Color(0xFFF0EAFF);
  static const skySurface = Color(0xFFE8F7FD);
  static const violet = Color(0xFF6639A8);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: primary).copyWith(
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: primaryLight,
      secondary: teal,
      surface: Colors.white,
      onSurface: ink,
      onSurfaceVariant: muted,
      outlineVariant: line,
      error: danger,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    final panelShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: line),
    );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: line),
    );
    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: UniYouthPageTransitions(),
          TargetPlatform.windows: UniYouthPageTransitions(),
          TargetPlatform.linux: UniYouthPageTransitions(),
          TargetPlatform.fuchsia: UniYouthPageTransitions(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      dividerColor: line,
      textTheme: base.textTheme.copyWith(
        headlineSmall: const TextStyle(
          color: ink,
          fontSize: 26,
          fontWeight: FontWeight.w700,
          letterSpacing: -.6,
        ),
        titleLarge: const TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        bodyMedium: const TextStyle(color: ink, height: 1.4, fontSize: 14),
        labelLarge: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        shape: panelShape,
        margin: EdgeInsets.zero,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(shape: panelShape),
      bottomSheetTheme: const BottomSheetThemeData(
        showDragHandle: true,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        enabledBorder: fieldBorder,
        border: fieldBorder,
        focusedBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: primary, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: controlShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: controlShape,
          side: const BorderSide(color: line),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: primaryLight,
        contentTextStyle: TextStyle(color: ink),
        actionTextColor: primary,
      ),
    );
  }
}
