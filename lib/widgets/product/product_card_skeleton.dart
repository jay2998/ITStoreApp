import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../common/shimmer_loading.dart';

class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => ShimmerLoading(
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Builder(
              builder: (context) => Container(color: ShimmerPulse.of(context)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ShimmerBox(width: 72, height: 10, borderRadius: 4),
                  const SizedBox(height: AppSpacing.sm),
                  const ShimmerBox(
                    width: double.infinity,
                    height: 14,
                    borderRadius: 4,
                  ),
                  const SizedBox(height: 5),
                  const ShimmerBox(width: 90, height: 14, borderRadius: 4),
                  const Spacer(),
                  Row(
                    children: const [
                      Expanded(
                        child: ShimmerBox(
                          width: 80,
                          height: 20,
                          borderRadius: 4,
                        ),
                      ),
                      SizedBox(width: AppSpacing.sm),
                      ShimmerBox(width: 48, height: 48, borderRadius: 24),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
