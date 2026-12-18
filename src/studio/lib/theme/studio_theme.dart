import 'package:flutter/material.dart';

/// 量潮课堂 Studio 视觉令牌。
///
/// 四类页面共用同一套色板，不再一个页面一套卡片语言。
class StudioColors {
  StudioColors._();

  static const background = Color(0xFFF7F8F7);
  static const surface = Color(0xFFFFFFFF);
  static const text = Color(0xFF202923);
  static const muted = Color(0xFF68756D);
  static const brand = Color(0xFF397A5A);
  static const divider = Color(0xFFE8EEE9);
}

/// Studio 全局主题：低饱和绿色强调、浅灰绿背景、白色内容表面。
ThemeData buildStudioTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: StudioColors.brand,
        brightness: Brightness.light,
      ).copyWith(
        primary: StudioColors.brand,
        onPrimary: Colors.white,
        surface: StudioColors.surface,
        onSurface: StudioColors.text,
        onSurfaceVariant: StudioColors.muted,
        outline: StudioColors.divider,
        outlineVariant: StudioColors.divider,
        surfaceContainerLowest: StudioColors.surface,
        surfaceContainerLow: StudioColors.surface,
        surfaceContainer: StudioColors.surface,
        surfaceContainerHigh: StudioColors.surface,
        surfaceContainerHighest: StudioColors.surface,
      );

  const radius = BorderRadius.all(Radius.circular(10));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: StudioColors.background,
    dividerColor: StudioColors.divider,
    cardTheme: CardThemeData(
      color: StudioColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: StudioColors.divider),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: StudioColors.background,
      foregroundColor: StudioColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: StudioColors.brand,
        foregroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: StudioColors.text,
        side: const BorderSide(color: StudioColors.divider),
        shape: const RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: StudioColors.brand,
        shape: const RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: StudioColors.surface,
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: StudioColors.divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: StudioColors.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: StudioColors.brand),
      ),
      isDense: true,
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: StudioColors.surface,
      selectedColor: StudioColors.brand.withValues(alpha: 0.12),
      side: const BorderSide(color: StudioColors.divider),
      shape: const RoundedRectangleBorder(borderRadius: radius),
      labelStyle: const TextStyle(fontSize: 13),
    ),
  );
}
