import 'package:flutter/material.dart';

import 'shimmer_loading.dart';

/// Banner skeleton loader for Home and Shop header
class BannerSkeleton extends StatelessWidget {
  final double height;
  final double borderRadius;

  const BannerSkeleton({super.key, this.height = 460, this.borderRadius = 0});

  @override
  Widget build(BuildContext context) {
    return ShimmerLoading(
      child: Builder(
        builder: (context) => Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            color: ShimmerPulse.of(context),
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      ),
    );
  }
}
