import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart';
import '../providers/wishlist_provider.dart';
import '../theme/app_motion.dart';
import '../widgets/curved_bottom_nav.dart';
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
  int _currentIndex = 0;

  void _onTabTapped(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);
    final wishlist = Provider.of<WishlistProvider>(context);

    final screens = [
      HomeScreen(
        onNavigateToShop: () => _onTabTapped(1),
        onNavigateTab: _onTabTapped,
        isActive: _currentIndex == 0,
      ),
      ShopScreen(onNavigateTab: _onTabTapped, isActive: _currentIndex == 1),
      WishlistScreen(
        onNavigateToShop: () => _onTabTapped(1),
        onNavigateTab: _onTabTapped,
        isActive: _currentIndex == 2,
      ),
      CartScreen(
        onNavigateToShop: () => _onTabTapped(1),
        onNavigateTab: _onTabTapped,
      ),
      ProfileScreen(onNavigateTab: _onTabTapped),
    ];

    // IndexedStack keeps every tab mounted, so Home's and Shop's product cards
    // would otherwise register the same Hero tag inside one route subtree and
    // assert on every product tap. Only the visible tab participates in hero
    // flights.
    final tabChildren = <Widget>[
      for (var i = 0; i < screens.length; i++)
        HeroMode(enabled: i == _currentIndex, child: screens[i]),
    ];

    return Scaffold(
      // The curved bar floats over the content, so every tab pads for it.
      extendBody: true,
      body: _FadeThroughSwitcher(
        index: _currentIndex,
        child: IndexedStack(index: _currentIndex, children: tabChildren),
      ),
      bottomNavigationBar: CurvedBottomNav(
        currentIndex: _currentIndex,
        onTap: _onTabTapped,
        items: [
          CurvedNavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: 'Home',
          ),
          CurvedNavItem(
            icon: Icons.storefront_outlined,
            activeIcon: Icons.storefront,
            label: 'Shop',
          ),
          CurvedNavItem(
            icon: Icons.favorite_border_rounded,
            activeIcon: Icons.favorite_rounded,
            label: 'Wishlist',
            badgeCount: wishlist.itemCount,
          ),
          CurvedNavItem(
            icon: Icons.shopping_bag_outlined,
            activeIcon: Icons.shopping_bag_rounded,
            label: 'Bag',
            badgeCount: cart.itemCount,
          ),
          CurvedNavItem(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
