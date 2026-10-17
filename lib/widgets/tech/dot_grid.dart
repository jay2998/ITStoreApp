import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// Non-interactive CustomPaint widget that draws a regular grid of 1.5dp dots
/// spaced 16dp apart in a given colour at a given opacity.
///
/// Wrapped in [RepaintBoundary] so canvas repaints are cached.
class DotGrid extends StatelessWidget {
  final Color color;
  final double opacity;
  final double dotRadius;
  final double spacing;

  const DotGrid({
    super.key,
    this.color = AppColors.primary,
    this.opacity = 0.08,
    this.dotRadius = 0.75, // 1.5dp diameter
    this.spacing = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    final gridColor = color;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _DotGridPainter(
            color: gridColor.withValues(alpha: opacity),
            dotRadius: dotRadius,
            spacing: spacing,
          ),
        ),
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  final Color color;
  final double dotRadius;
  final double spacing;

  const _DotGridPainter({
    required this.color,
    required this.dotRadius,
    required this.spacing,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (spacing <= 0) return;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    for (double x = spacing / 2; x < size.width; x += spacing) {
      for (double y = spacing / 2; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), dotRadius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.dotRadius != dotRadius ||
        oldDelegate.spacing != spacing;
  }
}
