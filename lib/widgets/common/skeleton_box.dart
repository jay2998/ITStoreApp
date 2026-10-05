import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import 'shimmer_loading.dart';

class SkeletonBox extends StatelessWidget {
  final double? width;
  final double? height;
  final double borderRadius;
  final Color color;

  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 8,
    this.color = AppColors.borderLight,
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
