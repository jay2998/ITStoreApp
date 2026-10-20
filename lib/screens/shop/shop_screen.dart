import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_assets.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../models/product_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/cms_provider.dart';
import '../../providers/product_provider.dart';
import '../../core/theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/error_state.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/common/skeleton_box.dart';
import '../../widgets/navigation/app_nav_bar.dart';
import '../../widgets/navigation/app_tabs.dart';
import '../../widgets/product/product_card.dart';
import '../../widgets/product/product_card_skeleton.dart';
import '../../widgets/tech/dot_grid.dart';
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

  /// Focuses the header search field when the top-bar search action is tapped.
  final FocusNode _searchFocusNode = FocusNode();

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
    _searchFocusNode.dispose();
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
      backgroundColor: AppColors.onPrimary,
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

  /// Label for the "no category filter" chip.
  static const String _allCategoryLabel = 'All';

  /// Height of the fixed info block under each grid image.
  static const double _cardDetailsExtent = ProductCard.gridDetailsExtent;

  double _productCardAspectRatio(double maxWidth) {
    final cardWidth = (maxWidth - 32 - 12) / 2;
    final cardHeight =
        cardWidth / ProductCard.imageAspectRatio + _cardDetailsExtent;
    return cardWidth / cardHeight;
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);
    final products = productProvider.paginatedProducts;
    final categories = [
      _allCategoryLabel,
      ...productProvider.catalogueCategories,
    ];

    return Scaffold(
      backgroundColor: AppColors.onPrimary,
      body: Column(
        children: [
          // Sticky header block: top bar, masthead, search, merged category chips,
          // active filter chips
          Container(
            color: AppColors.surface,
            child: Stack(
              children: [
                // A faint engineering grid behind the header. Decorative and
                // non-interactive, and kept light enough that the chips and
                // search field stay perfectly legible on top of it.
                Positioned.fill(
                  child: DotGrid(
                    opacity: 0.16,
                    spacing: 14,
                    dotRadius: 1.1,
                    color: AppColors.primary,
                  ),
                ),
                // Cool wash from the top so the header reads as a lit panel
                // rather than plain white.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.primary.withValues(alpha: 0.04),
                          AppColors.primary.withValues(alpha: 0),
                        ],
                        stops: [0.0, 0.55],
                      ),
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppTopBarFixed(
                      bar: AppTopBar(
                        showLogo: true,
                        showDrawerButton: true,
                        showSearch: true,
                        onSearch: _searchFocusNode.requestFocus,
                        scrolledUnder: _scrolledUnder,
                      ),
                    ),
                    _buildScreenHeading(productProvider),
                    _buildSearchBlock(productProvider),
                    _buildCategoryChips(categories, productProvider),
                    _buildBrandChips(productProvider),
                    _buildActiveFiltersRow(context, productProvider),
                    _buildDeliveryNotice(context),
                    // Crisp edge so the header reads as a fixed console
                    // rather than bleeding into the grid below.
                    Container(
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.primary.withValues(alpha: 0),
                            AppColors.primary,
                            AppColors.primary.withValues(alpha: 0),
                          ],
                          stops: [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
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
                    SliverToBoxAdapter(
                      child: _buildToolbar(context, productProvider),
                    ),

                    if (_isScreenEntering ||
                        productProvider.isLoading ||
                        productProvider.isFiltering)
                      ..._buildShimmerProductGrid(context)
                    else if (productProvider.errorMessage != null &&
                        products.isEmpty)
                      // A real fetch failure must not masquerade as "no
                      // matches": the empty state's Clear filters button
                      // cannot re-run a failed load.
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: ErrorState(
                          message: productProvider.errorMessage!,
                          onRetry: productProvider.loadProducts,
                        ),
                      )
                    else if (products.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _buildEmptyState(context, productProvider),
                      )
                    else ...[
                      if (_isGridView)
                        SliverLayoutBuilder(
                          builder: (context, constraints) => SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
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
                                return _StaggeredCard(
                                  index: index,
                                  child: _buildProductCard(product),
                                );
                              }, childCount: products.length),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate((
                              context,
                              index,
                            ) {
                              final product = products[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _StaggeredCard(
                                  index: index,
                                  child: _buildProductCard(
                                    product,
                                    isListLayout: true,
                                  ),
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
                          height: AppNavBar.contentPadding(context),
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

  /// Catalogue masthead: an eyebrow, the title, and a live count readout.
  ///
  /// The count is the one thing that changes as you filter, so presenting it as
  /// an instrument readout gives the screen a technical anchor without adding
  /// another control to navigate.
  Widget _buildScreenHeading(ProductProvider provider) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          width: 3,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.blueLight, AppColors.primary],
            ),
            boxShadow: AppColors.glow(
              color: AppColors.blueLight,
              blur: 10,
              opacity: 0.5,
              offset: const Offset(0, 0),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'CATALOGUE',
                style: AppTypography.badge.copyWith(
                  color: AppColors.textMuted,
                  letterSpacing: 1.6,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
              Text(
                AppAssets.allProductsLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.h2.copyWith(
                  color: AppColors.navy,
                  fontSize: 18,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: AppRadius.pillBorder,
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: AppColors.blueLight,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${provider.filteredProducts.length}',
                style: AppTypography.badge.copyWith(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  /// Search field pinned directly beneath the top bar as part of the fixed header block.
  Widget _buildSearchBlock(ProductProvider provider) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
    child: TextField(
      focusNode: _searchFocusNode,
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
          vertical: 12,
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

  /// Merged horizontally scrollable category chip row.
  ///
  /// The row is 48 tall so each chip meets the minimum tap target; the pill
  /// look comes from the fill + radius, not from a shorter row.
  Widget _buildCategoryChips(
    List<String> categories,
    ProductProvider productProvider,
  ) => Padding(
    padding: const EdgeInsets.only(top: 2, bottom: 4),
    child: SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: categories.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = categories[index];
          final isAll = category == _allCategoryLabel;
          final selectedCategory = productProvider.selectedCategory
              .toLowerCase();
          final isSelected = isAll
              ? (selectedCategory == 'all' ||
                    selectedCategory == 'all products')
              : selectedCategory == category.toLowerCase();

          return Material(
            color: isSelected ? AppColors.primary : AppColors.surfaceMuted,
            borderRadius: AppRadius.pillBorder,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                productProvider.setSearchQuery('');
                productProvider.setSelectedCategory(
                  isAll ? AppAssets.allProductsLabel : category,
                );
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.button.copyWith(
                    fontSize: 12.5,
                    color: isSelected ? AppColors.onPrimary : AppColors.navy,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  /// Brand shortcuts. These used to be a second chip row on Home, which put
  /// two competing filter rows above the hero; they now sit with the rest of
  /// the Shop filter instead.
  ///
  /// 48 tall like the category row so the pills keep a full-size tap target.
  Widget _buildBrandChips(ProductProvider productProvider) {
    const brands = <String>[
      'Apple',
      'Samsung',
      'Sony',
      'Asus',
      'Razer',
      'Dell',
      'Lenovo',
    ];
    final query = productProvider.searchQuery.trim().toLowerCase();

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: SizedBox(
        height: 48,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: brands.length,
          separatorBuilder: (context, index) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final brand = brands[index];
            final isSelected = query == brand.toLowerCase();

            return Material(
              color: isSelected ? AppColors.tint : AppColors.surfaceMuted,
              borderRadius: AppRadius.pillBorder,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  if (isSelected) {
                    productProvider.setSearchQuery('');
                  } else {
                    productProvider.setSelectedCategory(
                      AppAssets.allProductsLabel,
                    );
                    productProvider.setSearchQuery(brand);
                  }
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    brand,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: AppTextStyles.button.copyWith(
                      fontSize: 12.5,
                      color: isSelected ? AppColors.primary : AppColors.navy,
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

  /// Active filter chips with removable 'x' icon and 'Clear all' action.
  Widget _buildActiveFiltersRow(
    BuildContext context,
    ProductProvider provider,
  ) {
    final hasCategoryFilter =
        provider.selectedCategory.toLowerCase() != 'all' &&
        provider.selectedCategory.toLowerCase() != 'all products';
    final hasSearchFilter = provider.searchQuery.isNotEmpty;
    final hasSortFilter = provider.selectedSort != SortOption.featured;

    if (!hasCategoryFilter && !hasSearchFilter && !hasSortFilter) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            Text(
              'Active:',
              style: AppTypography.bodySmall.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(width: 8),
            if (hasCategoryFilter)
              _ActiveFilterChip(
                label: provider.selectedCategory,
                onRemove: () =>
                    provider.setSelectedCategory(AppAssets.allProductsLabel),
              ),
            if (hasSearchFilter)
              _ActiveFilterChip(
                label: '"${provider.searchQuery}"',
                onRemove: () => provider.setSearchQuery(''),
              ),
            if (hasSortFilter)
              _ActiveFilterChip(
                label: provider.selectedSort.label,
                onRemove: () => provider.setSelectedSort(SortOption.featured),
              ),
            const SizedBox(width: 4),
            InkWell(
              onTap: provider.clearFilters,
              borderRadius: BorderRadius.circular(12),
              // 44 tall so the text action clears the minimum tap target.
              child: SizedBox(
                height: 44,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Center(
                    child: Text(
                      'Clear all',
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryNotice(BuildContext context) {
    final threshold = Provider.of<CartProvider>(
      context,
      listen: false,
    ).freeShippingThreshold;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
      child: Row(
        children: [
          const Icon(
            Icons.local_shipping_outlined,
            size: 13,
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

  /// ONE compact control strip: result readout on the left; Sort button and the
  /// Grid/List toggle grouped on the right like a hardware control cluster.
  Widget _buildToolbar(BuildContext context, ProductProvider provider) {
    final count = provider.filteredProducts.length;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: AppColors.blueLight,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count ',
            style: AppTypography.badge.copyWith(
              color: AppColors.navy,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          Flexible(
            child: Text(
              count == 1 ? 'RESULT' : 'RESULTS',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.badge.copyWith(
                color: AppColors.textMuted,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Flexible + scale-down: at large text scales the sort control
          // shrinks instead of pushing the fixed 96dp toggle cluster out of
          // the row.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => _showSortModal(context, provider),
                icon: const Icon(
                  Icons.sort_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
                label: Text(
                  'Sort',
                  style: AppTextStyles.button.copyWith(
                    fontSize: 13,
                    color: AppColors.primary,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  side: const BorderSide(color: AppColors.primary, width: 1.5),
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: AppRadius.pillBorder,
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
  }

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
                  color: isSelected ? AppColors.onPrimary : AppColors.textMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, ProductProvider provider) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 120,
              height: 120,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: AppColors.tint,
                      shape: BoxShape.circle,
                      boxShadow: AppColors.glow(
                        color: AppColors.blueLight,
                        blur: 24,
                        opacity: 0.25,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.search_off_rounded,
                    size: 48,
                    color: AppColors.primary,
                  ),
                  Positioned(
                    top: 8,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        shape: BoxShape.circle,
                        boxShadow: AppColors.softShadow,
                      ),
                      child: const Icon(
                        Icons.filter_alt_off_rounded,
                        size: 18,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No products match your filters',
              textAlign: TextAlign.center,
              style: AppTextStyles.h2.copyWith(color: AppColors.navy),
            ),
            const SizedBox(height: 8),
            Text(
              'Try a different category or clear search terms to see everything.',
              textAlign: TextAlign.center,
              style: AppTypography.bodyMedium.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: provider.clearFilters,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Clear filters'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ],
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

  /// One shimmer pulse for the whole skeleton card: the nested SkeletonBoxes
  /// detect the ShimmerPulse above and stop owning their own tickers.
  Widget _buildListSkeleton() => ShimmerLoading(
    child: Container(
      height: 116,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const SkeletonBox(width: 96, height: 96, borderRadius: 16),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                SkeletonBox(width: double.infinity, height: 12),
                SizedBox(height: 6),
                SkeletonBox(width: 90, height: 12),
                SizedBox(height: 8),
                SkeletonBox(width: 48, height: 16, borderRadius: 8),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _buildShimmerProductGrid(BuildContext context) {
    if (!_isGridView) {
      return <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _buildListSkeleton(),
              childCount: 4,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(height: AppNavBar.contentPadding(context)),
        ),
      ];
    }

    return <Widget>[
      SliverLayoutBuilder(
        builder: (context, constraints) => SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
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
        child: SizedBox(height: AppNavBar.contentPadding(context)),
      ),
    ];
  }
}

class _StaggeredCard extends StatefulWidget {
  final int index;
  final Widget child;

  const _StaggeredCard({required this.index, required this.child});

  @override
  State<_StaggeredCard> createState() => _StaggeredCardState();
}

class _StaggeredCardState extends State<_StaggeredCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

    _offset = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    final delayMs = math.min(widget.index, 7) * 40;
    _timer = Timer(Duration(milliseconds: delayMs), () {
      if (mounted) {
        if (appAnimationsEnabled(context)) {
          _controller.forward();
        } else {
          _controller.value = 1.0;
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!appAnimationsEnabled(context)) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _offset, child: widget.child),
    );
  }
}

class _ActiveFilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onRemove;

  const _ActiveFilterChip({required this.label, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      // The ✕ hit box (40dp below) sets the pill height, so the old 4dp
      // vertical padding would have ballooned the chip to ~48 tall.
      padding: const EdgeInsets.fromLTRB(10, 0, 4, 0),
      decoration: BoxDecoration(
        color: AppColors.tint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTypography.bodySmall.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 4),
          Semantics(
            button: true,
            label: 'Remove filter',
            child: GestureDetector(
              onTap: onRemove,
              behavior: HitTestBehavior.opaque,
              child: const SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
