import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/ui_flags.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../models/product_model.dart';
import '../../providers/cms_provider.dart';
import '../../providers/product_provider.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/common/reveal.dart';
import '../../widgets/common/skeleton_box.dart';
import '../../widgets/curved_bottom_nav.dart';
import '../../widgets/navigation/app_tabs.dart';
import '../../widgets/product/product_card.dart';
import '../../widgets/tech/corner_brackets.dart';
import '../../widgets/tech/dot_grid.dart';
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
  late final PageController _featuredPageController;
  bool _isScreenEntering = true;

  /// Drives the top bar's bottom border (fades in once the page scrolls).
  final ValueNotifier<bool> _scrolledUnder = ValueNotifier<bool>(false);
  int _featuredIndex = 0;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _featuredPageController = PageController();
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
    _featuredPageController.dispose();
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
              onNavigateTab: widget.onNavigateTab,
            ),
          ),
          Expanded(
            child: TopBarScrollSync(
              notifier: _scrolledUnder,
              child: RefreshIndicator(
                color: AppColors.primary,
                backgroundColor: Colors.white,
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
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.xl),
                    ),
                    SliverToBoxAdapter(
                      child: Reveal(
                        delay: const Duration(milliseconds: 140),
                        child: isLoading
                            ? const _FeaturedSkeleton()
                            : _buildFeaturedCard(context, productProvider),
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
                        child: _buildWebBanners(),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.xl),
                    ),
                    SliverToBoxAdapter(
                      child: Reveal(
                        delay: const Duration(milliseconds: 360),
                        child: _buildTrustRow(),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: CurvedBottomNav.contentPadding(context),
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
          style: GoogleFonts.spaceGrotesk(
            fontSize: 28,
            fontWeight: FontWeight.w400,
            height: 1.15,
            color: AppColors.navy,
          ),
        ),
        Text(
          'next device',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.15,
            color: AppColors.navy,
          ),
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
      borderRadius: BorderRadius.circular(999),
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

  Widget _buildFeaturedCard(
    BuildContext context,
    ProductProvider productProvider,
  ) {
    final slides = _featuredProducts(productProvider);
    if (slides.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Container(
          height: 200,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.navy,
            borderRadius: BorderRadius.circular(32),
          ),
          child: const EmptyState(
            icon: Icons.devices_other_rounded,
            title: 'Nothing to feature yet',
          ),
        ),
      );
    }

    final index = _featuredIndex.clamp(0, slides.length - 1);
    final product = slides[index];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Trending this week',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.navy,
              ),
            ),
          ),
          SizedBox(
            height: 210,
            child: PageView.builder(
              controller: _featuredPageController,
              itemCount: slides.length,
              onPageChanged: (i) => setState(() => _featuredIndex = i),
              itemBuilder: (context, i) => _FeaturedCard(
                product: slides[i],
                onShopNow: () => _openProduct(context, slides[i]),
              ),
            ),
          ),
          if (slides.length > 1) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < slides.length; i++)
                  AnimatedContainer(
                    duration: appDuration(context, AppMotion.fast),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == index ? 16 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == index ? AppColors.primary : Colors.black12,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
              ],
            ),
          ],
          if (showFeaturedPill)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 8),
              child: Text(
                'Featured: ${product.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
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

  // ─── 8. Web-inspired Promo Banners (Gaming & Audio) ─────────────────────

  Widget _buildWebBanners() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        children: [
          // Gaming Banner (Dark Navy)
          Container(
            height: 190,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.circular(28),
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
                  const Positioned.fill(
                    child: DotGrid(
                      color: AppColors.primary,
                      opacity: 0.12,
                      spacing: 16,
                    ),
                  ),
                  const Positioned(
                    top: 20,
                    right: 20,
                    child: Icon(
                      Icons.sports_esports_outlined,
                      size: 64,
                      color: Colors.white30,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: FractionallySizedBox(
                      widthFactor: 0.65,
                      heightFactor: 1,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const TechTag(
                            label: 'GAME ON',
                            variant: TechTagVariant.primary,
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Built for the next level.',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              GestureDetector(
                                onTap: () {
                                  final productProvider =
                                      Provider.of<ProductProvider>(
                                        context,
                                        listen: false,
                                      );
                                  productProvider.setSelectedCategory('Gaming');
                                  widget.onNavigateToShop();
                                },
                                behavior: HitTestBehavior.opaque,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Discover gaming',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Audio Banner (Tint blue)
          Container(
            height: 190,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.tint,
              borderRadius: BorderRadius.circular(28),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  top: 20,
                  right: 20,
                  child: Icon(
                    Icons.headphones_outlined,
                    size: 64,
                    color: AppColors.primary.withValues(alpha: 0.30),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: FractionallySizedBox(
                    widthFactor: 0.65,
                    heightFactor: 1,
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const TechTag(
                          label: 'HEAR EVERY DETAIL',
                          variant: TechTagVariant.neutral,
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sound that moves with you.',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 8),
                            GestureDetector(
                              onTap: () {
                                final productProvider =
                                    Provider.of<ProductProvider>(
                                      context,
                                      listen: false,
                                    );
                                productProvider.setSelectedCategory('Audio');
                                widget.onNavigateToShop();
                              },
                              behavior: HitTestBehavior.opaque,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Shop audio',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
    final fg = selected ? Colors.white : AppColors.navy;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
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
                style: GoogleFonts.spaceGrotesk(
                  color: fg,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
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

class _FeaturedCard extends StatelessWidget {
  final ProductModel product;
  final VoidCallback onShopNow;

  const _FeaturedCard({required this.product, required this.onShopNow});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 210,
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(32),
      ),
      clipBehavior: Clip.antiAlias,
      child: CornerBrackets(
        color: AppColors.primary,
        inset: 12,
        bracketSize: 12,
        strokeWidth: 1.5,
        child: Stack(
          children: [
            const Positioned.fill(
              child: DotGrid(
                color: AppColors.primary,
                opacity: 0.10,
                spacing: 16,
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const TechTag(
                          label: 'TRENDING',
                          variant: TechTagVariant.primary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          product.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Material(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(999),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: onShopNow,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Text(
                                'Shop now',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.spaceGrotesk(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: 130,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: CachedNetworkImage(
                      imageUrl: product.mainImage,
                      fit: BoxFit.contain,
                      placeholder: (context, url) => const SkeletonBox(
                        borderRadius: 16,
                        color: Colors.white10,
                      ),
                      errorWidget: (context, url, error) => const Center(
                        child: Icon(
                          Icons.devices_other_rounded,
                          size: 36,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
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
          style: GoogleFonts.spaceGrotesk(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 4),
        TechTag(label: tag, variant: TechTagVariant.tint),
      ],
    );
  }
}

class _FeaturedSkeleton extends StatelessWidget {
  const _FeaturedSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: SkeletonBox(height: 232, borderRadius: 32),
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
          color: Colors.white,
        ),
      ),
    );
  }
}
