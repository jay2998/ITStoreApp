import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/ui_flags.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/product_model.dart';
import '../../providers/cms_provider.dart';
import '../../providers/product_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/reveal.dart';
import '../../widgets/common/skeleton_box.dart';
import '../../widgets/home/featured_carousel.dart';
import '../../widgets/navigation/app_nav_bar.dart';
import '../../widgets/navigation/app_tabs.dart';
import '../../widgets/product/product_card.dart';
import '../../widgets/tech/tech_section_header.dart';
import '../../widgets/tech/tech_tag.dart';
import '../shop/product_detail_screen.dart';

/// Simplified Home screen with website-inspired "Shop by Type" and promo hero banners.
class HomeScreen extends StatefulWidget {
  final VoidCallback onNavigateToShop;
  final void Function(AppTab)? onNavigateTab;
  final bool isActive;

  const HomeScreen({
    super.key,
    required this.onNavigateToShop,
    this.onNavigateTab,
    this.isActive = true,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ScrollController _scrollController;
  bool _isScreenEntering = true;

  /// Drives the top bar's bottom border (fades in once the page scrolls).
  final ValueNotifier<bool> _scrolledUnder = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
    _triggerScreenShimmer();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _triggerScreenShimmer();
    }
  }

  void _triggerScreenShimmer() {
    if (mounted) {
      setState(() => _isScreenEntering = true);
      Future.delayed(const Duration(milliseconds: 550), () {
        if (mounted) {
          setState(() => _isScreenEntering = false);
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _scrolledUnder.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300) {
      final productProvider = Provider.of<ProductProvider>(
        context,
        listen: false,
      );
      if (productProvider.canLoadMore && !productProvider.isLoadingMore) {
        productProvider.loadMore();
      }
    }
  }

  Future<void> _handleRefresh() async {
    final productProvider = Provider.of<ProductProvider>(
      context,
      listen: false,
    );
    final cmsProvider = Provider.of<CmsProvider>(context, listen: false);

    await Future.wait([
      productProvider.loadProducts(),
      productProvider.loadCategories(),
      cmsProvider.loadCmsData(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);
    final cms = Provider.of<CmsProvider>(context);
    final isLoading =
        _isScreenEntering || (cms.isLoading || productProvider.isLoading);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          AppTopBarFixed(
            bar: AppTopBar(
              scrolledUnder: _scrolledUnder,
              showLogo: true,
              showDrawerButton: true,
              showSearch: true,
              onSearch: widget.onNavigateToShop,
            ),
          ),
          Expanded(
            child: TopBarScrollSync(
              notifier: _scrolledUnder,
              child: RefreshIndicator(
                color: AppColors.primary,
                backgroundColor: AppColors.onPrimary,
                onRefresh: _handleRefresh,
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(child: _buildHeading()),
                    SliverToBoxAdapter(child: _buildSearchPill()),
                    SliverToBoxAdapter(
                      child: _buildCategoryChips(context, productProvider),
                    ),
                    SliverToBoxAdapter(
                      child: _buildBrandRow(context, productProvider),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.md),
                    ),
                    SliverToBoxAdapter(
                      child: Reveal(
                        delay: const Duration(milliseconds: 100),
                        child: _buildShopByTypeSection(
                          context,
                          productProvider,
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.lg),
                    ),
                    SliverToBoxAdapter(
                      child: Reveal(
                        delay: const Duration(milliseconds: 140),
                        child: FeaturedCarousel(
                          products: _featuredProducts(productProvider),
                          onShopNow: (product) =>
                              _openProduct(context, product),
                          isLoading: isLoading,
                          isActive: widget.isActive,
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.lg),
                    ),
                    SliverToBoxAdapter(
                      child: Reveal(
                        delay: const Duration(milliseconds: 170),
                        child: _buildFlashSaleBanner(context),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.xl),
                    ),
                    SliverToBoxAdapter(
                      child: Reveal(
                        delay: const Duration(milliseconds: 200),
                        child: isLoading
                            ? const _RailSkeleton()
                            : _buildPopularSection(context, productProvider),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.xl),
                    ),
                    SliverToBoxAdapter(
                      child: Reveal(
                        delay: const Duration(milliseconds: 230),
                        child: isLoading
                            ? const _RailSkeleton()
                            : _buildNewArrivalsSection(
                                context,
                                productProvider,
                              ),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.xl),
                    ),
                    SliverToBoxAdapter(
                      child: Reveal(
                        delay: const Duration(milliseconds: 245),
                        child: _buildPromoCards(context, productProvider),
                      ),
                    ),
                    if (!isLoading &&
                        !productProvider.isLoading &&
                        _dealsDifferFromPopular(productProvider)) ...[
                      const SliverToBoxAdapter(
                        child: SizedBox(height: AppSpacing.xl),
                      ),
                      SliverToBoxAdapter(
                        child: Reveal(
                          delay: const Duration(milliseconds: 260),
                          child: _buildDealsSection(context, productProvider),
                        ),
                      ),
                    ],
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.xl),
                    ),
                    SliverToBoxAdapter(
                      child: Reveal(
                        delay: const Duration(milliseconds: 300),
                        child: _buildTrustRow(),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: AppNavBar.contentPadding(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 1. Heading ────────────────────────────────────────────────────────

  Widget _buildHeading() => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.base,
      AppSpacing.lg,
      4,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Discover your',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.display.copyWith(
            fontWeight: FontWeight.w400,
            height: 1.15,
          ),
        ),
        Text(
          'next device',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.display.copyWith(height: 1.15),
        ),
      ],
    ),
  );

  // ─── 2. Search ─────────────────────────────────────────────────────────

  Widget _buildSearchPill() => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.sm,
      AppSpacing.lg,
      4,
    ),
    child: Material(
      color: AppColors.surfaceMuted,
      borderRadius: AppRadius.pillBorder,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onNavigateToShop,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              const Icon(
                Icons.search_rounded,
                color: AppColors.textMuted,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Search laptops, phones, accessories...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  // ─── 3. Category chips ──────────────────────────────────────────────────

  Widget _buildCategoryChips(
    BuildContext context,
    ProductProvider productProvider,
  ) {
    final categories = productProvider.categories;
    if (categories.isEmpty && !productProvider.isLoading) {
      return const SizedBox.shrink();
    }

    final selected = productProvider.selectedCategory;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        height: 40,
        child: ShaderMask(
          shaderCallback: (Rect bounds) {
            return const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Colors.black,
                Colors.black,
                Colors.black,
                Colors.transparent,
              ],
              stops: [0.0, 0.85, 0.92, 1.0],
            ).createShader(bounds);
          },
          blendMode: BlendMode.dstIn,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final name = categories[index].name;
              final isSelected = name.toLowerCase() == selected.toLowerCase();
              return _CategoryChip(
                label: name,
                icon: _categoryIcon(name),
                selected: isSelected,
                onTap: () {
                  productProvider.setSelectedCategory(name);
                  widget.onNavigateToShop();
                },
              );
            },
          ),
        ),
      ),
    );
  }

  // ─── 3a. Shop by Type Section ("Find your next essential") ──────────────

  Widget _buildShopByTypeSection(
    BuildContext context,
    ProductProvider productProvider,
  ) {
    final essentialCategories = <Map<String, dynamic>>[
      {'name': 'Smartphones', 'icon': Icons.phone_android_outlined},
      {'name': 'Laptops', 'icon': Icons.laptop_mac_outlined},
      {'name': 'Gaming', 'icon': Icons.sports_esports_outlined},
      {'name': 'Audio', 'icon': Icons.headphones_outlined},
      {'name': 'Cameras', 'icon': Icons.camera_alt_outlined},
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SHOP BY TYPE',
                      style: AppTypography.badge.copyWith(
                        color: AppColors.textMuted,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Find your next essential.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.h2.copyWith(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: widget.onNavigateToShop,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(48, 48),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View catalog',
                      style: AppTextStyles.button.copyWith(
                        fontSize: 13,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward_rounded, size: 16),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 130,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: essentialCategories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final cat = essentialCategories[index];
                final name = cat['name'] as String;
                final icon = cat['icon'] as IconData;

                return Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      productProvider.setSelectedCategory(name);
                      widget.onNavigateToShop();
                    },
                    child: Container(
                      width: 136,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.tint,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              icon,
                              size: 20,
                              color: AppColors.primary,
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.button.copyWith(
                                    fontSize: 13,
                                    color: AppColors.navy,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                size: 16,
                                color: AppColors.primary,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ─── 3b. Shop by Brand Row ─────────────────────────────────────────────

  Widget _buildBrandRow(BuildContext context, ProductProvider productProvider) {
    final brands = <String>[
      'Apple',
      'Samsung',
      'Sony',
      'Asus',
      'Razer',
      'Dell',
      'Lenovo',
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          itemCount: brands.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final brand = brands[index];
            return Material(
              color: AppColors.surface,
              borderRadius: AppRadius.pillBorder,
              elevation: 0,
              child: InkWell(
                onTap: () {
                  productProvider.setSearchQuery(brand);
                  widget.onNavigateToShop();
                },
                borderRadius: AppRadius.pillBorder,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.pillBorder,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    brand,
                    style: AppTextStyles.button.copyWith(
                      fontSize: 12.5,
                      color: AppColors.navy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ─── 3c. Flash Sale Promo Banner ───────────────────────────────────────

  Widget _buildFlashSaleBanner(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(24),
          boxShadow: AppColors.glow(
            color: AppColors.blueLight,
            blur: 20,
            opacity: 0.18,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TechTag(
                    label: 'FLASH SALE',
                    variant: TechTagVariant.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Up to 35% off flagship tech & gear.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.h2.copyWith(
                      color: AppColors.onPrimary,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: widget.onNavigateToShop,
                    behavior: HitTestBehavior.opaque,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Shop flash sale',
                          style: AppTextStyles.button.copyWith(
                            fontSize: 13,
                            color: AppColors.blueLight,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: AppColors.blueLight,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.bolt_rounded,
                size: 36,
                color: AppColors.blueLight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 3d. Promo Cards ("Built for the next level" / "Sound that moves") ──

  Widget _buildPromoCards(
    BuildContext context,
    ProductProvider productProvider,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        children: [
          // Card 1: Gaming (Dark Navy)
          GestureDetector(
            onTap: () {
              productProvider.setSelectedCategory('Gaming');
              widget.onNavigateToShop();
            },
            child: Container(
              height: 180,
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(24),
                boxShadow: AppColors.glow(
                  color: AppColors.blueLight,
                  blur: 20,
                  opacity: 0.15,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -10,
                    bottom: -16,
                    child: Icon(
                      Icons.sports_esports_rounded,
                      size: 110,
                      color: AppColors.onPrimary.withValues(alpha: 0.08),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'GAME ON',
                        style: AppTypography.badge.copyWith(
                          color: AppColors.blueLight,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Built for\nthe next level.',
                        style: AppTextStyles.h1.copyWith(
                          color: AppColors.onPrimary,
                          fontSize: 26,
                          height: 1.15,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Discover gaming',
                            style: AppTextStyles.button.copyWith(
                              fontSize: 13,
                              color: AppColors.blueLight,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: AppColors.blueLight,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // Card 2: Audio (Light Blue)
          GestureDetector(
            onTap: () {
              productProvider.setSelectedCategory('Audio');
              widget.onNavigateToShop();
            },
            child: Container(
              height: 180,
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFFD4EEFC),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppColors.blueLight.withValues(alpha: 0.4),
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -10,
                    bottom: -16,
                    child: Icon(
                      Icons.headphones_rounded,
                      size: 110,
                      color: AppColors.primary.withValues(alpha: 0.10),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'HEAR EVERY DETAIL',
                        style: AppTypography.badge.copyWith(
                          color: AppColors.primary,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Sound that\nmoves with you.',
                        style: AppTextStyles.h1.copyWith(
                          color: AppColors.navy,
                          fontSize: 26,
                          height: 1.15,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Shop audio',
                            style: AppTextStyles.button.copyWith(
                              fontSize: 13,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 4. Category icon mapping ──────────────────────────────────────────

  IconData _categoryIcon(String name) {
    final n = name.toLowerCase();
    if (n.contains('phone')) return Icons.phone_android_outlined;
    if (n.contains('laptop') || n.contains('computer')) {
      return Icons.laptop_mac_outlined;
    }
    if (n.contains('game')) return Icons.sports_esports_outlined;
    if (n.contains('audio') ||
        n.contains('headphone') ||
        n.contains('speaker')) {
      return Icons.headphones_outlined;
    }
    if (n.contains('camera')) return Icons.camera_alt_outlined;
    if (n.contains('wearable') || n.contains('watch')) {
      return Icons.watch_outlined;
    }
    if (n.contains('accessor')) return Icons.cable_rounded;
    return Icons.devices_other_rounded;
  }

  // ─── 5. Featured card ──────────────────────────────────────────────────

  List<ProductModel> _featuredProducts(ProductProvider productProvider) {
    final all = productProvider.allProducts;
    if (all.isEmpty) return const <ProductModel>[];
    final featured = all.where((p) => p.isFeatured).toList();
    if (featured.isEmpty) return <ProductModel>[all.first];
    if (featured.first.id != all.first.id) featured.insert(0, all.first);
    return featured.take(5).toList();
  }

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

  // ─── 6. Popular ─────────────────────────────────────────────────────────

  Widget _buildPopularSection(
    BuildContext context,
    ProductProvider productProvider,
  ) {
    final products = _trendingProducts(productProvider);
    if (products.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: TechSectionHeader(
          title: 'Popular right now',
          onViewAll: widget.onNavigateToShop,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: TechSectionHeader(
            title: 'Popular right now',
            onViewAll: widget.onNavigateToShop,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 310,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            itemCount: products.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) => SizedBox(
              width: 150,
              child: ProductCard(
                product: products[index],
                onTap: () => _openProduct(context, products[index]),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<ProductModel> _trendingProducts(ProductProvider productProvider) =>
      productProvider.allProducts.take(8).toList();

  // ─── 6b. New Arrivals ──────────────────────────────────────────────────

  Widget _buildNewArrivalsSection(
    BuildContext context,
    ProductProvider productProvider,
  ) {
    final products = productProvider.newArrivals;
    if (products.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: TechSectionHeader(
            title: 'New arrivals',
            onViewAll: widget.onNavigateToShop,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 310,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            itemCount: products.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) => SizedBox(
              width: 150,
              child: ProductCard(
                product: products[index],
                onTap: () => _openProduct(context, products[index]),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─── 7. Deals (only when it differs from Popular) ───────────────────────

  bool _dealsDifferFromPopular(ProductProvider productProvider) {
    if (!showDealsWhenSameAsTrending) return true;
    return !_sameProductIds(
      productProvider.allProducts.where((p) => p.hasDiscount).toList(),
      _trendingProducts(productProvider),
    );
  }

  bool _sameProductIds(List<ProductModel> a, List<ProductModel> b) {
    if (a.isEmpty || a.length != b.length) return false;
    final aIds = a.map((p) => p.id).toSet();
    if (aIds.length != a.length) return false;
    return aIds.containsAll(b.map((p) => p.id));
  }

  Widget _buildDealsSection(
    BuildContext context,
    ProductProvider productProvider,
  ) {
    final discounted = productProvider.allProducts
        .where((p) => p.hasDiscount)
        .toList();
    if (discounted.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: TechSectionHeader(
            title: 'Deals',
            onViewAll: widget.onNavigateToShop,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 310,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            itemCount: discounted.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) => SizedBox(
              width: 150,
              child: ProductCard(
                product: discounted[index],
                onTap: () => _openProduct(context, discounted[index]),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─── 9. Trust row ──────────────────────────────────────────────────────

  Widget _buildTrustRow() => Container(
    margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    padding: const EdgeInsets.only(top: 20),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: AppColors.border, width: 1.0)),
    ),
    child: const Row(
      children: [
        Expanded(
          child: _TrustItem(
            icon: Icons.local_shipping_outlined,
            title: 'Fast delivery',
            tag: 'EXPRESS',
          ),
        ),
        Expanded(
          child: _TrustItem(
            icon: Icons.shield_outlined,
            title: 'Secure checkout',
            tag: 'VERIFIED',
          ),
        ),
        Expanded(
          child: _TrustItem(
            icon: Icons.replay_rounded,
            title: 'Easy returns',
            tag: '30 DAYS',
          ),
        ),
      ],
    ),
  );
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = selected ? AppColors.primary : AppColors.surfaceMuted;
    final fg = selected ? AppColors.onPrimary : AppColors.navy;

    return Material(
      color: bg,
      borderRadius: AppRadius.pillBorder,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.button.copyWith(
                  fontSize: 13,
                  color: fg,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrustItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String tag;

  const _TrustItem({
    required this.icon,
    required this.title,
    required this.tag,
  });

  @override
  Widget build(BuildContext context) {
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
        const SizedBox(height: 8),
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.navLabel.copyWith(color: AppColors.navy),
        ),
        const SizedBox(height: 4),
        TechTag(label: tag, variant: TechTagVariant.tint),
      ],
    );
  }
}

class _RailSkeleton extends StatelessWidget {
  const _RailSkeleton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 250,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
        itemCount: 3,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, _) => const SkeletonBox(
          width: 150,
          borderRadius: 20,
          color: AppColors.onPrimary,
        ),
      ),
    );
  }
}
