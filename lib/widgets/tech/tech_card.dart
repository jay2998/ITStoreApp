import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import 'dot_grid.dart';

/// Container with radius 24, 1px border, and an optional DotGrid background at 8% opacity.
class TechCard extends StatelessWidget {
  final Widget child;
  final bool showDotGrid;
  final EdgeInsetsGeometry? padding;
  final Color backgroundColor;
  final Color borderColor;
  final double borderRadius;
  final VoidCallback? onTap;

  const TechCard({
    super.key,
    required this.child,
    this.showDotGrid = true,
    this.padding = const EdgeInsets.all(16.0),
    this.backgroundColor = AppColors.surface,
    this.borderColor = AppColors.border,
    this.borderRadius = 24.0,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(borderRadius),
      side: BorderSide(color: borderColor, width: 1.0),
    );

    final content = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Stack(
        children: [
          if (showDotGrid)
            const Positioned.fill(
              child: DotGrid(
                opacity: 0.08,
                color: AppColors.primary,
              ),
            ),
          Padding(
            padding: padding ?? EdgeInsets.zero,
            child: child,
          ),
        ],
      ),
    );

    return Material(
      color: backgroundColor,
      shape: cardShape,
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(borderRadius),
              child: content,
            )
          : content,
    );
  }
}
