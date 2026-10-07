import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_assets.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../providers/cart_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../theme/app_motion.dart';
import '../../widgets/navigation/app_tabs.dart';

/// Fixed top bar used across all main screens.
///
/// Toolbar height is 64dp. The 1px bottom border line appears only after
/// content has scrolled underneath the bar. No shadows are ever painted.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String? titleText;
  final bool showLogo;
  final bool showDrawerButton;
  final bool showBackButton;
  final bool showWishlistBadge;
  final bool showCartBadge;
  final void Function(AppTab)? onNavigateTab;
  final List<Widget>? extraActions;

  /// Drives the 1px bottom border: transparent at top, border-colour when scrolled under.
  final ValueListenable<bool>? scrolledUnder;

  const AppTopBar({
    super.key,
    this.titleText,
    this.showLogo = true,
    this.showDrawerButton = false,
    this.showBackButton = false,
    this.showWishlistBadge = true,
    this.showCartBadge = true,
    this.onNavigateTab,
    this.extraActions,
    this.scrolledUnder,
  });

  static const double barToolbarHeight = 64.0;

  /// Nearest enclosing [Scaffold] that actually hosts a drawer, or null.
  ///
  /// [Scaffold.of] stops at the first ancestor Scaffold, which for a tab
  /// screen is its own drawer-less shell; the drawer lives one level up, on
  /// the navigation Scaffold.
  static ScaffoldState? _drawerHost(BuildContext context) {
    BuildContext cursor = context;
    while (true) {
      final host = cursor.findAncestorStateOfType<ScaffoldState>();
      if (host == null) return null;
      if (host.hasDrawer) return host;
      cursor = host.context;
    }
  }

  @override
  Size get preferredSize => const Size.fromHeight(barToolbarHeight + 1.0);

  /// 1px rule that appears only once content has scrolled under the bar.
  Widget _divider() {
    final listenable = scrolledUnder;
    if (listenable == null) {
      return const SizedBox(height: 1);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: listenable,
      builder: (context, isScrolledUnder, _) => Container(
        key: const ValueKey<String>('topBarDivider'),
        height: 1,
        color: isScrolledUnder ? AppColors.border : Colors.transparent,
      ),
    );
  }

  Widget? _buildLeading(BuildContext context) {
    final Widget? button;
    if (showDrawerButton) {
      button = Builder(
        builder: (context) => _TonalCircleAction(
          tooltip: 'Open menu',
          // The tab screens live inside the navigation shell, so the drawer
          // that has to open may sit above the screen's own Scaffold (which
          // has none). Walk up to the nearest Scaffold that actually hosts a
          // drawer instead of asserting on the first one.
          onPressed: () => _drawerHost(context)?.openDrawer(),
          icon: Icons.menu_rounded,
        ),
      );
    } else if (showBackButton) {
      button = _TonalCircleAction(
        tooltip: 'Go back',
        onPressed: () => Navigator.of(context).pop(),
        icon: Icons.arrow_back_rounded,
      );
    } else {
      button = null;
    }

    if (button == null) return null;
    return Padding(padding: const EdgeInsets.only(left: 16), child: button);
  }

  Widget _buildTitle() {
    if (!showLogo || (titleText != null && titleText!.isNotEmpty)) {
      return Text(
        titleText ?? 'IT STORE',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.headingMedium.copyWith(
          color: AppColors.navy,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.5,
        ),
      );
    }

    return Semantics(
      label: 'IT Store',
      image: true,
      child: Image.asset(
        AppAssets.brandLockup,
        height: 30,
        fit: BoxFit.contain,
        alignment: Alignment.center,
        excludeFromSemantics: false,
        errorBuilder: (context, error, stackTrace) => Text(
          'IT STORE',
          style: AppTypography.headingMedium.copyWith(
            color: AppColors.navy,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
      ),
    );
  }

  List<Widget> _buildActions() => [
    ...?extraActions,
    Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Consumer2<CartProvider, WishlistProvider>(
        builder: (context, cart, wishlist, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showWishlistBadge)
              _TonalCircleAction(
                tooltip: 'Wishlist',
                onPressed: () => onNavigateTab?.call(AppTab.wishlist),
                icon: Icons.favorite_border_rounded,
                badgeCount: wishlist.itemCount,
              ),
            if (showWishlistBadge && showCartBadge) const SizedBox(width: 8),
            if (showCartBadge)
              _TonalCircleAction(
                tooltip: 'Shopping bag',
                onPressed: () => onNavigateTab?.call(AppTab.bag),
                icon: Icons.shopping_bag_outlined,
                badgeCount: cart.itemCount,
              ),
          ],
        ),
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) => AppBar(
    automaticallyImplyLeading: false,
    backgroundColor: AppColors.surface,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    shadowColor: Colors.transparent,
    centerTitle: true,
    toolbarHeight: barToolbarHeight,
    systemOverlayStyle: SystemUiOverlayStyle.dark,
    leadingWidth: 16 + 40,
    leading: _buildLeading(context),
    title: _buildTitle(),
    actions: _buildActions(),
    bottom: PreferredSize(
      preferredSize: const Size.fromHeight(1.0),
      child: _divider(),
    ),
  );
}

/// Fixed header wrapper for screens hosting the bar in a Column above an
/// Expanded scroll view.
class AppTopBarFixed extends StatelessWidget {
  final AppTopBar bar;

  const AppTopBarFixed({super.key, required this.bar});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      child: SizedBox(
        width: double.infinity,
        height: bar.preferredSize.height + MediaQuery.paddingOf(context).top,
        child: bar,
      ),
    );
  }
}

/// Syncs scroll offset with [ValueNotifier<bool>] to toggle the 1px bottom border.
class TopBarScrollSync extends StatelessWidget {
  final ValueNotifier<bool> notifier;
  final Widget child;

  const TopBarScrollSync({
    super.key,
    required this.notifier,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    void sync(ScrollMetrics metrics) {
      final value = metrics.pixels > 0;
      if (notifier.value != value) notifier.value = value;
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        sync(notification.metrics);
        return false;
      },
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          sync(notification.metrics);
          return false;
        },
        child: child,
      ),
    );
  }
}

/// 40x40 circular button in surfaceMuted with a navy icon and top-right badge offset.
class _TonalCircleAction extends StatelessWidget {
  static const double _size = 40.0;

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final int badgeCount;

  const _TonalCircleAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final hasBadge = badgeCount > 0;

    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: _size,
          height: _size,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: _size,
                height: _size,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceMuted,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: AppColors.navy),
              ),
              if (hasBadge)
                Positioned(
                  top: -3,
                  right: -3,
                  child: Semantics(
                    label: '$badgeCount items',
                    child: _CountBubble(count: badgeCount),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 16dp primary-blue circle badge, white 10px bold text, capped at "99+".
class _CountBubble extends StatefulWidget {
  final int count;

  const _CountBubble({required this.count});

  @override
  State<_CountBubble> createState() => _CountBubbleState();
}

class _CountBubbleState extends State<_CountBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bump = AnimationController(
    vsync: this,
    duration: AppMotion.slow,
  );

  late final Animation<double> _scale = appBounceTween().animate(_bump);

  @override
  void didUpdateWidget(covariant _CountBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.count != widget.count &&
        appAnimationsEnabled(context) &&
        widget.count > 0) {
      _bump.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _bump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.count > 99 ? '99+' : '${widget.count}';
    final isWide = label.length > 2;

    return ScaleTransition(
      scale: _scale,
      child: Container(
        constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
        padding: EdgeInsets.symmetric(horizontal: isWide ? 3 : 0),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );
  }
}
