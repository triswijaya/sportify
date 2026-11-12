import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The brand gradient behind the sign-in screens: navy at the top left, through blue and green, to lime at
/// the bottom right. Four layers, drawn the way a CSS stack of gradients is: the first listed ends up on top.
class BrandBackground extends StatelessWidget {
  const BrandBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: const _BrandPainter(), child: child);
}

class _BrandPainter extends CustomPainter {
  const _BrandPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 110 degrees: pointing right and a little down. The line is as long as the box needs to be covered.
    const angle = 110 * math.pi / 180;
    final dir = Offset(math.sin(angle), -math.cos(angle));
    final length = (size.width * math.sin(angle)).abs() + (size.height * math.cos(angle)).abs();
    final center = rect.center;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: const [Color(0xFF001F3E), Color(0xFF102F64), Color(0xFF00724B), Color(0xFF74C465), Color(0xFFDBE64C)],
          stops: const [0, 0.27, 0.60, 0.82, 1],
        ).createShader(Rect.fromPoints(center - dir * (length / 2), center + dir * (length / 2))),
    );

    void glow(Offset at, List<Color> colors, List<double> stops) {
      // A CSS circle reaches out to the farthest corner by default.
      final radius = [
        rect.topLeft,
        rect.topRight,
        rect.bottomLeft,
        rect.bottomRight,
      ].map((corner) => (corner - at).distance).reduce(math.max);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: colors,
            stops: stops,
          ).createShader(Rect.fromCircle(center: at, radius: radius)),
      );
    }

    glow(Offset(0, size.height * 0.18), const [Color(0xD9001F3E), Color(0x00001F3E)], const [0, 0.55]);
    glow(
      Offset(size.width * 0.40, size.height * 0.55),
      const [Color(0xAD00804C), Color(0x521E4990), Color(0x0000804C)],
      const [0, 0.44, 0.70],
    );
    glow(
      Offset(size.width, size.height),
      const [Color(0xEBDBE64C), Color(0xD174C465), Color(0x8C00804C), Color(0x0000804C)],
      const [0, 0.26, 0.50, 0.72],
    );
  }

  @override
  bool shouldRepaint(_BrandPainter oldDelegate) => false;
}
