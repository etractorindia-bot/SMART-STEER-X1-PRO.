import 'package:flutter/material.dart';

class RtColors {
  static const navy = Color(0xFF101412);
  static const panel = Color(0xFF1B2420);
  static const panelBorder = Color(0xFF45554C);
  static const blue = Color(0xFF76ED52);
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
    secondary: const Color(0xFFFFC857),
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
      backgroundColor: Color(0xFF151D19),
      foregroundColor: Colors.white,
      elevation: 0,
      toolbarHeight: 56,
    ),
    cardTheme: CardThemeData(
      color: RtColors.panel,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: RtColors.panelBorder),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: RtColors.blue,
      linearTrackColor: RtColors.panelBorder,
      linearMinHeight: 8,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      isDense: true,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
    ),
  );
}
