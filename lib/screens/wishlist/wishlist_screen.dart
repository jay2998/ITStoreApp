import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../models/product_model.dart';
import '../../providers/wishlist_provider.dart';
import '../../providers/cart_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/navigation/app_nav_bar.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/common/error_state.dart';
import '../../widgets/product/product_card.dart';
import '../../widgets/product/product_card_skeleton.dart';
import '../../widgets/navigation/app_tabs.dart';
import '../shop/product_detail_screen.dart';

class WishlistScreen extends StatefulWidget {
  final VoidCallback onNavigateToShop;
  final void Function(AppTab)? onNavigateTab;
  final bool isActive;

  const WishlistScreen({
    super.key,
    required this.onNavigateToShop,
    this.onNavigateTab,
    this.isActive = true,
  });

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  bool _isScreenEntering = true;

  /// Drives the top bar's bottom border.
  final ValueNotifier<bool> _scrolledUnder = ValueNotifier<bool>(false);

  /// Slugs with a move-to-bag request currently in flight.
  final Set<String> _movingSlugs = <String>{};

  /// Title of the last product that reached the bag, cleared on a timer.
  String? _addedTitle;

  @override
  void initState() {
    super.initState();
    _triggerScreenShimmer();
  }

  @override
  void didUpdateWidget(covariant WishlistScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _triggerScreenShimmer();
    }
  }

  @override
  void dispose() {
    _scrolledUnder.dispose();
    super.dispose();
  }

  void _triggerScreenShimmer() {
    if (mounted) {
      setState(() => _isScreenEntering = true);
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          setState(() => _isScreenEntering = false);
        }
      });
    }
  }

  Future<void> _moveToBag(
    ProductModel product,
    WishlistProvider wishlist,
    CartProvider cart,
  ) async {
    setState(() => _movingSlugs.add(product.slug));
    final moved = await wishlist.moveToBag(product, cart);
    if (!mounted) return;

    // The provider drops the item on success, so the card (and its button)
    // unmount before an "added" state could render on it. The confirmation is
    // surfaced in the banner instead.
    setState(() {
      _movingSlugs.remove(product.slug);
      _addedTitle = moved ? product.title : null;
    });

    if (moved) {
      await Future.delayed(const Duration(milliseconds: 1800));
      if (mounted) setState(() => _addedTitle = null);
    }
  }

  Widget _buildAddedBanner() {
    final title = _addedTitle!;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.md,
        AppSpacing.base,
        0,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.base,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppRadius.lgBorder,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.2, end: 1),
            duration: const Duration(milliseconds: 420),
            curve: Curves.elasticOut,
            builder: (context, value, child) =>
                Transform.scale(scale: value, child: child),
            child: const Icon(
              Icons.check_circle_rounded,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Added to bag · $title',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodyMedium.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMoveToBagFooter(
    ProductModel product,
    WishlistProvider wishlist,
    CartProvider cart,
  ) {
    final isMoving = _movingSlugs.contains(product.slug);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: SizedBox(
        width: double.infinity,
        height: 44,
        child: ElevatedButton(
          onPressed: product.isSoldOut || isMoving
              ? null
              : () => _moveToBag(product, wishlist, cart),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.onPrimary,
            disabledBackgroundColor: AppColors.surfaceMuted,
            disabledForegroundColor: AppColors.textMuted,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            shape: const StadiumBorder(),
          ),
          child: isMoving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.onPrimary,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.shopping_bag_outlined, size: 18),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        product.isSoldOut ? 'Sold out' : 'Move to bag',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.button.copyWith(
                          color: AppColors.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wishlist = Provider.of<WishlistProvider>(context);
    final cart = Provider.of<CartProvider>(context, listen: false);
    final items = wishlist.wishlistItems;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppTopBar(
        scrolledUnder: _scrolledUnder,
        showLogo: true,
        showDrawerButton: true,
      ),
      body: TopBarScrollSync(
        notifier: _scrolledUnder,
        child: Column(
          children: [
            if (_addedTitle != null) _buildAddedBanner(),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                backgroundColor: AppColors.onPrimary,
                onRefresh: () => wishlist.fetchWishlist(),
                child:
                    (_isScreenEntering || (wishlist.isLoading && items.isEmpty))
                    ? LayoutBuilder(
                        builder: (context, constraints) {
                          final cardWidth =
                              (constraints.maxWidth - 32 - 12) / 2;
                          return GridView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: 4,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisExtent:
                                      cardWidth / ProductCard.imageAspectRatio +
                                      ProductCard.gridDetailsExtent,
                                  crossAxisSpacing: AppSpacing.md,
                                  mainAxisSpacing: AppSpacing.md,
                                ),
                            itemBuilder: (context, index) =>
                                const ProductCardSkeleton(),
                          );
                        },
                      )
                    : (wishlist.errorMessage != null && items.isEmpty)
                    // A failed fetch is not an empty wishlist: read the
                    // provider's own message and let the user retry instead
                    // of offering "Browse products" over a list that never
                    // arrived.
                    ? CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: ErrorState(
                              message: wishlist.errorMessage!,
                              onRetry: wishlist.fetchWishlist,
                            ),
                          ),
                        ],
                      )
                    : items.isEmpty
                    ? CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverFillRemaining(
                            hasScrollBody: false,
                            // The shell runs with extendBody, so the floating
                            // nav pill sits over the bottom of this viewport:
                            // reserve its height or "Browse products" lands
                            // underneath the pill.
                            child: Padding(
                              padding: EdgeInsets.only(
                                bottom: AppNavBar.contentPadding(context),
                              ),
                              child: EmptyState(
                                icon: Icons.favorite_rounded,
                                title: 'Your wishlist is empty',
                                subtitle: 'Tap the heart on any product to save it here.',
                                buttonText: 'Browse products',
                                onPressed: widget.onNavigateToShop,
                              ),
                            ),
                          ),
                        ],
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final cardWidth =
                              (constraints.maxWidth - 32 - 12) / 2;
                          return GridView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              16,
                              16,
                              16,
                              16 + AppNavBar.contentPadding(context),
                            ),
                            itemCount: items.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisExtent:
                                      cardWidth / ProductCard.imageAspectRatio +
                                      ProductCard.gridDetailsExtent +
                                      60,
                                  crossAxisSpacing: AppSpacing.md,
                                  mainAxisSpacing: AppSpacing.md,
                                ),
                            itemBuilder: (context, index) {
                              final product = items[index];
                              return ProductCard(
                                product: product,
                                heroTag: productImageHeroTag(product),
                                footer: _buildMoveToBagFooter(
                                  product,
                                  wishlist,
                                  cart,
                                ),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ProductDetailScreen(
                                        product: product,
                                        onNavigateTab: widget.onNavigateTab,
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
