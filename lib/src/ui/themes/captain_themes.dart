import 'package:flutter/material.dart';

import '../../models/app_theme.dart';

class CaptainThemes {
  const CaptainThemes._();

  static ThemeData themeData(AppTheme theme) {
    return switch (theme) {
      AppTheme.ibmLight => _build(
        brightness: Brightness.light,
        primary: const Color(0xFF0F62FE),
        surface: const Color(0xFFF4F4F4),
        background: Colors.white,
        fontFamily: 'IBM Plex Sans',
      ),
      AppTheme.ibmDark => _build(
        brightness: Brightness.dark,
        primary: const Color(0xFF78A9FF),
        surface: const Color(0xFF262626),
        background: const Color(0xFF161616),
        fontFamily: 'IBM Plex Sans',
      ),
      AppTheme.ubuntuLight => _build(
        brightness: Brightness.light,
        primary: const Color(0xFFE95420),
        surface: const Color(0xFFF7F5F2),
        background: Colors.white,
        fontFamily: 'Ubuntu',
      ),
      AppTheme.ubuntuDark => _build(
        brightness: Brightness.dark,
        primary: const Color(0xFFFF7A3D),
        surface: const Color(0xFF2C001E),
        background: const Color(0xFF111111),
        fontFamily: 'Ubuntu',
      ),
    };
  }

  static ThemeData _build({
    required Brightness brightness,
    required Color primary,
    required Color surface,
    required Color background,
    required String fontFamily,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      primary: primary,
      surface: surface,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme.copyWith(surface: surface),
      scaffoldBackgroundColor: background,
      fontFamily: fontFamily,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        isDense: true,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        selectedIconTheme: IconThemeData(color: primary),
        selectedLabelTextStyle: TextStyle(
          color: primary,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}
