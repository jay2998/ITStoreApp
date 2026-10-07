import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// Draws four 12dp L-shaped corner ticks (1.5px stroke, primary colour, 12dp inset)
/// around its child.
class CornerBrackets extends StatelessWidget {
  final Widget child;
  final Color color;
  final double inset;
  final double bracketSize;
  final double strokeWidth;

  const CornerBrackets({
    super.key,
    required this.child,
    this.color = AppColors.primary,
    this.inset = 12.0,
    this.bracketSize = 12.0,
    this.strokeWidth = 1.5,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _CornerBracketsPainter(
                color: color,
                inset: inset,
                bracketSize: bracketSize,
                strokeWidth: strokeWidth,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CornerBracketsPainter extends CustomPainter {
  final Color color;
  final double inset;
  final double bracketSize;
  final double strokeWidth;

  const _CornerBracketsPainter({
    required this.color,
    required this.inset,
    required this.bracketSize,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;

    final double w = size.width;
    final double h = size.height;
    final double i = inset;
    final double s = bracketSize;

    // Top-Left L
    final topLeft = Path()
      ..moveTo(i, i + s)
      ..lineTo(i, i)
      ..lineTo(i + s, i);
    canvas.drawPath(topLeft, paint);

    // Top-Right L
    final topRight = Path()
      ..moveTo(w - i - s, i)
      ..lineTo(w - i, i)
      ..lineTo(w - i, i + s);
    canvas.drawPath(topRight, paint);

    // Bottom-Left L
    final bottomLeft = Path()
      ..moveTo(i, h - i - s)
      ..lineTo(i, h - i)
      ..lineTo(i + s, h - i);
    canvas.drawPath(bottomLeft, paint);

    // Bottom-Right L
    final bottomRight = Path()
      ..moveTo(w - i - s, h - i)
      ..lineTo(w - i, h - i)
      ..lineTo(w - i, h - i - s);
    canvas.drawPath(bottomRight, paint);
  }

  @override
  bool shouldRepaint(covariant _CornerBracketsPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.inset != inset ||
        oldDelegate.bracketSize != bracketSize ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
