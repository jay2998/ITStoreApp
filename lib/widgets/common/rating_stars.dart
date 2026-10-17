import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// Five-star rating row.
///
/// Purely decorative for screen readers: star glyphs carry no labels of their
/// own, so the whole row is announced once as "4.5 out of 5" instead of five
/// unlabelled icons. An interactive variant used to live here, but nothing
/// passed `onRatingChanged`, so it was removed rather than shipped as an
/// unreachable 14dp tap target.
class RatingStars extends StatelessWidget {
  final double rating;
  final double size;
  final Color color;

  const RatingStars({
    super.key,
    required this.rating,
    this.size = 14,
    this.color = AppColors.accentGold,
  });

  /// Spoken form of [rating]: "4.5", or "4" for whole numbers.
  static String spokenRating(double rating) =>
      rating == rating.roundToDouble()
      ? rating.round().toString()
      : rating.toString();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${spokenRating(rating)} out of 5',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(5, (index) {
          final starValue = index + 1;
          final isFilled = rating >= starValue;
          final isHalf = rating > index && rating < starValue;

          return Icon(
            isFilled
                ? Icons.star_rounded
                : (isHalf
                      ? Icons.star_half_rounded
                      : Icons.star_outline_rounded),
            size: size,
            color: (isFilled || isHalf)
                ? color
                // Empty stars used to be `Colors.black.withValues(alpha:
                // 0.15)` — untokened and near-invisible on dark surfaces.
                // The border hairline token reads as "empty" on every
                // background the app ships.
                : AppColors.border,
          );
        }),
      ),
    );
  }
}
