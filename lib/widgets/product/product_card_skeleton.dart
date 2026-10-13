import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../common/shimmer_loading.dart';
import 'product_card.dart';

/// Loading placeholder that mirrors [ProductCard]'s grid layout: a pulsing
/// image tile on top and a fixed-height body of text bars below.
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
            aspectRatio: ProductCard.imageAspectRatio,
            child: Builder(
              builder: (context) => Container(color: ShimmerPulse.of(context)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ShimmerBox(
                    width: double.infinity,
                    height: 12,
                    borderRadius: 4,
                  ),
                  const SizedBox(height: 4),
                  const ShimmerBox(width: 80, height: 12, borderRadius: 4),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      ShimmerBox(width: 60, height: 14, borderRadius: 4),
                      ShimmerBox(width: 32, height: 14, borderRadius: 8),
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
