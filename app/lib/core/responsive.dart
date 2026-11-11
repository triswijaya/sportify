import 'dart:math';

import 'package:flutter/widgets.dart';

/// How much room the app has, by the Material breakpoints: a phone, a large phone in landscape or a small
/// tablet, and a big tablet or a window.
enum WindowClass { compact, medium, expanded }

WindowClass windowClassFor(double width) => switch (width) {
  < 600 => WindowClass.compact,
  < 840 => WindowClass.medium,
  _ => WindowClass.expanded,
};

extension WindowContext on BuildContext {
  WindowClass get windowClass => windowClassFor(MediaQuery.sizeOf(this).width);
}

/// Content stops growing at this width, so a tablet or a window shows the same comfortable column
/// width with margins, not text lines the length of the screen.
const contentMaxWidth = 1040.0;

/// How many tiles of at least [minTile] fit in [width], at least 1 and at most [cap].
int columnsFor(double width, {required double minTile, int cap = 4}) => max(1, min(cap, (width / minTile).floor()));

/// A height for something with text in it, grown when the person has chosen larger text so nothing is
/// clipped, but capped so one card cannot fill the screen. Smaller text keeps [base] (a tap target
/// must not shrink).
double scaledExtent(double base, double textScale) => base * textScale.clamp(1.0, 1.7);
