import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../config/ui_flags.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../models/product_model.dart';
import '../../models/review_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../core/theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/common/app_image.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/rating_stars.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/common/skeleton_box.dart';
import '../../widgets/navigation/app_tabs.dart';
import '../../widgets/product/product_card.dart';
import '../../widgets/tech/tech.dart';
import '../auth/login_screen.dart';
import '../checkout/checkout_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final ProductModel product;

  /// Tab switch owned by the navigation shell, used by the "VIEW BAG" action.
  final void Function(AppTab)? onNavigateTab;

  const ProductDetailScreen({
    super.key,
    required this.product,
    this.onNavigateTab,
  });

  /// Stable key for the gallery page-dot row; the layout test
  /// asserts it is absent with one image and present with several.
  static const Key galleryDotsKey = Key('product-detail-gallery-dots');

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  static const double _barHeight = 52;
  static const double _stepperVisual = 40;
  static const double _stepperHit = 48;
  static const double _stackStepperBreakpoint = 360;

  /// Top hairline [_buildStickyBar] paints.
  static const double _barBorderWidth = 1.0;

  static const double _kRailCardWidth = 138;
  static double get _railHeight =>
      _kRailCardWidth / ProductCard.imageAspectRatio + 74;

  void _openProduct(BuildContext context, ProductModel product) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(
          product: product,
          onNavigateTab: widget.onNavigateTab,
        ),
      ),
    );
  }

  late final PageController _pageController;

  int _selectedImageIndex = 0;
  int _selectedTab = 0;
  int _quantity = 1;
  bool _isAddingToBag = false;
  bool _isBuyingNow = false;

  List<ReviewModel> _reviews = [];
  bool _isLoadingReviews = false;

  double _userRating = 5.0;
  final _commentController = TextEditingController();
  bool _isSubmittingReview = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _fetchReviews();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _fetchReviews() async {
    if (!mounted) return;
    setState(() => _isLoadingReviews = true);
    try {
      final res = await ApiClient().get(
        ApiEndpoints.productReviews(widget.product.id),
      );
      if (!mounted) return;
      final data = res.data;
      List rawList = [];
      if (data is Map && data['data'] is List) {
        rawList = data['data'];
      } else if (data is List) {
        rawList = data;
      }
      if (mounted) {
        setState(() {
          _reviews = rawList
              .map((r) => ReviewModel.fromJson(r as Map<String, dynamic>))
              .toList();
        });
      }
    } catch (_) {
      // Gracefully ignore review fetch error
    } finally {
      if (mounted) setState(() => _isLoadingReviews = false);
    }
  }

  Future<void> _submitReview() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    if (!auth.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please sign in to share your product review.'),
          action: SnackBarAction(
            label: 'SIGN IN',
            textColor: AppColors.tint,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            },
          ),
        ),
      );
      return;
    }

    if (_commentController.text.trim().isEmpty) return;

    if (!mounted) return;
    setState(() => _isSubmittingReview = true);
    try {
      await ApiClient().post(
        ApiEndpoints.reviews,
        data: {
          'product_id': widget.product.id,
          'rating': _userRating.toInt(),
          'comment': _commentController.text.trim(),
        },
      );
      if (!mounted) return;
      _commentController.clear();
      _userRating = 5.0;
      await _fetchReviews();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Review submitted! Thank you.'),
          backgroundColor: AppColors.primary,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not submit review.'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmittingReview = false);
    }
  }

  void _goToBag() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
    widget.onNavigateTab?.call(AppTab.bag);
  }

  void _showFlyToBagAnimation() {
    final overlay = Overlay.of(context);
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final size = renderBox.size;

    final entry = OverlayEntry(
      builder: (context) => _FlyToBagOverlay(
        imageUrl: widget.product.mainImage,
        startPosition: Offset(size.width / 2 - 30, size.height * 0.25),
        endPosition: Offset(size.width - 60, size.height - 50),
      ),
    );

    overlay.insert(entry);
    Future.delayed(const Duration(milliseconds: 600), () {
      entry.remove();
    });
  }

  void _handleAddToBag() async {
    if (widget.product.isSoldOut) return;

    if (!mounted) return;
    setState(() => _isAddingToBag = true);
    final cart = Provider.of<CartProvider>(context, listen: false);
    final success = await cart.addToCart(
      widget.product.id,
      quantity: _quantity,
    );

    if (!mounted) return;
    setState(() => _isAddingToBag = false);

    if (success) {
      HapticFeedback.lightImpact();
      _showFlyToBagAnimation();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${widget.product.title} ($_quantity) added to your bag.',
            style: const TextStyle(
              color: AppColors.onPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor: AppColors.navy,
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(16, 0, 16, _stickyBarHeight(context) + 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          action: SnackBarAction(
            label: 'VIEW BAG',
            textColor: AppColors.blueLight,
            onPressed: _goToBag,
          ),
        ),
      );
    }
  }

  void _handleBuyItNow() async {
    if (widget.product.isSoldOut) return;

    if (!mounted) return;
    setState(() => _isBuyingNow = true);
    final cart = Provider.of<CartProvider>(context, listen: false);
    final success = await cart.addToCart(
      widget.product.id,
      quantity: _quantity,
    );

    if (!mounted) return;
    setState(() => _isBuyingNow = false);

    if (success) {
      HapticFeedback.lightImpact();
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CheckoutScreen()),
      );
    }
  }

  void _openReviewSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: _ReviewSheet(
          controller: _commentController,
          onSubmit: (rating) async {
            if (!mounted) return;
            _userRating = rating;
            await _submitReview();
            if (!mounted) return;
          },
        ),
      ),
    );
  }

  void _openImageViewer(List<String> images) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _ProductImageViewer(
          images: images,
          initialIndex: _selectedImageIndex,
        ),
      ),
    );
  }

  double _stickyBarHeight(BuildContext context) {
    final stackStepper =
        MediaQuery.sizeOf(context).width < _stackStepperBreakpoint;
    final contentHeight = stackStepper
        ? _barHeight + AppSpacing.sm + _barHeight
        : _barHeight;
    return _barBorderWidth +
        AppSpacing.sm +
        contentHeight +
        AppSpacing.sm +
        MediaQuery.paddingOf(context).bottom;
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final productProvider = Provider.of<ProductProvider>(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: _stickyBarHeight(context) + AppSpacing.base,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildGallery(context, product),
            _buildThumbnails(context, product.allImages),
            _buildInfoBlock(context, product),
            _buildSegmentedControl(context),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _selectedTab == 0
                  ? _buildOverviewTab(context, product)
                  : _buildReviewsTab(context, product),
            ),
            const SizedBox(height: AppSpacing.xl),
            _buildRelatedProducts(context, productProvider),
          ],
        ),
      ),
      bottomNavigationBar: _buildStickyBar(context, product),
    );
  }

  Widget _buildGallery(BuildContext context, ProductModel product) {
    final images = product.allImages;
    final galleryHeight = math.min(
      MediaQuery.sizeOf(context).height * 0.38,
      320.0,
    );

    return Container(
      height: galleryHeight,
      decoration: const BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: CornerBrackets(
        color: AppColors.primary,
        inset: 12,
        bracketSize: 12,
        strokeWidth: 1.5,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: productImageHeroTag(product),
              child: Semantics(
                button: true,
                label: 'Product image. Tap to open full screen.',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _openImageViewer(images),
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: images.length,
                    onPageChanged: (i) =>
                        setState(() => _selectedImageIndex = i),
                    itemBuilder: (context, index) =>
                        _buildGalleryImage(context, images[index]),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: AppSpacing.base,
              child: Center(child: _buildPageDots(images.length)),
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + AppSpacing.sm,
              left: AppSpacing.base,
              right: AppSpacing.base,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _CircleIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back',
                    onPressed: () => Navigator.pop(context),
                  ),
                  Consumer<WishlistProvider>(
                    builder: (context, wishlist, _) {
                      final isWishlisted = wishlist.isWishlisted(product.slug);
                      return _CircleIconButton(
                        icon: isWishlisted
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        tooltip: isWishlisted
                            ? 'Remove from wishlist'
                            : 'Add to wishlist',
                        iconColor: isWishlisted
                            ? AppColors.primary
                            : AppColors.navy,
                        onPressed: () => wishlist.toggleWishlist(product),
                      );
                    },
                  ),
                ],
              ),
            ),
            Positioned(
              right: AppSpacing.md,
              bottom: AppSpacing.md,
              child: _CircleIconButton(
                icon: Icons.fullscreen_rounded,
                tooltip: 'View full screen',
                onPressed: () => _openImageViewer(images),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGalleryImage(BuildContext context, String url) => Padding(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: AppImage(
      imageUrl: url,
      fit: BoxFit.contain,
      memCacheWidth: 1200,
      placeholder: (context, url) => const SkeletonBox(
        width: double.infinity,
        height: double.infinity,
        borderRadius: 16,
        color: AppColors.surfaceMuted,
      ),
      errorWidget: (context, url, error) => const Center(
        child: Icon(
          Icons.devices_other_rounded,
          size: 44,
          color: AppColors.textMuted,
        ),
      ),
    ),
  );

  Widget _buildPageDots(int count) {
    if (count <= 1) {
      return const SizedBox.shrink();
    }
    return Row(
      key: ProductDetailScreen.galleryDotsKey,
    mainAxisSize: MainAxisSize.min,
    children: List.generate(count, (i) {
      final isActive = i == _selectedImageIndex;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(horizontal: 3),
        height: 6,
        width: isActive ? 18 : 6,
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.primary
              : AppColors.navy.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(3),
        ),
      );
    }),
    );
  }

  Widget _buildThumbnails(BuildContext context, List<String> images) {
    if (images.length <= 1) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.md,
        AppSpacing.base,
        0,
      ),
      child: SizedBox(
        height: 56,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(images.length, (i) {
              final isActive = i == _selectedImageIndex;
              return Padding(
                padding: EdgeInsets.only(
                  right: i == images.length - 1 ? 0 : AppSpacing.sm,
                ),
                child: Semantics(
                  button: true,
                  selected: isActive,
                  label: 'Image ${i + 1} of ${images.length}',
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _selectedImageIndex = i);
                      _pageController.animateToPage(
                        i,
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                      );
                    },
                    child: Container(
                      width: 56,
                      height: 56,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isActive
                              ? AppColors.primary
                              : AppColors.border,
                          width: isActive ? 2 : 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: AppImage(
                          imageUrl: images[i],
                          fit: BoxFit.contain,
                          memCacheWidth: 180,
                          placeholder: (context, url) => const SkeletonBox(
                            borderRadius: 10,
                            color: AppColors.surfaceMuted,
                          ),
                          errorWidget: (context, url, error) => const Center(
                            child: Icon(
                              Icons.devices_other_rounded,
                              size: 18,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoBlock(BuildContext context, ProductModel product) {
    final category = (product.categoryName ?? '').trim();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.base,
        AppSpacing.base,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showProductCategoryLabel && category.isNotEmpty)
                TechTag(
                  label: category.toUpperCase(),
                  variant: TechTagVariant.neutral,
                ),
              if (showProductCategoryLabel && category.isNotEmpty)
                const SizedBox(width: AppSpacing.sm),
              product.isSoldOut
                  ? const TechTag(
                      label: 'SOLD OUT',
                      variant: TechTagVariant.neutral,
                    )
                  : const TechTag(
                      label: 'IN STOCK',
                      variant: TechTagVariant.success,
                    ),
              const Spacer(),
              RatingStars(rating: product.rating, size: 14),
              const SizedBox(width: 4),
              Text(
                product.rating.toStringAsFixed(1),
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            product.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.h1.copyWith(height: 1.25),
          ),
          const SizedBox(height: AppSpacing.md),
          _buildPriceRow(context, product),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }

  Widget _buildPriceRow(BuildContext context, ProductModel product) => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.xs,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        CurrencyFormatter.format(product.price),
        style: AppTextStyles.priceLarge,
      ),
      if (product.hasDiscount)
        Text(
          CurrencyFormatter.format(product.originalPrice),
          style: AppTextStyles.priceOriginal.copyWith(fontSize: 14),
        ),
      if (product.hasDiscount)
        TechTag(
          label: '-${product.discountPercentage}% OFF',
          variant: TechTagVariant.tint,
        ),
    ],
  );

  Widget _buildSegmentedControl(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.base,
        vertical: AppSpacing.sm,
      ),
      child: Container(
        height: 44,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: AppRadius.pillBorder,
        ),
        child: Row(
          children: [
            Expanded(child: _segmentButton(0, 'Overview')),
            Expanded(child: _segmentButton(1, 'Reviews (${_reviews.length})')),
          ],
        ),
      ),
    );
  }

  Widget _segmentButton(int index, String label) {
    final isSelected = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surface : Colors.transparent,
          borderRadius: AppRadius.pillBorder,
          boxShadow: isSelected ? AppColors.softShadow : null,
        ),
        child: Text(
          label,
          style: AppTextStyles.button.copyWith(
            fontSize: 13,
            color: isSelected ? AppColors.primary : AppColors.textMuted,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewTab(BuildContext context, ProductModel product) {
    final description = (product.description ?? '').trim();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.lg,
        AppSpacing.base,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBenefitRow(context),
          const SizedBox(height: AppSpacing.xl),
          Text('Description', style: AppTypography.headingMedium),
          const SizedBox(height: AppSpacing.sm),
          if (description.isEmpty)
            Text(
              'No description provided for this product yet.',
              style: AppTypography.bodyMedium.copyWith(
                color: AppColors.textMuted,
              ),
            )
          else
            _CollapsibleDescription(text: description),
        ],
      ),
    );
  }

  Widget _buildBenefitRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _buildBenefitItem(
            icon: Icons.local_shipping_outlined,
            label: 'Fast delivery',
          ),
        ),
        Expanded(
          child: _buildBenefitItem(
            icon: Icons.replay_rounded,
            label: 'Easy returns',
          ),
        ),
        Expanded(
          child: _buildBenefitItem(
            icon: Icons.verified_user_outlined,
            label: 'Warranty',
          ),
        ),
      ],
    );
  }

  Widget _buildBenefitItem({required IconData icon, required String label}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.tint,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.navLabel.copyWith(
            color: AppColors.navy,
            height: 1.2,
          ),
        ),
      ],
    );
  }

  Widget _buildReviewsTab(BuildContext context, ProductModel product) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.lg,
        AppSpacing.base,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_reviews.isNotEmpty) ...[
            _buildRatingSummary(context, product),
            const SizedBox(height: AppSpacing.base),
          ],
          if (_isLoadingReviews)
            _buildReviewsSkeleton()
          else if (_reviews.isEmpty)
            _buildEmptyReviews(context)
          else
            ..._reviews.map(
              (review) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: _buildReviewCard(context, review),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: CustomButton(
              text: 'Write a review',
              height: 52,
              icon: const Icon(Icons.rate_review_outlined, size: 20),
              onPressed: _isSubmittingReview ? null : _openReviewSheet,
            ),
          ),
        ],
      ),
    );
  }

  // ─── Related products ("You may also like") ──────────────────────────────

  Widget _buildRelatedProducts(
      BuildContext context, ProductProvider productProvider) {
    final related = productProvider.allProducts.where((p) {
      if (p.id == widget.product.id) return false;
      final pCat = (p.categoryName ?? '').trim().toLowerCase();
      final cCat = (widget.product.categoryName ?? '').trim().toLowerCase();
      return pCat.isNotEmpty && pCat == cCat;
    }).take(4).toList();

    if (related.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
          child: TechSectionHeader(
            title: 'You may also like',
            onViewAll: () => widget.onNavigateTab?.call(AppTab.shop),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: _railHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
            itemCount: related.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) => SizedBox(
              width: _kRailCardWidth,
              child: ProductCard(
                product: related[index],
                onTap: () => _openProduct(context, related[index]),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReviewsSkeleton() {
    return ShimmerLoading(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.base),
                decoration: BoxDecoration(
                  color: AppColors.onPrimary,
                  borderRadius: AppRadius.lgBorder,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const SkeletonBox(
                          width: 40,
                          height: 40,
                          borderRadius: 999,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(
                              width: 120,
                              height: 12,
                              borderRadius: 6,
                            ),
                            SizedBox(height: 6),
                            SkeletonBox(width: 70, height: 10, borderRadius: 6),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const SkeletonBox(height: 12, borderRadius: 6),
                    const SizedBox(height: 6),
                    const SkeletonBox(height: 12, borderRadius: 6),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRatingSummary(BuildContext context, ProductModel product) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgBorder,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Text(
            product.rating.toStringAsFixed(1),
            style: AppTypography.displayMedium.copyWith(fontSize: 30),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                RatingStars(rating: product.rating, size: 18),
                const SizedBox(height: 2),
                Text(
                  reviewCountLabel(_reviews.length),
                  style: AppTypography.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyReviews(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.base,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgBorder,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.reviews_outlined,
            size: 28,
            color: AppColors.textMuted,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No reviews yet',
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Be the first to share your experience.',
                  style: AppTypography.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCard(BuildContext context, ReviewModel review) {
    final name = (review.userName ?? '').trim();
    final initial = name.isEmpty ? 'C' : name.characters.first.toUpperCase();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgBorder,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceAlt,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  initial,
                  style: AppTypography.button.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  name.isEmpty ? 'Verified Customer' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                DateFormatter.display.format(review.createdAt),
                style: AppTypography.bodySmall.copyWith(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          RatingStars(rating: review.rating, size: 14),
          const SizedBox(height: 6),
          Text(
            review.comment,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuantityStepper() => Container(
    height: _barHeight,
    padding: const EdgeInsets.symmetric(horizontal: 4),
    decoration: BoxDecoration(
      color: AppColors.surfaceMuted,
      borderRadius: AppRadius.pillBorder,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildStepperButton(
          icon: Icons.remove_rounded,
          tooltip: 'Decrease quantity',
          onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
        ),
        SizedBox(
          width: 26,
          child: Text(
            '$_quantity',
            textAlign: TextAlign.center,
            maxLines: 1,
            style: AppTextStyles.price.copyWith(fontSize: 14),
          ),
        ),
        _buildStepperButton(
          icon: Icons.add_rounded,
          tooltip: 'Increase quantity',
          onPressed: () => setState(() => _quantity++),
        ),
      ],
    ),
  );

  Widget _buildStepperButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    final enabled = onPressed != null;

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: SizedBox(
          width: _stepperHit,
          height: _stepperHit,
          child: Center(
            child: Material(
              color: enabled ? AppColors.surface : AppColors.surfaceAlt,
              shape: const CircleBorder(
                side: BorderSide(color: AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: SizedBox(
                  width: _stepperVisual,
                  height: _stepperVisual,
                  child: Icon(
                    icon,
                    size: 18,
                    color: enabled ? AppColors.navy : AppColors.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAddToBagButton(bool soldOut, String totalStr) => SizedBox(
    height: _barHeight,
    child: ElevatedButton(
      onPressed: soldOut || _isAddingToBag ? null : _handleAddToBag,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        disabledBackgroundColor: AppColors.surfaceMuted,
        disabledForegroundColor: AppColors.textMuted,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        shape: const StadiumBorder(),
      ),
      child: _isAddingToBag
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.onPrimary,
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    soldOut ? 'Sold out' : 'Add to bag',
                    maxLines: 1,
                    style: AppTextStyles.button.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
                if (!soldOut)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      totalStr,
                      maxLines: 1,
                      style: AppTextStyles.price.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppColors.onPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
    ),
  );

  Widget _buildBuyNowButton(bool soldOut) {
    final busy = _isBuyingNow;
    final enabled = !soldOut && !busy;

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: 'Buy now',
      child: OutlinedButton.icon(
        onPressed: enabled ? _handleBuyItNow : null,
        icon: busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              )
            : const Icon(Icons.flash_on_rounded, size: 16),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Buy now',
            maxLines: 1,
            style: AppTextStyles.button.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: const Size(0, _barHeight),
          foregroundColor: AppColors.primary,
          disabledForegroundColor: AppColors.textMuted,
          side: const BorderSide(color: AppColors.primary, width: 1.5),
          shape: const StadiumBorder(),
        ),
      ),
    );
  }

  Widget _buildStickyBar(BuildContext context, ProductModel product) {
    final soldOut = product.isSoldOut;
    final totalStr = CurrencyFormatter.format(product.price * _quantity);
    final stackStepper =
        MediaQuery.sizeOf(context).width < _stackStepperBreakpoint;

    final actions = Row(
      children: [
        Expanded(child: _buildAddToBagButton(soldOut, totalStr)),
        const SizedBox(width: AppSpacing.sm),
        _buildBuyNowButton(soldOut),
      ],
    );

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.sm,
        AppSpacing.base,
        AppSpacing.sm + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border, width: 1.0)),
      ),
      child: stackStepper
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildQuantityStepper(),
                const SizedBox(height: AppSpacing.sm),
                actions,
              ],
            )
          : Row(
              children: [
                _buildQuantityStepper(),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: _buildAddToBagButton(soldOut, totalStr)),
                const SizedBox(width: AppSpacing.sm),
                _buildBuyNowButton(soldOut),
              ],
            ),
    );
  }
}

class _CollapsibleDescription extends StatefulWidget {
  final String text;

  const _CollapsibleDescription({required this.text});

  @override
  State<_CollapsibleDescription> createState() =>
      _CollapsibleDescriptionState();
}

class _CollapsibleDescriptionState extends State<_CollapsibleDescription> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.text,
          maxLines: _expanded ? null : 3,
          overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
          style: AppTypography.bodyMedium.copyWith(
            color: AppColors.textSecondary,
            height: 1.6,
            fontSize: 14.5,
          ),
        ),
        const SizedBox(height: 4),
        GestureDetector(
          onTap: () => setState(() => _expanded = !_expanded),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              _expanded ? 'Show less' : 'Read more',
              style: AppTypography.bodySmall.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? iconColor;

  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          onTap: onPressed,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: ClipOval(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.75),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: iconColor ?? AppColors.navy,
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

class _FlyToBagOverlay extends StatefulWidget {
  final String imageUrl;
  final Offset startPosition;
  final Offset endPosition;

  const _FlyToBagOverlay({
    required this.imageUrl,
    required this.startPosition,
    required this.endPosition,
  });

  @override
  State<_FlyToBagOverlay> createState() => _FlyToBagOverlayState();
}

class _FlyToBagOverlayState extends State<_FlyToBagOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  );

  late final Animation<Offset> _position = Tween<Offset>(
    begin: widget.startPosition,
    end: widget.endPosition,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic));

  late final Animation<double> _scale = Tween<double>(
    begin: 1.0,
    end: 0.2,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // `appAnimationsEnabled` reads MediaQuery, so it cannot run from
    // initState (that throws "dependOnInheritedWidgetOfExactType ... called
    // before initState completed"). Start the fly-to-bag once, after the
    // first dependency pass.
    if (_started) return;
    _started = true;
    if (appAnimationsEnabled(context)) {
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final pos = _position.value;
        final s = _scale.value;
        return Positioned(
          left: pos.dx,
          top: pos.dy,
          child: Transform.scale(
            scale: s,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: 60,
                height: 60,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AppImage(
                    imageUrl: widget.imageUrl,
                    fit: BoxFit.contain,
                    memCacheWidth: 240,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProductImageViewer extends StatefulWidget {
  final List<String> images;
  final int initialIndex;

  const _ProductImageViewer({required this.images, required this.initialIndex});

  @override
  State<_ProductImageViewer> createState() => _ProductImageViewerState();
}

class _ProductImageViewerState extends State<_ProductImageViewer> {
  late final PageController _controller;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mediaPadding = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: AppColors.navy,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.images.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, index) => InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Center(
                child: AppImage(
                  imageUrl: widget.images[index],
                  fit: BoxFit.contain,
                  placeholder: (context, url) => const SizedBox(
                    width: 140,
                    height: 140,
                    child: SkeletonBox(
                      width: 140,
                      height: 140,
                      borderRadius: 16,
                      color: AppColors.navy,
                    ),
                  ),
                  errorWidget: (context, url, error) => const Icon(
                    Icons.devices_other_rounded,
                    size: 48,
                    color: Colors.white54,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: mediaPadding.top + AppSpacing.sm,
            right: AppSpacing.base,
            child: _CircleIconButton(
              icon: Icons.close_rounded,
              tooltip: 'Close',
              iconColor: AppColors.navy,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          if (widget.images.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: mediaPadding.bottom + AppSpacing.base,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.navy.withValues(alpha: 0.7),
                    borderRadius: AppRadius.pillBorder,
                  ),
                  child: Text(
                    '${_index + 1} / ${widget.images.length}',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReviewSheet extends StatefulWidget {
  final TextEditingController controller;
  final Future<void> Function(double rating) onSubmit;

  const _ReviewSheet({required this.controller, required this.onSubmit});

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  double _rating = 5;
  bool _isSubmitting = false;

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (widget.controller.text.trim().isEmpty) return;
    if (!mounted) return;
    setState(() => _isSubmitting = true);
    await widget.onSubmit(_rating);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.base,
          AppSpacing.md,
          AppSpacing.base,
          AppSpacing.base + MediaQuery.viewPaddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.base),
            Text('Write a review', style: AppTypography.headingMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Share how this product performs for you.',
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: AppSpacing.base),
            Text(
              'Your rating',
              style: AppTypography.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: List.generate(5, (index) {
                final star = index + 1;
                final isActive = star <= _rating;
                return IconButton(
                  tooltip: '$star star${star == 1 ? '' : 's'}',
                  onPressed: () => setState(() => _rating = star.toDouble()),
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    isActive ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: AppColors.primary,
                    size: 30,
                  ),
                );
              }),
            ),
            Text(
              '$_rating out of 5',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.base),
            TextField(
              controller: widget.controller,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'How is the performance, battery life, display and build quality?',
                hintStyle: AppTypography.bodySmall.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.base),
            CustomButton(
              text: 'Submit Review',
              height: 52,
              isLoading: _isSubmitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
