import 'package:flutter/material.dart';

/// The Sportify palette.
abstract final class SportifyColors {
  static const navy = Color(0xFF001F3E);
  static const cream = Color(0xFFF6F8EC);
  static const lime = Color(0xFFDBE64C);
  static const green = Color(0xFF74C465);
  static const darkGreen = Color(0xFF00804C);
  static const blue = Color(0xFF1E4990);
}

// shortcut: system font and light theme only, add Nunito and a dark scheme with the first polish pass
ThemeData buildTheme() {
  const scheme = ColorScheme.light(
    primary: SportifyColors.darkGreen,
    onPrimary: Colors.white,
    secondary: SportifyColors.blue,
    onSecondary: Colors.white,
    tertiary: SportifyColors.lime,
    onTertiary: SportifyColors.navy,
    surface: SportifyColors.cream,
    onSurface: SportifyColors.navy,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
    ),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
  );
}
