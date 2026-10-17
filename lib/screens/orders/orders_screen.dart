import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/common/app_image.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/common/error_state.dart';
import '../../widgets/common/skeleton_box.dart';
import '../auth/login_screen.dart';
import 'order_detail_screen.dart';

/// Client-side filter over the orders already loaded by [OrderProvider].
/// Nothing here triggers a request.
enum _OrderFilter { all, active, delivered, cancelled }

extension on _OrderFilter {
  String get label => switch (this) {
    _OrderFilter.all => 'All',
    _OrderFilter.active => 'Active',
    _OrderFilter.delivered => 'Delivered',
    _OrderFilter.cancelled => 'Cancelled',
  };

  bool matches(OrderModel order) {
    final status = order.status.toLowerCase();
    return switch (this) {
      _OrderFilter.all => true,
      // The statuses the app already tracks in the detail tracker.
      _OrderFilter.active =>
        status == 'pending' || status == 'processing' || status == 'shipped',
      _OrderFilter.delivered => status == 'delivered',
      _OrderFilter.cancelled => status == 'cancelled',
    };
  }
}

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  _OrderFilter _filter = _OrderFilter.all;

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final orderProvider = Provider.of<OrderProvider>(context);

    if (!auth.isAuthenticated) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: _buildAppBar(),
        body: EmptyState(
          icon: Icons.receipt_long_outlined,
          title: 'Sign in to view orders',
          subtitle:
              'Access your order history, receipts and delivery tracking.',
          buttonText: 'Sign in',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            );
          },
        ),
      );
    }

    final orders = orderProvider.orders;
    final visible = orders.where(_filter.matches).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(),
      body: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.onPrimary,
        onRefresh: () => orderProvider.fetchOrders(),
        child: orderProvider.isLoading && orders.isEmpty
            ? _buildSkeletonList()
            // A failed fetch must not read as an empty account: the provider
            // keeps its own message, so offer the retry instead of "No orders
            // yet" over a list that never arrived.
            : orderProvider.errorMessage != null && orders.isEmpty
            ? CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: ErrorState(
                      message: orderProvider.errorMessage!,
                      onRetry: orderProvider.fetchOrders,
                    ),
                  ),
                ],
              )
            : orders.isEmpty
            ? CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: 'No orders yet',
                      subtitle: 'When you place an order, it will appear here with live tracking status.',
                    ),
                  ),
                ],
              )
            : CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _buildFilterChips()),
                  if (visible.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.filter_alt_off_outlined,
                        title: 'No ${_filter.label.toLowerCase()} orders',
                        subtitle: 'Try a different filter to see your orders.',
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.base,
                        0,
                        AppSpacing.base,
                        AppSpacing.xl,
                      ),
                      sliver: SliverList.separated(
                        itemCount: visible.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: AppSpacing.md),
                        itemBuilder: (context, index) =>
                            _OrderCard(order: visible[index]),
                      ),
                    ),
                  // Orders is a pushed route: no floating nav pill sits over
                  // this list, so a plain 24dp tail is all it needs (this used
                  // to reserve the pill's full height — ~114dp of dead space).
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSpacing.xl),
                  ),
                ],
              ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() => AppBar(
    backgroundColor: AppColors.surface,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    centerTitle: true,
    title: Text('My Orders', style: AppTypography.headingMedium),
    // Pushed route, but the only screen still relying on the AppBar's
    // automatic back affordance: spell it out like the rest of the app so the
    // control and its label never differ between screens.
    leading: IconButton(
      tooltip: 'Back',
      icon: const Icon(
        Icons.arrow_back_rounded,
        size: 22,
        color: AppColors.textPrimary,
      ),
      onPressed: () => Navigator.pop(context),
    ),
  );

  Widget _buildFilterChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.base,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          for (var i = 0; i < _OrderFilter.values.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            _buildChip(_OrderFilter.values[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildChip(_OrderFilter filter) {
    final isSelected = filter == _filter;

    return Material(
      color: isSelected ? AppColors.primary : AppColors.surfaceMuted,
      borderRadius: AppRadius.pillBorder,
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        selected: isSelected,
        child: InkWell(
          onTap: () => setState(() => _filter = filter),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: AppRadius.pillBorder,
              border: Border.all(
                color: isSelected ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Text(
              filter.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall.copyWith(
                color: isSelected ? AppColors.onPrimary : AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSkeletonList() {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.base),
      itemCount: 4,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) => Container(
        height: 132,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
        padding: EdgeInsets.all(AppSpacing.base),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(height: 14, width: 140, borderRadius: 6),
            SizedBox(height: 10),
            SkeletonBox(height: 10, width: 90, borderRadius: 6),
            Spacer(),
            SkeletonBox(height: 44, borderRadius: 12),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final OrderModel order;

  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormatter.display.format(order.date);
    final items = order.items;
    final extra = items.length > 3 ? items.length - 3 : 0;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        container: true,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    OrderDetailScreen(orderId: order.id, initialOrder: order),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.base),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Order #${order.id}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.headingSmall.copyWith(
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formattedDate,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _StatusPill(status: order.status),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (items.isNotEmpty) ...[
                  Row(
                    children: [
                      for (var i = 0; i < items.length && i < 3; i++) ...[
                        if (i > 0) const SizedBox(width: AppSpacing.sm),
                        _Thumbnail(url: items[i].resolvedImage),
                      ],
                      if (extra > 0) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceAlt,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '+$extra',
                            style: AppTypography.bodySmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${items.length} ${items.length == 1 ? 'item' : 'items'}',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            CurrencyFormatter.format(order.total),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.price.copyWith(fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'View details',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String status;

  const _StatusPill({required this.status});

  String get _label => switch (status.toLowerCase()) {
    'delivered' => 'Delivered',
    'shipped' => 'Shipped',
    'processing' => 'Processing',
    'cancelled' => 'Cancelled',
    _ => 'Pending',
  };

  /// The theme has one blue, so status reads from the icon and the fill
  /// treatment rather than from hue.
  IconData get _icon => switch (status.toLowerCase()) {
    'delivered' => Icons.check_circle_rounded,
    'shipped' => Icons.local_shipping_outlined,
    'cancelled' => Icons.cancel_rounded,
    _ => Icons.schedule_rounded,
  };

  Color get _backgroundColor => switch (status.toLowerCase()) {
    'cancelled' => AppColors.errorBg,
    'delivered' => AppColors.primary,
    'shipped' => AppColors.tint,
    'processing' => AppColors.tint,
    'pending' => AppColors.tint,
    _ => AppColors.tint,
  };

  Color get _foregroundColor => switch (status.toLowerCase()) {
    'cancelled' => AppColors.error,
    'delivered' => AppColors.onPrimary,
    'shipped' => AppColors.primary,
    'processing' => AppColors.primary,
    'pending' => AppColors.primary,
    _ => AppColors.primary,
  };

  @override
  Widget build(BuildContext context) {
    final foreground = _foregroundColor;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: _backgroundColor,
        borderRadius: AppRadius.pillBorder,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: 14, color: foreground),
          const SizedBox(width: 5),
          Text(
            _label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySmall.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  final String url;

  const _Thumbnail({required this.url});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: AppImage(
          imageUrl: url,
          fit: BoxFit.contain,
          memCacheWidth: 160,
          placeholder: (context, url) => const SkeletonBox(borderRadius: 9),
          errorWidget: (context, url, error) => const Center(
            child: Icon(
              Icons.devices_other_rounded,
              size: 18,
              color: AppColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
