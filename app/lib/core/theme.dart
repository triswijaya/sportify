import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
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

/// The font the app asks for. Apple's own system font (San Francisco) is what the design uses and is already
/// there on iPhone, so nothing is named; elsewhere Inter, the closest free match, is bundled.
String? fontFamilyFor(TargetPlatform platform) => switch (platform) {
  TargetPlatform.iOS || TargetPlatform.macOS => null,
  _ => 'Inter',
};

// shortcut: light scheme only; the screens paint their own navy, so the theme stays the base for dialogs and pickers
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
    fontFamily: fontFamilyFor(defaultTargetPlatform),
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(backgroundColor: scheme.surface, foregroundColor: scheme.onSurface, elevation: 0),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
  );
}
