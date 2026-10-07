import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/utils/currency_formatter.dart';
import '../../models/product_model.dart';
import '../../providers/cart_provider.dart';
import '../../widgets/curved_bottom_nav.dart';
import '../../providers/product_provider.dart';
import '../../providers/cms_provider.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/common/skeleton_box.dart';
import '../../widgets/product/product_card.dart';
import '../../widgets/product/product_card_skeleton.dart';
import '../../widgets/navigation/app_tabs.dart';
import 'product_detail_screen.dart';

class ShopScreen extends StatefulWidget {
  final void Function(AppTab)? onNavigateTab;
  final bool isActive;

  const ShopScreen({super.key, this.onNavigateTab, this.isActive = true});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  late final ScrollController _scrollController;
  bool _isScreenEntering = true;
  bool _isGridView = true;

  /// Drives the top bar's bottom border.
  final ValueNotifier<bool> _scrolledUnder = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
    _triggerScreenShimmer();
  }

  @override
  void didUpdateWidget(covariant ShopScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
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
        _scrollController.position.maxScrollExtent - 250) {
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

  void _showSortModal(BuildContext context, ProductProvider provider) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Sort Products',
                    style: AppTypography.headingMedium,
                  ),
                ),
                const SizedBox(height: 12),
                ...SortOption.values.map((sort) {
                  final isSelected = provider.selectedSort == sort;
                  return ListTile(
                    title: Text(
                      sort.label,
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_rounded,
                            color: AppColors.primary,
                            size: 20,
                          )
                        : null,
                    onTap: () {
                      provider.setSelectedSort(sort);
                      Navigator.pop(ctx);
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  static const double _cardDetailsExtent = 135;

  double _productCardAspectRatio(double maxWidth) {
    final cardWidth = (maxWidth - 32 - 12) / 2;
    return cardWidth / (cardWidth + _cardDetailsExtent);
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);
    final products = productProvider.paginatedProducts;
    final categories = [
      'All Products',
      ...productProvider.categories.map((c) => c.name),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Fixed header block: top bar + search, on a solid white background
          Container(
            color: AppColors.surface,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTopBarFixed(
                  bar: AppTopBar(
                    showLogo: true,
                    showDrawerButton: true,
                    onNavigateTab: widget.onNavigateTab,
                    scrolledUnder: _scrolledUnder,
                  ),
                ),
                _buildScreenHeading(),
                _buildSearchBlock(productProvider),
              ],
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
                    SliverToBoxAdapter(
                      child: _buildCategoryChips(categories, productProvider),
                    ),
                    SliverToBoxAdapter(child: _buildDeliveryNotice(context)),
                    SliverToBoxAdapter(
                      child: _buildToolbar(context, productProvider),
                    ),

                    if (_isScreenEntering ||
                        productProvider.isLoading ||
                        productProvider.isFiltering)
                      ..._buildShimmerProductGrid(context)
                    else if (products.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'No products found',
                          subtitle:
                              'Try adjusting your search or category filter',
                          buttonText: 'Clear filters',
                          onPressed: productProvider.clearFilters,
                        ),
                      )
                    else ...[
                      if (_isGridView)
                        SliverLayoutBuilder(
                          builder: (context, constraints) => SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                            sliver: SliverGrid(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    childAspectRatio: _productCardAspectRatio(
                                      constraints.crossAxisExtent,
                                    ),
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                  ),
                              delegate: SliverChildBuilderDelegate((
                                context,
                                index,
                              ) {
                                final product = products[index];
                                return _buildProductCard(product);
                              }, childCount: products.length),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate((
                              context,
                              index,
                            ) {
                              final product = products[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _buildProductCard(
                                  product,
                                  isListLayout: true,
                                ),
                              );
                            }, childCount: products.length),
                          ),
                        ),
                      if (productProvider.isLoadingMore)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                              child: SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: CurvedBottomNav.contentPadding(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScreenHeading() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        'All Products',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.spaceGrotesk(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          height: 1.2,
          color: AppColors.navy,
        ),
      ),
    ),
  );

  /// Search field pinned directly beneath the top bar as part of the fixed header block.
  Widget _buildSearchBlock(ProductProvider provider) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: TextField(
      onChanged: provider.setSearchQuery,
      style: AppTypography.bodyMedium.copyWith(color: AppColors.textPrimary),
      decoration: InputDecoration(
        hintText: 'Search laptops, phones, accessories...',
        hintStyle: AppTypography.bodyMedium.copyWith(
          color: AppColors.textMuted,
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: AppColors.textMuted,
          size: 20,
        ),
        suffixIcon: provider.searchQuery.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => provider.setSearchQuery(''),
              )
            : null,
        filled: true,
        fillColor: AppColors.surfaceMuted,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(999)),
          borderSide: BorderSide.none,
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(999)),
          borderSide: BorderSide.none,
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(999)),
          borderSide: BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
    ),
  );

  /// Category chips: primary when selected, surfaceMuted otherwise.
  Widget _buildCategoryChips(
    List<String> categories,
    ProductProvider productProvider,
  ) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: categories.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = categories[index];
          final isSelected =
              productProvider.selectedCategory.toLowerCase() ==
                  category.toLowerCase() ||
              (category == 'All Products' &&
                  productProvider.selectedCategory.toLowerCase() == 'all');

          return Material(
            color: isSelected ? AppColors.primary : AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(999),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                productProvider.setSearchQuery('');
                productProvider.setSelectedCategory(category);
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 13,
                    color: isSelected ? Colors.white : AppColors.navy,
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

  /// Small muted TechTag line under chips for free delivery note.
  Widget _buildDeliveryNotice(BuildContext context) {
    final threshold = Provider.of<CartProvider>(
      context,
      listen: false,
    ).freeShippingThreshold;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: Row(
        children: [
          const Icon(
            Icons.local_shipping_outlined,
            size: 14,
            color: AppColors.textMuted,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              'Free delivery over ${CurrencyFormatter.format(threshold)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall.copyWith(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// ONE row: "X results" on left; Sort (outlined pill) and grid/list toggle on right.
  Widget _buildToolbar(BuildContext context, ProductProvider provider) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${provider.filteredProducts.length} results',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => _showSortModal(context, provider),
              icon: const Icon(
                Icons.sort_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              label: Text(
                'Sort',
                style: GoogleFonts.spaceGrotesk(
                  color: AppColors.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                side: const BorderSide(color: AppColors.primary, width: 1.5),
                shape: const StadiumBorder(),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _toggleButton(
                    icon: Icons.grid_view_rounded,
                    isSelected: _isGridView,
                    tooltip: 'Grid view',
                    onTap: () => setState(() => _isGridView = true),
                  ),
                  _toggleButton(
                    icon: Icons.view_list_rounded,
                    isSelected: !_isGridView,
                    tooltip: 'List view',
                    onTap: () => setState(() => _isGridView = false),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _toggleButton({
    required IconData icon,
    required bool isSelected,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: isSelected ? Colors.white : AppColors.textMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProductCard(ProductModel product, {bool isListLayout = false}) =>
      ProductCard(
        product: product,
        isListLayout: isListLayout,
        heroTag: productImageHeroTag(product),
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

  Widget _buildListSkeleton() => Container(
    height: 192,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    ),
    child: Row(
      children: [
        const SkeletonBox(width: 128, height: 160, borderRadius: 14),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SkeletonBox(width: 72, height: 10),
              const SizedBox(height: 8),
              const SkeletonBox(width: double.infinity, height: 14),
              const SizedBox(height: 4),
              const SkeletonBox(width: 90, height: 14),
              const Spacer(),
              const SkeletonBox(width: 100, height: 20),
            ],
          ),
        ),
      ],
    ),
  );

  List<Widget> _buildShimmerProductGrid(BuildContext context) {
    if (!_isGridView) {
      return <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _buildListSkeleton(),
              childCount: 4,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(height: CurvedBottomNav.contentPadding(context)),
        ),
      ];
    }

    return <Widget>[
      SliverLayoutBuilder(
        builder: (context, constraints) => SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: _productCardAspectRatio(
                constraints.crossAxisExtent,
              ),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) => const ProductCardSkeleton(),
              childCount: 6,
            ),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: SizedBox(height: CurvedBottomNav.contentPadding(context)),
      ),
    ];
  }
}
