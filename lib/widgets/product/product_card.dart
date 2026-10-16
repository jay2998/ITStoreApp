import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../models/product_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../theme/app_motion.dart';
import '../common/app_image.dart';
import '../common/app_snackbar.dart';
import '../common/skeleton_box.dart';

/// Sentence case for card titles: capitalise the first letter and keep the
/// rest untouched so brands and model numbers (`MacBook`, `S24`, `WH-1000XM5`)
/// survive the transform.
String productCardTitle(String title) {
  final trimmed = title.trim();
  if (trimmed.isEmpty) return title;
  return trimmed[0].toUpperCase() + trimmed.substring(1);
}

/// Parses a `#RGB`/`#RRGGBB`/`#AARRGGBB` colour string, or null when invalid.
Color? parseSwatchColor(String value) {
  var hex = value.trim().replaceFirst('#', '');
  if (hex.isEmpty) return null;
  if (hex.length == 3) {
    hex = '${hex[0]}${hex[0]}${hex[1]}${hex[1]}${hex[2]}${hex[2]}';
  }
  if (hex.length == 6) hex = 'FF$hex';
  if (hex.length != 8) return null;
  final parsed = int.tryParse(hex, radix: 16);
  return parsed == null ? null : Color(parsed);
}

/// Hero tag shared by [ProductCard] and the product detail gallery so the
/// tapped card image flies into the detail screen.
String productImageHeroTag(ProductModel product) => 'pdp-image-${product.slug}';

class ProductCard extends StatelessWidget {
  final ProductModel product;
  final VoidCallback? onTap;
  final bool isListLayout;
  final String? heroTag;
  final Widget? footer;

  /// Tighter image aspect ratio for grid cells.
  static const double imageAspectRatio = 1.0;

  /// Fixed height of the info block under a grid image.
  static const double gridDetailsExtent = 74.0;

  const ProductCard({
    super.key,
    required this.product,
    this.onTap,
    this.isListLayout = false,
    this.heroTag,
    this.footer,
  });

  @override
  Widget build(BuildContext context) =>
      Consumer2<WishlistProvider, CartProvider>(
        builder: (context, wishlist, cart, _) {
          final isWishlisted = wishlist.isWishlisted(product.slug);
          return Semantics(
            button: true,
            container: true,
            child: Material(
              color: AppColors.surface,
              borderRadius: AppRadius.xlBorder,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: isListLayout
                    ? _buildListLayout(context, wishlist, cart, isWishlisted)
                    : _buildGridLayout(context, wishlist, cart, isWishlisted),
              ),
            ),
          );
        },
      );

  Widget _buildGridLayout(
    BuildContext context,
    WishlistProvider wishlist,
    CartProvider cart,
    bool isWishlisted,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      _buildImageArea(wishlist, isWishlisted, cart),
      _buildDetails(),
      ?footer,
    ],
  );

  Widget _buildListLayout(
    BuildContext context,
    WishlistProvider wishlist,
    CartProvider cart,
    bool isWishlisted,
  ) {
    final tag = heroTag ?? productImageHeroTag(product);

    final imageWidget = Container(
      width: 96,
      height: 96,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEAF3FB), Color(0xFFF8FBFE)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: AppImage(
        imageUrl: product.mainImage,
        fit: BoxFit.contain,
        memCacheWidth: 250,
        memCacheHeight: 250,
        placeholder: (context, url) => const SkeletonBox(
          width: double.infinity,
          height: double.infinity,
          borderRadius: 12,
          color: AppColors.surfaceMuted,
        ),
        errorWidget: (context, url, error) => const Center(
          child: Icon(
            Icons.devices_other_rounded,
            color: AppColors.textMuted,
            size: 28,
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Fixed 96x96 image tile with Hero tag
          Hero(tag: tag, child: imageWidget),
          const SizedBox(width: 12),

          // Title & Rating Column
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  productCardTitle(product.title),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMedium.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 6),
                _buildRatingChip(),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Price & Controls Column
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                CurrencyFormatter.format(product.price),
                maxLines: 1,
                style: AppTextStyles.price.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _WishlistHeartButton(
                    product: product,
                    wishlist: wishlist,
                    isWishlisted: isWishlisted,
                  ),
                  _AddToBagButton(product: product, cart: cart),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Tighter 1:1 square image tile with #EAF3FB to #F8FBFE gradient.
  Widget _buildImageArea(
    WishlistProvider wishlist,
    bool isWishlisted,
    CartProvider cart,
  ) {
    final tag = heroTag ?? productImageHeroTag(product);

    final imageWidget = Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEAF3FB), Color(0xFFF8FBFE)],
        ),
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
      child: AppImage(
        imageUrl: product.mainImage,
        fit: BoxFit.contain,
        memCacheWidth: 400,
        memCacheHeight: 400,
        placeholder: (context, url) => const SkeletonBox(
          width: double.infinity,
          height: double.infinity,
          borderRadius: 16,
          color: AppColors.surfaceMuted,
        ),
        errorWidget: (context, url, error) => const Center(
          child: Icon(
            Icons.devices_other_rounded,
            color: AppColors.textMuted,
            size: 32,
          ),
        ),
      ),
    );

    return AspectRatio(
      aspectRatio: imageAspectRatio,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          Hero(tag: tag, child: imageWidget),
          if (product.isSoldOut) const _SoldOutOverlay(),
          Positioned(
            top: 2,
            right: 2,
            child: _WishlistHeartButton(
              product: product,
              wishlist: wishlist,
              isWishlisted: isWishlisted,
            ),
          ),
          Positioned(
            bottom: 2,
            right: 2,
            child: _AddToBagButton(product: product, cart: cart),
          ),
        ],
      ),
    );
  }

  /// Fixed-height info block under the image: 2-line title, bold price and rating chip on same row, and swatches.
  Widget _buildDetails() {
    return SizedBox(
      height: gridDetailsExtent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. Two-line sentence-case title
            SizedBox(
              height: 32,
              child: Text(
                productCardTitle(product.title),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyMedium.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  color: AppColors.navy,
                ),
              ),
            ),
            const SizedBox(height: 2),

            // 2. Bold Price and Rating Chip on the same row
            SizedBox(
              height: 20,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        CurrencyFormatter.format(product.price),
                        maxLines: 1,
                        style: AppTextStyles.price.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _buildRatingChip(),
                ],
              ),
            ),
            const SizedBox(height: 2),

            // 3. Colour swatches row
            SizedBox(
              height: 14,
              child: product.colors.isEmpty
                  ? null
                  : _ColorSwatchRow(colors: product.colors),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRatingChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 12, color: AppColors.primary),
          const SizedBox(width: 2),
          Text(
            product.rating.toStringAsFixed(1),
            style: AppTypography.bodySmall.copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dimmed overlay shown over a sold-out product image, with a pill badge.
class _SoldOutOverlay extends StatelessWidget {
  const _SoldOutOverlay();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.32),
        borderRadius: const BorderRadius.all(Radius.circular(20)),
      ),
      alignment: Alignment.center,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.onPrimary.withValues(alpha: 0.94),
          borderRadius: AppRadius.pillBorder,
        ),
        child: Text(
          'Sold out',
          maxLines: 1,
          style: AppTextStyles.caption.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.navy,
            height: 1.1,
          ),
        ),
      ),
    ),
  );
}

/// A row of 12dp colour circles. The selected swatch carries a navy ring.
class _ColorSwatchRow extends StatefulWidget {
  final List<String> colors;

  const _ColorSwatchRow({required this.colors});

  @override
  State<_ColorSwatchRow> createState() => _ColorSwatchRowState();
}

class _ColorSwatchRowState extends State<_ColorSwatchRow> {
  static const int _maxSwatches = 5;

  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors.take(_maxSwatches).toList(growable: false);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < colors.length; i++)
          Semantics(
            button: true,
            selected: i == _selected,
            label: 'Colour ${i + 1}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _selected = i),
              child: Container(
                width: 16,
                height: 16,
                margin: const EdgeInsets.only(right: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: i == _selected ? AppColors.navy : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: parseSwatchColor(colors[i]) ?? AppColors.border,
                    border: Border.all(color: AppColors.border, width: 0.5),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Heart button: scale-bounce on toggle, 48x48 tap target.
class _WishlistHeartButton extends StatefulWidget {
  final ProductModel product;
  final WishlistProvider wishlist;
  final bool isWishlisted;

  const _WishlistHeartButton({
    required this.product,
    required this.wishlist,
    required this.isWishlisted,
  });

  @override
  State<_WishlistHeartButton> createState() => _WishlistHeartButtonState();
}

class _WishlistHeartButtonState extends State<_WishlistHeartButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: AppMotion.slow,
  );

  late final Animation<double> _scale = appBounceTween().animate(_bounce);

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  void _handleTap() {
    HapticFeedback.selectionClick();
    if (appAnimationsEnabled(context)) {
      _bounce.forward(from: 0);
    }
    widget.wishlist.toggleWishlist(widget.product);
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.isWishlisted
        ? 'Remove from wishlist'
        : 'Add to wishlist';

    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: ScaleTransition(
              scale: _scale,
              child: Material(
                color: AppColors.onPrimary.withValues(alpha: 0.92),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _handleTap,
                  child: Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    child: Icon(
                      widget.isWishlisted
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 18,
                      color: widget.isWishlisted
                          ? AppColors.primary
                          : AppColors.navy,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Add-to-bag button: touch ripple and check-mark morph on add, 48x48 tap target.
class _AddToBagButton extends StatefulWidget {
  final ProductModel product;
  final CartProvider cart;

  const _AddToBagButton({required this.product, required this.cart});

  @override
  State<_AddToBagButton> createState() => _AddToBagButtonState();
}

class _AddToBagButtonState extends State<_AddToBagButton> {
  bool _justAdded = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  void _handleTap() async {
    if (widget.product.isSoldOut) return;

    HapticFeedback.selectionClick();

    final success = await widget.cart.addToCart(widget.product.id, quantity: 1);
    if (!mounted) return;

    if (success) {
      AppSnackbar.success(context, '${widget.product.title} added to bag');

      setState(() => _justAdded = true);
      _resetTimer?.cancel();
      _resetTimer = Timer(AppMotion.confirmation, () {
        if (mounted) setState(() => _justAdded = false);
      });
    } else {
      AppSnackbar.error(
        context,
        widget.cart.errorMessage ?? 'Could not add product to bag.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSoldOut = widget.product.isSoldOut;
    const label = 'Add to bag';

    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Material(
              color: isSoldOut ? AppColors.surfaceMuted : AppColors.primary,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: isSoldOut ? null : _handleTap,
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  child: AnimatedSwitcher(
                    duration: appDuration(context, AppMotion.fast),
                    transitionBuilder: (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                    child: Icon(
                      _justAdded ? Icons.check_rounded : Icons.add_rounded,
                      key: ValueKey<bool>(_justAdded),
                      size: 18,
                      color: isSoldOut
                          ? AppColors.textMuted
                          : AppColors.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
