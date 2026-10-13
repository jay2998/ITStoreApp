import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_assets.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../theme/app_motion.dart';

/// Fixed top bar used across all main screens.
///
/// The burger menu sits on the left and the IT Store lockup (icon + wordmark)
/// is centred. An optional search action sits on the right. Wishlist and bag
/// are deliberately absent: both already live in the bottom navigation on every
/// screen this bar appears on.
///
/// Toolbar height is 64dp. The bar never paints a shadow; a 1px hairline fades
/// in beneath it only once content has scrolled under the bar.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  /// Centred brand name, used for semantics and the image fallback.
  static const String brandName = 'IT Store';

  final String? titleText;
  final bool showLogo;
  final bool showDrawerButton;
  final bool showBackButton;

  /// Shows a search action on the right; wire [onSearch] to handle the tap.
  final bool showSearch;
  final VoidCallback? onSearch;

  final List<Widget>? extraActions;

  /// Drives the 1px bottom hairline: invisible at rest, border-colour once the
  /// content has scrolled under the bar. The transition is animated so the line
  /// fades in instead of snapping.
  final ValueListenable<bool>? scrolledUnder;

  const AppTopBar({
    super.key,
    this.titleText,
    this.showLogo = true,
    this.showDrawerButton = false,
    this.showBackButton = false,
    this.showSearch = false,
    this.onSearch,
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

  /// 1px rule that fades in only once content has scrolled under the bar.
  ///
  /// The 1px slot is always reserved (and opacity-animated) so the content
  /// below never shifts when the hairline appears.
  Widget _divider() {
    final listenable = scrolledUnder;
    if (listenable == null) {
      return const SizedBox(height: 1);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: listenable,
      builder: (context, isScrolledUnder, _) => AnimatedOpacity(
        key: const ValueKey<String>('topBarDivider'),
        opacity: isScrolledUnder ? 1 : 0,
        duration: AppMotion.fast,
        child: Container(height: 1, color: AppColors.border),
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
    final style = AppTypography.headingMedium.copyWith(
      color: AppColors.navy,
      fontSize: 20,
      fontWeight: FontWeight.w700,
      letterSpacing: 4,
    );

    if (!showLogo || (titleText != null && titleText!.isNotEmpty)) {
      return Text(
        titleText ?? brandName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }

    return Semantics(
      label: brandName,
      header: true,
      image: true,
      child: Image.asset(
        AppAssets.brandLockup,
        height: 40,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Text(
          brandName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    );
  }

  List<Widget> _buildActions() {
    final actions = <Widget>[
      if (showSearch)
        _TonalCircleAction(
          tooltip: 'Search',
          onPressed: onSearch,
          icon: Icons.search_rounded,
        ),
      ...?extraActions,
    ];

    if (actions.isEmpty) return const <Widget>[];

    return [
      Padding(
        padding: const EdgeInsets.only(right: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              actions[i],
            ],
          ],
        ),
      ),
    ];
  }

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

/// 40x40 circular button in surfaceMuted with a navy icon.
class _TonalCircleAction extends StatelessWidget {
  static const double _size = 40.0;

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  const _TonalCircleAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: _size,
          height: _size,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.surfaceMuted,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: AppColors.navy),
        ),
      ),
    );
  }
}
