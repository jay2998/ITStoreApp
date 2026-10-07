import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/utils/currency_formatter.dart';
import '../../models/cart_model.dart';
import '../../models/order_model.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/common/app_snackbar.dart';
import '../../widgets/common/custom_button.dart';
import '../orders/order_detail_screen.dart';

class OrderSuccessScreen extends StatefulWidget {
  final OrderModel order;

  const OrderSuccessScreen({super.key, required this.order});

  @override
  State<OrderSuccessScreen> createState() => _OrderSuccessScreenState();
}

class _OrderSuccessScreenState extends State<OrderSuccessScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _celebration;

  @override
  void initState() {
    super.initState();
    _celebration = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
  }

  @override
  void dispose() {
    _celebration.dispose();
    super.dispose();
  }

  void _copyOrderNumber() {
    final reference = '#${widget.order.id}';
    Clipboard.setData(ClipboardData(text: reference));
    AppSnackbar.success(context, 'Order number $reference copied');
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Below 700dp height the pinned bar leaves the summary card clipped,
            // so the actions join the scroll content instead.
            final actionsInline = constraints.maxHeight < 700 ||
                MediaQuery.sizeOf(context).height < 700;

            return actionsInline
                ? SingleChildScrollView(
                    padding: _scrollPadding,
                    child: _buildContent(order, includeActions: true),
                  )
                : Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: _scrollPadding,
                          child: _buildContent(order),
                        ),
                      ),
                      _buildActions(),
                    ],
                  );
          },
        ),
      ),
    );
  }

  static const EdgeInsets _scrollPadding = EdgeInsets.fromLTRB(
    AppSpacing.base,
    AppSpacing.xl,
    AppSpacing.base,
    AppSpacing.base,
  );

  Widget _buildContent(OrderModel order, {bool includeActions = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCelebration(),
        const SizedBox(height: AppSpacing.xl),
        Text(
          'Order placed!',
          textAlign: TextAlign.center,
          style: AppTypography.displayMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Order ${_orderReference(order)} is confirmed. '
          "We'll call or SMS you to confirm before dispatch.",
          textAlign: TextAlign.center,
          style: AppTypography.bodyMedium.copyWith(
            color: AppColors.textSecondary,
            height: 1.6,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _buildSummaryCard(order),
        if (includeActions) _buildActions(embedded: true),
      ],
    );
  }

  String _orderReference(OrderModel order) => '#${order.id}';

  // ─── Celebration ───────────────────────────────────────────────────────

  /// Flat ink circle with a white check, one-time scale in.
  Widget _buildCelebration() {
    return SizedBox(
      height: 168,
      child: Center(
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.7, end: 1).animate(
            CurvedAnimation(
              parent: _celebration,
              curve: const Interval(0, 0.7, curve: Curves.easeOutCubic),
            ),
          ),
          child: Container(
            width: 104,
            height: 104,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 52,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  // ─── Summary card ──────────────────────────────────────────────────────

  Widget _buildSummaryCard(OrderModel order) {
    final address = order.address;
    final hasAddress = address != null;
    final items = order.items;
    final isCashOnDelivery = order.paymentMethod.toLowerCase() == 'cod';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCopyableReference(order),
          const Divider(height: AppSpacing.xl, color: AppColors.border),
          _buildRow(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Payment method',
            value: order.paymentMethod == 'cod'
                ? 'Cash on Delivery'
                : 'JazzCash',
          ),
          if (hasAddress) ...[
            const Divider(height: AppSpacing.xl, color: AppColors.border),
            Text(
              'Delivery address',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (address.fullName.trim().isNotEmpty)
              _buildAddressLine(Icons.person_outline_rounded, address.fullName),
            if (address.phone.trim().isNotEmpty)
              _buildAddressLine(Icons.phone_outlined, address.phone),
            if (address.street.trim().isNotEmpty)
              _buildAddressLine(Icons.home_outlined, address.street),
            _buildAddressLine(
              Icons.location_city_outlined,
              <String>[
                address.city.trim(),
                address.postalCode.trim(),
              ].where((part) => part.isNotEmpty).join('  '),
            ),
          ],
          if (items.isNotEmpty) ...[
            const Divider(height: AppSpacing.xl, color: AppColors.border),
            Text(
              'Items (${items.length})',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _buildItemRow(item),
              ),
          ],
          const Divider(height: AppSpacing.xl, color: AppColors.border),
          _buildRow(
            icon: Icons.receipt_long_outlined,
            // Nothing is paid up front for Cash on Delivery, so the figure is
            // the amount owed on delivery rather than a receipt.
            label: isCashOnDelivery ? 'Order total' : 'Total paid',
            value: CurrencyFormatter.format(order.total),
            emphasizeValue: true,
          ),
        ],
      ),
    );
  }

  Widget _buildCopyableReference(OrderModel order) {
    return Material(
      color: Colors.transparent,
      child: Semantics(
        button: true,
        container: true,
        label: 'Copy order number ${_orderReference(order)}',
        child: InkWell(
          onTap: _copyOrderNumber,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.tag_rounded,
                  size: 20,
                  color: AppColors.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Order number',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _orderReference(order),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyMedium.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                const Icon(
                  Icons.copy_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow({
    required IconData icon,
    required String label,
    required String value,
    bool emphasizeValue = false,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: emphasizeValue
                ? AppTypography.price.copyWith(fontSize: 17)
                : AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildAddressLine(IconData icon, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.textMuted),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textPrimary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemRow(CartItemModel item) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(10),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: CachedNetworkImage(
              imageUrl: item.resolvedImage,
              fit: BoxFit.contain,
              memCacheWidth: 140,
              errorWidget: (context, url, error) => const Icon(
                Icons.devices_other_rounded,
                size: 18,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySmall.copyWith(height: 1.3),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          '×${item.quantity}',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textMuted,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          CurrencyFormatter.format(item.itemTotal),
          style: AppTypography.bodySmall.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  // ─── Actions ───────────────────────────────────────────────────────────

  Widget _buildActions({bool embedded = false}) {
    return Container(
      padding: embedded
          ? const EdgeInsets.only(top: AppSpacing.xl)
          : EdgeInsets.fromLTRB(
              AppSpacing.base,
              AppSpacing.md,
              AppSpacing.base,
              AppSpacing.md + MediaQuery.paddingOf(context).bottom,
            ),
      decoration: embedded
          ? null
          : const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomButton(
            text: 'Track order',
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => OrderDetailScreen(
                    orderId: widget.order.id,
                    initialOrder: widget.order,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          CustomButton(
            text: 'Continue shopping',
            isOutlined: true,
            onPressed: () {
              Navigator.popUntil(context, (route) => route.isFirst);
            },
          ),
        ],
      ),
    );
  }
}
