import 'package:flutter/material.dart';

import 'theme.dart';

const _card = Color(0xFF0D2A4A);
const _cream = SportifyColors.cream;
const _red = Color(0xFFF87171);

/// The colours of a dialog or sheet over the navy pages: a navy card, cream text, lime and green for actions.
ThemeData popupTheme(BuildContext context) {
  final base = Theme.of(context);
  const scheme = ColorScheme.dark(
    primary: SportifyColors.lime,
    onPrimary: SportifyColors.navy,
    secondary: SportifyColors.green,
    onSecondary: SportifyColors.navy,
    surface: _card,
    onSurface: _cream,
    error: _red,
    onError: SportifyColors.navy,
  );
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: 1.5),
  );
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: _card,
    textTheme: base.textTheme.apply(bodyColor: _cream, displayColor: _cream),
    dialogTheme: DialogThemeData(
      backgroundColor: _card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.13)),
      ),
      titleTextStyle: const TextStyle(color: _cream, fontSize: 17, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: _cream.withValues(alpha: 0.8), fontSize: 14, height: 1.45),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: SportifyColors.lime,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: SportifyColors.green,
        foregroundColor: SportifyColors.navy,
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: const Color(0x73000F26),
      hintStyle: TextStyle(color: _cream.withValues(alpha: 0.35)),
      border: border(Colors.white.withValues(alpha: 0.10)),
      enabledBorder: border(Colors.white.withValues(alpha: 0.10)),
      focusedBorder: border(SportifyColors.lime.withValues(alpha: 0.6)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white.withValues(alpha: 0.07),
      selectedColor: SportifyColors.green.withValues(alpha: 0.16),
      checkmarkColor: _cream,
      showCheckmark: false,
      labelStyle: TextStyle(color: _cream.withValues(alpha: 0.75), fontSize: 13, fontWeight: FontWeight.w600),
      secondaryLabelStyle: const TextStyle(color: _cream, fontSize: 13, fontWeight: FontWeight.w600),
      side: BorderSide(color: Colors.white.withValues(alpha: 0.12), width: 1.5),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: SportifyColors.lime),
  );
}

/// A dialog in the dark colours of the page.
Future<T?> showDarkDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) => showDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  builder: (inner) => Theme(
    data: popupTheme(inner),
    child: Builder(builder: builder),
  ),
);

/// A sheet from the bottom in the dark colours of the page.
Future<T?> showDarkSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: isScrollControlled,
  showDragHandle: true,
  backgroundColor: _card,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  builder: (inner) => Theme(
    data: popupTheme(inner),
    child: Builder(builder: builder),
  ),
);
