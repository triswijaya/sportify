import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A short notice that floats above the bottom bar instead of under it. On a wide screen it stays as wide as
/// a phone, in the middle, instead of stretching across the whole window.
void showNotice(BuildContext context, String text) {
  final width = MediaQuery.sizeOf(context).width;
  final side = math.max(20.0, (width - 520) / 2);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(side, 0, side, 112),
      ),
    );
}
