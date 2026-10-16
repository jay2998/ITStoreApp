import 'package:flutter/material.dart';

import 'shimmer_loading.dart';

/// A single skeleton tile.
///
/// Wraps [ShimmerBox] in [ShimmerLoading]; when an outer pulse already sweeps
/// this subtree (any `ShimmerLoading` section above), the nested box skips its
/// own ticker and simply inherits the parent's pulse colour, so a ten-box
/// skeleton still runs exactly one animation.
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double? height;
  final double borderRadius;
  final Color? color;

  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 8,
    this.color,
  });

  @override
  Widget build(BuildContext context) => ShimmerLoading(
    child: ShimmerBox(
      width: width,
      height: height,
      borderRadius: borderRadius,
      color: color,
    ),
  );
}
