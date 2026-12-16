import 'package:flutter/material.dart';

class RtColors {
  static const navy = Color(0xFF07182E);
  static const panel = Color(0xFF0D2442);
  static const panelBorder = Color(0xFF1C3A60);
  static const blue = Color(0xFF008ACB);
  static const red = Color(0xFFE0262B);
  static const amber = Color(0xFFFFB300);
  static const soil = Color(0xFF3B2F22);
  static const crop = Color(0xFF2E5B34);
  static const headland = Color(0xFF24452A);
  static const swath = Color(0xFF9BE15D);
  static const ok = Color(0xFF4CD07D);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: RtColors.blue,
    brightness: Brightness.dark,
  ).copyWith(
    primary: RtColors.blue,
    secondary: RtColors.red,
    surface: RtColors.panel,
    error: const Color(0xFFFF6B6B),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    // Bundled so the app looks the same offline, in the field and in a browser.
    fontFamily: 'Roboto',
    fontFamilyFallback: const ['NotoSansDevanagari', 'DejaVuSymbols'],
    scaffoldBackgroundColor: RtColors.navy,
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF0A1F3A),
      foregroundColor: Colors.white,
      elevation: 0,
      toolbarHeight: 52,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      isDense: true,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
    ),
  );
}
