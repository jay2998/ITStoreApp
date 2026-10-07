import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

class RatingStars extends StatelessWidget {
  final double rating;
  final double size;
  final Color color;
  final ValueChanged<double>? onRatingChanged;

  const RatingStars({
    super.key,
    required this.rating,
    this.size = 14,
    this.color = AppColors.accentGold,
    this.onRatingChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final starValue = index + 1;
        final isFilled = rating >= starValue;
        final isHalf = rating > index && rating < starValue;

        Widget starIcon = Icon(
          isFilled
              ? Icons.star_rounded
              : (isHalf ? Icons.star_half_rounded : Icons.star_outline_rounded),
          size: size,
          color: (isFilled || isHalf)
              ? color
              : Colors.black.withValues(alpha: 0.15),
        );

        if (onRatingChanged != null) {
          return GestureDetector(
            onTap: () => onRatingChanged!(starValue.toDouble()),
            child: starIcon,
          );
        }
        return starIcon;
      }),
    );
  }
}
