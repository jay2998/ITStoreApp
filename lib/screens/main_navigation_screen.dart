import 'package:flutter/material.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart';
import '../providers/wishlist_provider.dart';
import '../core/theme/app_motion.dart';
import '../widgets/navigation/app_drawer.dart';
import '../widgets/navigation/app_nav_bar.dart';
import '../widgets/navigation/app_tabs.dart';
import 'cart/cart_screen.dart';
import 'home/home_screen.dart';
import 'profile/profile_screen.dart';
import 'shop/shop_screen.dart';
import 'wishlist/wishlist_screen.dart';

/// Fade-through for bottom-nav tab switches.
///
/// Keeps the [IndexedStack] (so per-tab state and scroll offsets survive) and
/// only fades the freshly selected tab in.
class _FadeThroughSwitcher extends StatefulWidget {
  final int index;
  final Widget child;

  const _FadeThroughSwitcher({required this.index, required this.child});

  @override
  State<_FadeThroughSwitcher> createState() => _FadeThroughSwitcherState();
}

class _FadeThroughSwitcherState extends State<_FadeThroughSwitcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: AppMotion.medium,
    value: 1,
  );

  @override
  void didUpdateWidget(covariant _FadeThroughSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;

    if (appAnimationsEnabled(context)) {
      _fade.forward(from: 0);
    } else {
      _fade.value = 1;
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(opacity: _fade, child: widget.child);
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  AppTab _currentTab = AppTab.home;

  // The bar's hide-on-scroll plumbing (a `hidden` ValueNotifier plus a scroll
  // NotificationListener around the tabs) was removed because
  // AppNavBar.enableScrollHide is pinned false in app_nav_bar.dart — the
  // listener ran on every scroll frame to drive an animation nobody could
  // see. To re-enable: flip that flag to true in app_nav_bar.dart first, then
  // wire `hidden:` back into this state here.

  void _onTabTapped(AppTab tab) {
    setState(() => _currentTab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final cartCount = context.select<CartProvider, int>((c) => c.itemCount);
    final wishlistCount = context.select<WishlistProvider, int>((w) => w.itemCount);

    final screens = [
      HomeScreen(
        onNavigateToShop: () => _onTabTapped(AppTab.shop),
        onNavigateTab: _onTabTapped,
        isActive: _currentTab == AppTab.home,
      ),
      ShopScreen(
        onNavigateTab: _onTabTapped,
        isActive: _currentTab == AppTab.shop,
      ),
      WishlistScreen(
        onNavigateToShop: () => _onTabTapped(AppTab.shop),
        onNavigateTab: _onTabTapped,
        isActive: _currentTab == AppTab.wishlist,
      ),
      CartScreen(
        onNavigateToShop: () => _onTabTapped(AppTab.shop),
        onNavigateTab: _onTabTapped,
      ),
      ProfileScreen(onNavigateTab: _onTabTapped),
    ];

    // IndexedStack keeps every tab mounted, so Home's and Shop's product cards
    // would otherwise register the same Hero tag inside one route subtree and
    // assert on every product tap. Only the visible tab participates in hero
    // flights.
    final tabChildren = <Widget>[
      for (var i = 0; i < AppTab.values.length; i++)
        HeroMode(enabled: AppTab.values[i] == _currentTab, child: screens[i]),
    ];

    final Widget tabStack = _FadeThroughSwitcher(
      index: _currentTab.index,
      child: IndexedStack(index: _currentTab.index, children: tabChildren),
    );

    return Scaffold(
      // The floating bar hovers over the content, so every tab pads for it.
      extendBody: true,
      // One drawer for the whole shell: its scrim is then drawn by this
      // Scaffold, above the floating nav, so the nav is dimmed and covered
      // instead of staying bright underneath the open drawer.
      drawer: AppDrawer(onNavigateTab: _onTabTapped),
      // No scroll listener wraps this: hide-on-scroll is off (see the note
      // above), so the tree keeps exactly the UI it rendered with it disabled.
      body: tabStack,
      bottomNavigationBar: AppNavBar(
        currentIndex: _currentTab.index,
        onTap: (index) => _onTabTapped(AppTab.values[index]),
        items: [
          const AppNavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: 'Home',
          ),
          const AppNavItem(
            icon: Icons.storefront_outlined,
            activeIcon: Icons.storefront,
            label: 'Shop',
          ),
          AppNavItem(
            icon: Icons.favorite_border_rounded,
            activeIcon: Icons.favorite_rounded,
            label: 'Wishlist',
            badgeCount: wishlistCount,
          ),
          AppNavItem(
            icon: PhosphorIconsRegular.handbag,
            activeIcon: PhosphorIconsFill.handbag,
            label: 'Bag',
            badgeCount: cartCount,
          ),
          const AppNavItem(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
