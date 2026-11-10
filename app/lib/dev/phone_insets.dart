import 'package:flutter/widgets.dart';

// Measured on the iPhone 18 Pro simulator: 402 x 874 points, safe area 62 at the
// top (status bar and Dynamic Island) and 34 at the bottom (home indicator).
const _iphoneInsets = EdgeInsets.only(top: 62, bottom: 34);

/// For `MaterialApp.builder`. A browser has no notch, so Flutter reports no safe
/// area there. This makes the app see the iPhone's, so `SafeArea` keeps content
/// clear of the island and the home indicator drawn by the phone frame in
/// `web/index.html`. Development only: see `main_framed.dart`.
Widget phoneInsetsBuilder(BuildContext context, Widget? child) {
  final data = MediaQuery.of(context);
  return MediaQuery(
    data: data.copyWith(padding: _iphoneInsets, viewPadding: _iphoneInsets),
    child: child!,
  );
}
