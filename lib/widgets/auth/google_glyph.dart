import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Official-style four-colour "G" mark drawn with arcs, so no image asset or
/// extra package is needed. Purely decorative.
class GoogleGlyph extends StatelessWidget {
  final double size;

  const GoogleGlyph({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    // Decorative only — the button label already announces
    // "Continue with Google", so keep the glyph out of the semantics tree.
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _GoogleGlyphPainter()),
      ),
    );
  }
}

class _GoogleGlyphPainter extends CustomPainter {
  static const Color _blue = Color(0xFF4285F4);
  static const Color _red = Color(0xFFEA4335);
  static const Color _yellow = Color(0xFFFBBC05);
  static const Color _green = Color(0xFF34A853);

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.shortestSide * 0.2;
    final radius = (size.shortestSide - strokeWidth) / 2;
    final center = size.center(Offset.zero);
    final circle = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Flutter angles: 0 rad points right and positive angles run clockwise.
    void arc(double startDegrees, double sweepDegrees, Color color) {
      paint.color = color;
      canvas.drawArc(
        circle,
        startDegrees * math.pi / 180,
        sweepDegrees * math.pi / 180,
        false,
        paint,
      );
    }

    arc(180, 90, _red); // top-left
    arc(90, 90, _yellow); // bottom-left
    arc(45, 45, _green); // bottom
    arc(300, 90, _blue); // bottom-right, right, top-right

    // The crossbar that turns the ring into a "G".
    paint.color = _blue;
    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(size.width, center.dy),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _GoogleGlyphPainter oldDelegate) => false;
}
