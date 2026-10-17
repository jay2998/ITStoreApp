import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../models/order_model.dart';
import '../../providers/order_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/common/app_image.dart';
import '../../widgets/common/app_snackbar.dart';
import '../../widgets/common/error_state.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/common/skeleton_box.dart';

/// Shimmer stand-in for the order detail layout while it loads.
/// Mirrors the real order-detail stack (date line, tracker, courier card,
/// items card) so the shimmer silhouette matches the content it replaces.
class _OrderDetailSkeleton extends StatelessWidget {
  static final BoxDecoration _cardDecoration = BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: AppColors.border),
  );

  @override
  Widget build(BuildContext context) {
    return ShimmerLoading(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonBox(height: 12, width: 140, borderRadius: 6),
          const SizedBox(height: AppSpacing.base),
          _trackerCard(),
          const SizedBox(height: AppSpacing.lg),
          _courierCard(),
          const SizedBox(height: AppSpacing.lg),
          _itemsCard(),
        ],
      ),
    );
  }

  Widget _trackerCard() => Container(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.base,
      AppSpacing.md,
      AppSpacing.md,
    ),
    decoration: _cardDecoration,
    child: Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) Expanded(child: _trackerSegment(i)),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        const Row(
          children: [
            SkeletonBox(width: 16, height: 16, borderRadius: 8),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: SkeletonBox(height: 12, borderRadius: 6)),
          ],
        ),
      ],
    ),
  );

  Widget _trackerSegment(int index) {
    const labelWidths = <double>[64, 52, 40, 48];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (index > 0)
              const Expanded(child: SkeletonBox(height: 2, borderRadius: 1)),
            const SkeletonBox(width: 34, height: 34, borderRadius: 17),
            if (index < 3)
              const Expanded(child: SkeletonBox(height: 2, borderRadius: 1)),
          ],
        ),
        const SizedBox(height: 6),
        SkeletonBox(height: 10, width: labelWidths[index], borderRadius: 5),
      ],
    );
  }

  Widget _courierCard() => Container(
    padding: const EdgeInsets.all(AppSpacing.base),
    decoration: _cardDecoration,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            SkeletonBox(width: 36, height: 36, borderRadius: 10),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: SkeletonBox(height: 14, borderRadius: 6)),
          ],
        ),
        const SizedBox(height: AppSpacing.base),
        Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.xs,
            AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: const Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SkeletonBox(height: 10, width: 90, borderRadius: 5),
                    SizedBox(height: 6),
                    SkeletonBox(height: 12, width: 130, borderRadius: 6),
                  ],
                ),
              ),
              SizedBox(width: 48),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const SkeletonBox(height: 48, width: double.infinity, borderRadius: 14),
      ],
    ),
  );

  Widget _itemsCard() => Container(
    padding: const EdgeInsets.all(AppSpacing.base),
    decoration: _cardDecoration,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SkeletonBox(height: 14, width: 130, borderRadius: 6),
        const SizedBox(height: AppSpacing.md),
        _itemRow(0),
        _itemRow(1),
      ],
    ),
  );

  Widget _itemRow(int index) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SkeletonBox(width: 56, height: 56, borderRadius: 12),
        const SizedBox(width: AppSpacing.md),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SkeletonBox(height: 12, width: double.infinity, borderRadius: 6),
              SizedBox(height: 8),
              SkeletonBox(height: 10, width: 90, borderRadius: 5),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        SkeletonBox(height: 12, width: index.isEven ? 56 : 48, borderRadius: 6),
      ],
    ),
  );
}

class OrderDetailScreen extends StatefulWidget {
  final dynamic orderId;
  final OrderModel? initialOrder;

  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.initialOrder,
  });

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  OrderModel? _order;
  bool _isLoading = false;

  final List<Map<String, dynamic>> _statusFlow = [
    {
      'key': 'pending',
      'label': 'Order Placed',
      'icon': Icons.assignment_outlined,
      'desc': 'We have received your order and are reviewing it.',
    },
    {
      'key': 'processing',
      'label': 'Processing',
      'icon': Icons.inventory_2_outlined,
      'desc': 'Your order is being prepared for shipment.',
    },
    {
      'key': 'shipped',
      'label': 'Shipped',
      'icon': Icons.local_shipping_outlined,
      'desc': 'Your order has left our facility and is on its way.',
    },
    {
      'key': 'delivered',
      'label': 'Delivered',
      'icon': Icons.check_circle_outline_rounded,
      'desc': 'Your order has been delivered.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _order = widget.initialOrder;
    _fetchDetails();
  }

  /// Reloads the detail payload. Returns a real future so pull-to-refresh can
  /// await it: it used to be `void async`, which made RefreshIndicator's
  /// spinner disappear at the first await while the fetch was still running.
  Future<void> _fetchDetails() async {
    if (_order == null) setState(() => _isLoading = true);
    final provider = Provider.of<OrderProvider>(context, listen: false);
    final fetched = await provider.fetchOrderDetail(widget.orderId);
    if (mounted) {
      setState(() {
        if (fetched != null) {
          // If the server omitted the total, fall back to the client value
          // carried by initialOrder (the value the client calculated at
          // checkout time).
          final fallback = widget.initialOrder;
          _order = (fetched.total == 0.0 && (fallback?.total ?? 0.0) > 0.0)
              ? OrderModel(
                  id: fetched.id,
                  date: fetched.date,
                  status: fetched.status,
                  total: fallback!.total,
                  subtotal: fetched.subtotal,
                  shippingFee: fetched.shippingFee,
                  discount: fetched.discount,
                  paymentMethod: fetched.paymentMethod,
                  address: fetched.address ?? fallback.address,
                  items: fetched.items.isEmpty ? fallback.items : fetched.items,
                  shipment: fetched.shipment,
                  confirmedAt: fetched.confirmedAt,
                  shippedAt: fetched.shippedAt,
                  deliveredAt: fetched.deliveredAt,
                )
              : fetched;
        }
        _isLoading = false;
      });
    }
  }

  int _getCurrentStageIndex(String status) {
    final norm = status.toLowerCase();
    final idx = _statusFlow.indexWhere((s) => s['key'] == norm);
    return idx != -1 ? idx : 0;
  }

  void _copyTrackingNumber(String trackingNumber) {
    Clipboard.setData(ClipboardData(text: trackingNumber));
    AppSnackbar.success(context, 'Tracking number copied');
  }

  @override
  Widget build(BuildContext context) {
    final appBarTitle = widget.orderId == null
        ? 'Order'
        : 'Order #${widget.orderId}';

    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: _buildAppBar(appBarTitle),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.base),
          child: _OrderDetailSkeleton(),
        ),
      );
    }

    final order = _order;
    if (order == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: _buildAppBar(appBarTitle),
        body: ErrorState(
          message: 'We could not load this order. Please try again.',
          onRetry: _fetchDetails,
        ),
      );
    }

    final isCancelled = order.status.toLowerCase() == 'cancelled';
    final currentStage = _getCurrentStageIndex(order.status);
    final formattedDate = DateFormatter.display.format(order.date);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildAppBar('Order #${order.id}'),
      body: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.onPrimary,
        onRefresh: _fetchDetails,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          // Pushed route: no floating nav pill covers this page, so the tail
          // is a plain 24dp instead of the pill's reserved height.
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Placed on $formattedDate', style: AppTypography.bodySmall),
              const SizedBox(height: AppSpacing.base),

              if (isCancelled)
                _CancelledBanner()
              else
                _buildTracker(order, currentStage),

              if (order.shipment != null &&
                  order.shipment!.trackingNumber != null) ...[
                const SizedBox(height: AppSpacing.lg),
                _buildCourierCard(order),
              ],

              const SizedBox(height: AppSpacing.lg),

              _buildItemsCard(order),

              const SizedBox(height: AppSpacing.lg),

              _buildSummaryCard(order),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(String title) => AppBar(
    backgroundColor: AppColors.surface,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    centerTitle: true,
    title: Text(title, style: AppTypography.headingMedium),
    leading: IconButton(
      tooltip: 'Go back',
      icon: const Icon(
        Icons.arrow_back_ios_new_rounded,
        size: 18,
        color: AppColors.textPrimary,
      ),
      onPressed: () => Navigator.pop(context),
    ),
  );

  // ─── Tracker ───────────────────────────────────────────────────────────

  Widget _buildTracker(OrderModel order, int currentStage) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.base,
        AppSpacing.md,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < _statusFlow.length; i++)
                Expanded(child: _buildTrackerSegment(i, currentStage)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Icon(
                _statusFlow[currentStage]['icon'] as IconData,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  _statusFlow[currentStage]['desc'] as String,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrackerSegment(int index, int currentStage) {
    final isDone = index < currentStage;
    final isCurrent = index == currentStage;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (index > 0)
              Expanded(
                child: Container(
                  height: 2,
                  color: index <= currentStage
                      ? AppColors.primary
                      : AppColors.border,
                ),
              ),
            SizedBox(
              width: 34,
              height: 34,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDone || isCurrent
                      ? AppColors.primary
                      : AppColors.background,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isCurrent
                        ? AppColors.primary
                        : (isDone ? AppColors.primary : AppColors.border),
                    width: isCurrent ? 3 : 1.5,
                  ),
                ),
                child: Icon(
                  _statusFlow[index]['icon'] as IconData,
                  size: 16,
                  color: isDone || isCurrent
                      ? AppColors.onPrimary
                      : AppColors.textMuted,
                ),
              ),
            ),
            if (index < _statusFlow.length - 1)
              Expanded(
                child: Container(
                  height: 2,
                  color: index < currentStage
                      ? AppColors.primary
                      : AppColors.border,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          _statusFlow[index]['label'] as String,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTypography.bodySmall.copyWith(
            // 11sp floor: the segment labels were the smallest text on screen.
            fontSize: 11,
            height: 1.25,
            fontWeight: isCurrent || isDone ? FontWeight.w700 : FontWeight.w500,
            color: isDone || isCurrent
                ? AppColors.textPrimary
                : AppColors.textMuted,
          ),
        ),
      ],
    );
  }

  // ─── Courier ───────────────────────────────────────────────────────────

  Widget _buildCourierCard(OrderModel order) {
    final shipment = order.shipment!;
    final trackingNumber = shipment.trackingNumber!;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.local_shipping_outlined,
                  color: AppColors.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Courier: ${shipment.courier ?? "Express Rider"}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headingSmall.copyWith(fontSize: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.base),
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.xs,
              AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Tracking number',
                        style: AppTypography.bodySmall.copyWith(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        trackingNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Copy tracking number',
                  onPressed: () => _copyTrackingNumber(trackingNumber),
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    maximumSize: const Size(48, 48),
                    foregroundColor: AppColors.primary,
                    shape: const CircleBorder(),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                ),
              ],
            ),
          ),
          if (shipment.trackingUrl != null) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () async {
                  Uri? uri;
                  try {
                    uri = Uri.parse(shipment.trackingUrl!);
                  } catch (_) {
                    if (mounted) {
                      AppSnackbar.error(context, 'Invalid tracking link.');
                    }
                    return;
                  }
                  // Both calls can decline (no handler, blocked scheme), and
                  // an ignored result left the tap looking broken — say so.
                  final canOpen = await canLaunchUrl(uri);
                  final opened = canOpen && await launchUrl(uri);
                  if (!opened && mounted) {
                    AppSnackbar.error(context, 'Could not open the link.');
                  }
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 17),
                label: const Text('Track parcel'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── Items ─────────────────────────────────────────────────────────────

  Widget _buildItemsCard(OrderModel order) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Items in this order',
            style: AppTypography.headingSmall.copyWith(fontSize: 14),
          ),
          const SizedBox(height: AppSpacing.md),
          if (order.items.isEmpty)
            Text('No items listed.', style: AppTypography.bodySmall)
          else
            for (final item in order.items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: AppImage(
                          imageUrl: item.resolvedImage,
                          fit: BoxFit.contain,
                          memCacheWidth: 200,
                          placeholder: (context, url) =>
                              const SkeletonBox(borderRadius: 9),
                          errorWidget: (context, url, error) => const Center(
                            child: Icon(
                              Icons.devices_other_rounded,
                              size: 22,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyMedium.copyWith(
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Quantity: ${item.quantity}',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      CurrencyFormatter.format(item.itemTotal),
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  // ─── Address, payment, totals ──────────────────────────────────────────

  Widget _buildSummaryCard(OrderModel order) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Delivery address',
            style: AppTypography.headingSmall.copyWith(fontSize: 14),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (order.address != null) ...[
            Text(
              order.address!.fullName,
              style: AppTypography.bodyMedium.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (order.address!.phone.isNotEmpty)
              Text(order.address!.phone, style: AppTypography.bodySmall),
            Text(
              [
                order.address!.street,
                [
                  order.address!.city,
                  order.address!.postalCode,
                ].where((part) => part.isNotEmpty).join(' '),
              ].where((part) => part.isNotEmpty).join(', '),
              style: AppTypography.bodySmall,
            ),
            Text(order.address!.country, style: AppTypography.bodySmall),
          ] else
            Text('Standard Shipping', style: AppTypography.bodySmall),

          const Divider(height: AppSpacing.xl, color: AppColors.border),

          Text(
            'Payment method',
            style: AppTypography.headingSmall.copyWith(fontSize: 14),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            order.paymentMethod.toLowerCase() == 'cod'
                ? 'Cash on Delivery (COD)'
                : 'JazzCash Mobile Wallet',
            style: AppTypography.bodyMedium,
          ),

          const Divider(height: AppSpacing.xl, color: AppColors.border),

          Text(
            'Price details',
            style: AppTypography.headingSmall.copyWith(fontSize: 14),
          ),
          const SizedBox(height: AppSpacing.md),
          _summaryRow('Items', CurrencyFormatter.format(order.subtotal)),
          const SizedBox(height: AppSpacing.sm),
          _summaryRow(
            'Delivery',
            order.shippingFee == 0
                ? 'FREE'
                : CurrencyFormatter.format(order.shippingFee),
            valueColor: order.shippingFee == 0 ? AppColors.successText : null,
          ),
          if (order.discount > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            _summaryRow(
              'Discount',
              '-${CurrencyFormatter.format(order.discount)}',
              valueColor: AppColors.successText,
            ),
          ],
          const Divider(height: AppSpacing.xl, color: AppColors.border),
          _summaryRow(
            order.paymentMethod.toLowerCase() == 'cod'
                ? 'Order total'
                : 'Total paid',
            CurrencyFormatter.format(order.total),
            isTotal: true,
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    bool isTotal = false,
    Color? valueColor,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: isTotal
                ? AppTypography.headingMedium
                : AppTypography.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(
          value,
          style: isTotal
              ? AppTypography.price.copyWith(fontSize: 19)
              : AppTypography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: valueColor ?? AppColors.textPrimary,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
        ),
      ],
    );
  }
}

class _CancelledBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.onPrimary,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.cancel_outlined,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Order cancelled',
                  style: AppTypography.headingSmall.copyWith(
                    fontSize: 14,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'This order has been cancelled.',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
