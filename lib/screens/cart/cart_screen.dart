import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../core/utils/currency_formatter.dart';
import '../../providers/cart_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/cart/cart_item_tile.dart';
import '../../widgets/cart/free_shipping_progress.dart';
import '../../widgets/common/app_snackbar.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/navigation/app_tabs.dart';
import '../checkout/checkout_screen.dart';

class CartScreen extends StatefulWidget {
  final VoidCallback onNavigateToShop;
  final void Function(AppTab)? onNavigateTab;

  const CartScreen({
    super.key,
    required this.onNavigateToShop,
    this.onNavigateTab,
  });

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _promoController = TextEditingController();

  /// Drives the top bar's bottom border.
  final ValueNotifier<bool> _scrolledUnder = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _promoController.dispose();
    _scrolledUnder.dispose();
    super.dispose();
  }

  void _applyCoupon() async {
    final code = _promoController.text.trim();
    if (code.isEmpty) return;

    final cart = Provider.of<CartProvider>(context, listen: false);
    final success = await cart.applyPromo(code);

    if (!mounted) return;

    if (success) {
      AppSnackbar.success(context, 'Promo code "$code" applied!');
      _promoController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);
    final items = cart.items;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppTopBar(
        scrolledUnder: _scrolledUnder,
        showLogo: true,
        showDrawerButton: true,
      ),
      body: TopBarScrollSync(
        notifier: _scrolledUnder,
        child: RefreshIndicator(
          color: AppColors.primary,
          backgroundColor: AppColors.onPrimary,
          onRefresh: () => cart.fetchCart(),
          child: items.isEmpty
              ? CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: EmptyState(
                          icon: Icons.shopping_bag_outlined,
                          title: 'Your bag is empty',
                          subtitle: 'Discover our latest tech, laptops, phones and accessories.',
                          buttonText: 'Browse products',
                          onPressed: widget.onNavigateToShop,
                        ),
                      ),
                    ),
                  ],
                )
              : CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: _buildCartSlivers(cart),
                ),
        ),
      ),
      bottomNavigationBar: items.isEmpty ? null : _buildCheckoutBar(cart),
    );
  }

  List<Widget> _buildCartSlivers(CartProvider cart) {
    final items = cart.items;

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.base,
          AppSpacing.base,
          AppSpacing.base,
          0,
        ),
        sliver: SliverToBoxAdapter(
          child: FreeShippingProgress(
            currentSubtotal: cart.subtotal,
            threshold: cart.freeShippingThreshold,
          ),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.lg)),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
        sliver: SliverList.separated(
          itemCount: items.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final item = items[index];
            return Dismissible(
              key: Key('cart-item-${item.id}'),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                decoration: BoxDecoration(
                  color: AppColors.error,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(Icons.delete_rounded, color: Colors.white),
              ),
              onDismissed: (_) {
                final removedItem = item;
                cart.removeItem(item.id);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${removedItem.title} removed from bag'),
                    backgroundColor: AppColors.navy,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    action: SnackBarAction(
                      label: 'UNDO',
                      textColor: AppColors.blueLight,
                      onPressed: () {
                        cart.addToCart(
                          removedItem.productId,
                          quantity: removedItem.quantity,
                        );
                      },
                    ),
                  ),
                );
              },
              child: CartItemTile(
                item: item,
                onQuantityChanged: (q) => cart.updateQuantity(item.id, q),
                onRemove: () => cart.removeItem(item.id),
              ),
            );
          },
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.lg)),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
        sliver: SliverToBoxAdapter(
          child: _PromoCollapsibleCard(
            cart: cart,
            controller: _promoController,
            onApply: _applyCoupon,
          ),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.lg)),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.base,
          0,
          AppSpacing.base,
          AppSpacing.base,
        ),
        sliver: SliverToBoxAdapter(child: _buildSummaryCard(cart)),
      ),
    ];
  }

  Widget _buildSummaryCard(CartProvider cart) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgBorder,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          _summaryRow('Subtotal', CurrencyFormatter.format(cart.subtotal)),
          const SizedBox(height: AppSpacing.md),
          _summaryRow(
            'Delivery',
            cart.shippingFee == 0
                ? 'FREE'
                : CurrencyFormatter.format(cart.shippingFee),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckoutBar(CartProvider cart) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.base,
          AppSpacing.md,
          AppSpacing.base,
          AppSpacing.md,
        ),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
          boxShadow: AppColors.softShadow,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Estimated total', style: AppTypography.bodySmall),
                  const SizedBox(height: 2),
                  Text(
                    CurrencyFormatter.format(cart.grandTotal),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.price.copyWith(fontSize: 20),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            SizedBox(
              width: 152,
              height: 52,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.lgBorder,
                  ),
                ),
                child: Text(
                  'Checkout',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.button.copyWith(
                    color: AppColors.onPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value, {Color? valueColor}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(
          value,
          style: AppTypography.bodyMedium.copyWith(
            fontWeight: FontWeight.w600,
            color: valueColor ?? AppColors.textPrimary,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _PromoCollapsibleCard extends StatefulWidget {
  final CartProvider cart;
  final TextEditingController controller;
  final VoidCallback onApply;

  const _PromoCollapsibleCard({
    required this.cart,
    required this.controller,
    required this.onApply,
  });

  @override
  State<_PromoCollapsibleCard> createState() => _PromoCollapsibleCardState();
}

class _PromoCollapsibleCardState extends State<_PromoCollapsibleCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final appliedCode = widget.cart.appliedPromo?.code;
    const label = 'Promo code';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgBorder,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: AppRadius.lgBorder,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(
                    Icons.local_offer_outlined,
                    size: 20,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      appliedCode != null
                          ? 'Promo applied: $appliedCode'
                          : label,
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: appliedCode != null
                            ? AppColors.primary
                            : AppColors.navy,
                      ),
                    ),
                  ),
                  Icon(
                    _expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 250),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: widget.controller,
                          textCapitalization: TextCapitalization.characters,
                          onSubmitted: (_) => widget.onApply(),
                          decoration: InputDecoration(
                            hintText: 'Enter promo code',
                            hintStyle: AppTypography.bodySmall,
                            isDense: true,
                            filled: true,
                            fillColor: AppColors.background,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: AppRadius.pillBorder,
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: AppRadius.pillBorder,
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: AppRadius.pillBorder,
                              borderSide: const BorderSide(
                                color: AppColors.primary,
                                width: 1.6,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          onPressed: widget.cart.isCheckingPromo
                              ? null
                              : widget.onApply,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.onPrimary,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                            ),
                            shape: const StadiumBorder(),
                          ),
                          child: widget.cart.isCheckingPromo
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.onPrimary,
                                  ),
                                )
                              : Text(
                                  'Apply',
                                  style: AppTypography.button.copyWith(
                                    color: AppColors.onPrimary,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                  if (appliedCode != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.primary,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Code "$appliedCode" applied · you saved ${CurrencyFormatter.format(widget.cart.discount)}',
                            style: AppTypography.bodySmall.copyWith(
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove promo code',
                          onPressed: widget.cart.removePromo,
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ] else if (widget.cart.promoError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      widget.cart.promoError!,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
