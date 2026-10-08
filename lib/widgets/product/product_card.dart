import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/ui_flags.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/utils/currency_formatter.dart';
import '../../models/product_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../theme/app_motion.dart';
import '../common/app_image.dart';
import '../common/app_snackbar.dart';
import '../common/skeleton_box.dart';
import '../tech/tech_tag.dart';

/// Hero tag shared by [ProductCard] and the product detail gallery so the
/// tapped card image flies into the detail screen.
String productImageHeroTag(ProductModel product) => 'pdp-image-${product.slug}';

class ProductCard extends StatelessWidget {
  final ProductModel product;
  final VoidCallback? onTap;
  final bool isListLayout;
  final String? heroTag;
  final Widget? footer;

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
              borderRadius: BorderRadius.circular(24),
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
    children: [
      _buildImageArea(wishlist, isWishlisted, cart),
      _buildDetails(context),
      ?footer,
    ],
  );

  Widget _buildListLayout(
    BuildContext context,
    WishlistProvider wishlist,
    CartProvider cart,
    bool isWishlisted,
  ) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 140,
        child: _buildImageArea(wishlist, isWishlisted, cart),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [_buildDetails(context), ?footer],
        ),
      ),
    ],
  );

  /// Square image tile: flat surfaceMuted fill, 16dp padding, no border, no shadow.
  /// Heart button top-right (40dp visual inside 48x48 hit area), add-to-bag button bottom-right (36dp visual inside 48x48 hit area).
  Widget _buildImageArea(
    WishlistProvider wishlist,
    bool isWishlisted,
    CartProvider cart,
  ) {
    final image = Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.all(Radius.circular(28)),
      ),
      child: AppImage(
        imageUrl: product.mainImage,
        fit: BoxFit.contain,
        memCacheWidth: 450,
        memCacheHeight: 450,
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
            size: 36,
          ),
        ),
      ),
    );

    return AspectRatio(
      aspectRatio: 1,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          if (heroTag == null) image else Hero(tag: heroTag!, child: image),
          Positioned(
            top: 0,
            right: 0,
            child: _WishlistHeartButton(
              product: product,
              wishlist: wishlist,
              isWishlisted: isWishlisted,
            ),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: _AddToBagButton(product: product, cart: cart),
          ),
        ],
      ),
    );
  }

  /// Fixed-height info block under the image with identical rows across cards.
  Widget _buildDetails(BuildContext context) {
    final category = product.categoryName;
    final hasCategory =
        showProductCategoryLabel &&
        category != null &&
        category.trim().isNotEmpty;

    final nameStyle = AppTypography.bodyMedium.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 1.2,
      color: AppColors.navy,
    );

    return SizedBox(
      height: 135,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. Price strip (fixed height ~32dp)
            Container(
              height: 32,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.tint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        CurrencyFormatter.format(product.price),
                        maxLines: 1,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  if (product.hasDiscount) ...[
                    const SizedBox(width: 4),
                    TechTag(
                      label: '-${product.discountPercentage}%',
                      variant: TechTagVariant.primary,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 2),
            // 2. Old price or empty space
            SizedBox(
              height: 15,
              child: product.hasDiscount
                  ? Text(
                      CurrencyFormatter.format(product.originalPrice),
                      maxLines: 1,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted,
                        decoration: TextDecoration.lineThrough,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 2),
            // 3. Category or spacing
            SizedBox(
              height: 15,
              child: hasCategory
                  ? Text(
                      category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 10,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 2),
            // 4. 2-line title name
            SizedBox(
              height: 32,
              child: Text(
                product.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: nameStyle,
              ),
            ),
            const SizedBox(height: 2),
            // 5. Rating row
            SizedBox(
              height: 18,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.star_rounded,
                    size: 13,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    product.rating.toStringAsFixed(1),
                    maxLines: 1,
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Heart button: 40dp visual inside 48x48 hit area, tooltips & semantics.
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
              child: GestureDetector(
                onTap: _handleTap,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    widget.isWishlisted
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 20,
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
    );
  }
}

/// Add-to-bag button: 36dp visual inside 48x48 hit area, tooltip & semantics 'Add to bag'.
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
            child: GestureDetector(
              onTap: isSoldOut ? null : _handleTap,
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSoldOut ? AppColors.surfaceMuted : AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: AnimatedSwitcher(
                  duration: appDuration(context, AppMotion.fast),
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: Icon(
                    _justAdded ? Icons.check_rounded : Icons.add_rounded,
                    key: ValueKey<bool>(_justAdded),
                    size: 20,
                    color: isSoldOut ? AppColors.textMuted : Colors.white,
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
