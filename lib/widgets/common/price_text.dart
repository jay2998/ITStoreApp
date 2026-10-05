import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/utils/currency_formatter.dart';
import 'status_chip.dart';

class PriceText extends StatelessWidget {
  final double price;
  final double? oldPrice;
  final int? discountPercentage;

  const PriceText({
    super.key,
    required this.price,
    this.oldPrice,
    this.discountPercentage,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        CurrencyFormatter.format(price),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.price.copyWith(color: AppColors.textPrimary),
      ),
      if (oldPrice != null)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                CurrencyFormatter.format(oldPrice),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.priceOriginal.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ),
            if (discountPercentage != null) ...[
              const SizedBox(width: 4),
              StatusChip(
                label: '$discountPercentage% OFF',
                tone: StatusChipTone.sale,
                compact: true,
              ),
            ],
          ],
        ),
    ],
  );
}
