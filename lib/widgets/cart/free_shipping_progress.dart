import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/utils/currency_formatter.dart';
import '../tech/tech_tag.dart';

class FreeShippingProgress extends StatelessWidget {
  final double currentSubtotal;
  final double threshold;

  const FreeShippingProgress({
    super.key,
    required this.currentSubtotal,
    this.threshold = 3000.0,
  });

  @override
  Widget build(BuildContext context) {
    final bool qualifies = currentSubtotal >= threshold;
    final double remaining = threshold - currentSubtotal;
    final double progress = (currentSubtotal / threshold).clamp(0.0, 1.0);

    final labelText = qualifies
        ? 'FREE DELIVERY UNLOCKED'
        : 'ADD ${CurrencyFormatter.format(remaining).toUpperCase()} MORE FOR FREE DELIVERY';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TechTag(
                label: labelText,
                variant: qualifies
                    ? TechTagVariant.success
                    : TechTagVariant.neutral,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: AppRadius.pillBorder,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: progress),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 4,
                backgroundColor: AppColors.border,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
