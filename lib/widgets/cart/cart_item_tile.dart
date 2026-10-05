import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../models/cart_model.dart';
import '../../theme/app_spacing.dart';

class CartItemTile extends StatelessWidget {
  final CartItemModel item;
  final ValueChanged<int> onQuantityChanged;
  final VoidCallback onRemove;

  const CartItemTile({
    super.key,
    required this.item,
    required this.onQuantityChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Stack(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildImageTile(),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The right padding keeps the title clear of the delete
                    // control, which floats over the card corner so it does
                    // not steal width from the quantity and line total row.
                    Padding(
                      padding: const EdgeInsets.only(right: 44),
                      child: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.navy,
                          height: 1.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      CurrencyFormatter.format(item.price),
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        _buildStepper(),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            CurrencyFormatter.format(item.itemTotal),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Positioned(top: -4, right: -4, child: _buildDeleteButton()),
        ],
      ),
    );
  }

  Widget _buildImageTile() {
    return Container(
      width: 76,
      height: 76,
      padding: const EdgeInsets.all(8),
      decoration: const BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: CachedNetworkImage(
          imageUrl: item.resolvedImage,
          fit: BoxFit.contain,
          memCacheWidth: 240,
          placeholder: (context, url) => const Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
          ),
          errorWidget: (context, url, error) => const Center(
            child: Icon(
              Icons.devices_other_rounded,
              color: AppColors.textMuted,
              size: 28,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeleteButton() => IconButton(
    tooltip: 'Remove ${item.title}',
    onPressed: onRemove,
    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    padding: EdgeInsets.zero,
    style: IconButton.styleFrom(
      foregroundColor: AppColors.textMuted,
      shape: const CircleBorder(),
    ),
    icon: const Icon(Icons.delete_outline_rounded, size: 22),
  );

  Widget _buildStepper() {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepperControl(
            icon: Icons.remove_rounded,
            tooltip: 'Decrease quantity',
            onPressed: () {
              HapticFeedback.selectionClick();
              onQuantityChanged(item.quantity - 1);
            },
          ),
          SizedBox(
            width: 24,
            child: Text(
              '${item.quantity}',
              textAlign: TextAlign.center,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _stepperControl(
            icon: Icons.add_rounded,
            tooltip: 'Increase quantity',
            onPressed: () {
              HapticFeedback.selectionClick();
              onQuantityChanged(item.quantity + 1);
            },
          ),
        ],
      ),
    );
  }

  Widget _stepperControl({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) => SizedBox(
    width: 40,
    height: 44,
    child: IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
      style: IconButton.styleFrom(
        minimumSize: const Size(36, 36),
        maximumSize: const Size(40, 44),
        foregroundColor: AppColors.navy,
        shape: const CircleBorder(),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      icon: Icon(icon, size: 18),
    ),
  );
}
