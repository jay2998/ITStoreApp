import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/product_model.dart';
import '../../providers/cms_provider.dart';
import '../../providers/product_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/error_banner.dart';
import '../../widgets/common/reveal.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/common/skeleton_box.dart';
import '../../widgets/home/featured_carousel.dart';
import '../../widgets/navigation/app_nav_bar.dart';
import '../../widgets/navigation/category_icon.dart';
import '../../widgets/navigation/app_tabs.dart';
import '../../widgets/product/product_card.dart';
import '../../widgets/tech/tech_section_header.dart';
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
  /// Width of a card in the horizontal product rails.
  ///
  /// The rail must be exactly as tall as the card needs, or the card's white
  /// surface stretches and leaves a large empty band under the details.
  static const double _kRailCardWidth = 138;

  /// Slides in the hero carousel.
  static const int _kHeroCount = 5;

  /// Height of one product rail: derived from the same card metrics the real
  /// cards use, so [_RailSkeleton] can size itself from it too (static, so the
  /// skeleton and the rails can never drift apart).
  static double get _railHeight =>
      _kRailCardWidth / ProductCard.imageAspectRatio +
      ProductCard.gridDetailsExtent;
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

  /// Entrance shimmer, run on first build and on pull-to-refresh only.
  ///
  /// Deliberately *not* triggered when `isActive` flips true: the shell keeps
  /// this tab mounted in an IndexedStack, so a tab return used to blank
  /// already-loaded content into skeletons for 550ms on every visit.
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
    // A refresh re-runs the entrance shimmer: this is the only reload path,
    // so skeletons replace content exactly when the content is re-fetched.
    _triggerScreenShimmer();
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
                    // Section-level failure: one inline banner instead of a
                    // full-screen ErrorState, so the rest of the page keeps
                    // rendering (the rails fall back to their empty copy).
                    if (productProvider.errorMessage != null)
                      SliverToBoxAdapter(
                        child: ErrorBanner(
                          message: productProvider.errorMessage!,
                          onRetry: productProvider.loadProducts,
                        ),
                      ),
                    SliverToBoxAdapter(child: _buildHeading()),
                    SliverToBoxAdapter(child: _buildSearchPill()),
                    SliverToBoxAdapter(
                      child: _buildCategoryChips(context, productProvider),
                    ),
                    // The carousel is the only hero: no static promo banners,
                    // and no second chip row (brands now live in the Shop
                    // filter, categories are the single row here).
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
      AppSpacing.base,
      AppSpacing.base,
      AppSpacing.base,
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
      AppSpacing.base,
      AppSpacing.sm,
      AppSpacing.base,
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
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final name = categories[index].name;
              final isSelected = name.toLowerCase() == selected.toLowerCase();
              return _CategoryChip(
                label: name,
                icon: categoryIconFor(name),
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

  // ─── 3c. Flash Sale Promo Banner ───────────────────────────────────────

  Widget _buildFlashSaleBanner(BuildContext context) {
    // A slim one-line strip, not a second hero card. The carousel owns the top
    // of the page; a full-width promo block right below it competed with it and
    // pushed the product rails off the fold.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
      child: Material(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onNavigateToShop,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0xFF10294A), AppColors.navy],
              ),
              boxShadow: AppColors.glow(
                color: AppColors.blueLight,
                blur: 20,
                opacity: 0.16,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.blueLight.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.bolt_rounded,
                      size: 21,
                      color: AppColors.blueLight,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'FLASH SALE',
                          style: AppTypography.badge.copyWith(
                            color: AppColors.blueLight,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Up to 35% off flagship tech',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.button.copyWith(
                            fontSize: 13.5,
                            color: AppColors.onPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: AppColors.blueLight,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Category icon mapping now lives in categoryIconFor (see
  // lib/widgets/navigation/category_icon.dart), shared with the drawer.

  // ─── 5. Featured card ──────────────────────────────────────────────────

  List<ProductModel> _featuredProducts(ProductProvider productProvider) {
    final all = productProvider.allProducts;
    if (all.isEmpty) return const <ProductModel>[];

    // The feed does not reliably flag anything as featured, and this used to
    // fall back to a single product - which left the hero as one static card
    // with no dots and no auto-advance. Always show a real carousel instead.
    final picked = <ProductModel>[];
    for (final p in all.where((p) => p.isFeatured)) {
      if (picked.length >= _kHeroCount) break;
      picked.add(p);
    }
    for (final p in all) {
      if (picked.length >= _kHeroCount) break;
      if (!picked.any((x) => x.id == p.id)) picked.add(p);
    }
    return picked;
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
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            TechSectionHeader(
              title: 'Popular right now',
              onViewAll: widget.onNavigateToShop,
            ),
            // Keep the header honest when the rail is empty: a lone header
            // over nothing reads as a broken screen. On a failed load the
            // inline error banner already owns the explanation, so only the
            // "no stock yet" case gets the reassurance line.
            if (productProvider.errorMessage == null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Check back soon - new stock lands every week.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
          child: TechSectionHeader(
            title: 'Popular right now',
            onViewAll: widget.onNavigateToShop,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: _railHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
            itemCount: products.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) => SizedBox(
              width: _kRailCardWidth,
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
    // Never repeat a product that Popular already shows. Showing it twice
    // duplicated the card on screen and gave two ProductCards the same hero
    // tag in one subtree, which Flutter asserts on.
    final alreadyShown = _trendingProducts(productProvider)
        .map((p) => p.id)
        .toSet();
    final products = productProvider.newArrivals
        .where((p) => !alreadyShown.contains(p.id))
        .toList();
    if (products.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
          child: TechSectionHeader(
            title: 'New arrivals',
            onViewAll: widget.onNavigateToShop,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: _railHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
            itemCount: products.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) => SizedBox(
              width: _kRailCardWidth,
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

  // ─── 9. Trust row ──────────────────────────────────────────────────────

  /// Page footer.
///
/// The page deliberately stops adding product rails here - a third rail is
/// exactly the clutter this screen no longer has. What it was missing was a
/// *designed ending*, so the assurance strip became a proper panel that closes
/// the page instead of trailing off as a thin divider.
Widget _buildTrustRow() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
    child: Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF10294A), AppColors.navy],
        ),
        boxShadow: AppColors.glow(
          color: AppColors.blueLight,
          blur: 22,
          opacity: 0.16,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'WHY SHOP WITH US',
            style: AppTypography.badge.copyWith(
              color: AppColors.blueLight,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 14),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _TrustItem(
                  icon: Icons.local_shipping_outlined,
                  title: 'Fast delivery',
                  tag: 'EXPRESS',
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: _TrustItem(
                  icon: Icons.shield_outlined,
                  title: 'Secure checkout',
                  tag: 'VERIFIED',
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: _TrustItem(
                  icon: Icons.replay_rounded,
                  title: 'Easy returns',
                  tag: '30 DAYS',
                ),
              ),
            ],
          ),
        ],
      ),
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
    // Sits on the navy footer panel, so everything here is light-on-dark.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.blueLight.withValues(alpha: 0.16),
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.blueLight.withValues(alpha: 0.28),
            ),
          ),
          child: Icon(icon, size: 20, color: AppColors.blueLight),
        ),
        const SizedBox(height: 10),
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.navLabel.copyWith(
            color: AppColors.onPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          tag,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.badge.copyWith(
            color: AppColors.blueLight,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class _RailSkeleton extends StatelessWidget {
  const _RailSkeleton();

  @override
  Widget build(BuildContext context) {
    // Built from the same constants as the real rails (_railHeight,
    // _kRailCardWidth, the 16dp gutter and the 12dp card gap) so swapping to
    // loaded content never jumps 38dp. One ShimmerLoading wraps the whole
    // rail so the boxes inside share its ticker instead of starting their own.
    return ShimmerLoading(
      child: SizedBox(
        height: _HomeScreenState._railHeight,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
          itemCount: 3,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (_, _) => const SkeletonBox(
            width: _HomeScreenState._kRailCardWidth,
            borderRadius: 20,
            color: AppColors.onPrimary,
          ),
        ),
      ),
    );
  }
}
