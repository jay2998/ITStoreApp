import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_assets.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/navigation/app_tabs.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/info/about_screen.dart';
import '../../screens/info/contact_screen.dart';
import '../../screens/orders/orders_screen.dart';

/// Flat navigation drawer: white, rounded right edge, logo header, scrollable
/// category list and a single account action pinned to the bottom.
class AppDrawer extends StatelessWidget {
  final void Function(AppTab)? onNavigateTab;

  const AppDrawer({super.key, this.onNavigateTab});

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final productProvider = Provider.of<ProductProvider>(context);
    final wishlist = Provider.of<WishlistProvider>(context);
    final cart = Provider.of<CartProvider>(context);
    final categories = productProvider.categories;

    return Drawer(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                children: [
                  _item(
                    context,
                    icon: Icons.home_outlined,
                    title: 'Home',
                    onTap: () {
                      Navigator.pop(context);
                      onNavigateTab?.call(AppTab.home);
                    },
                  ),
                  _item(
                    context,
                    icon: Icons.devices_other_outlined,
                    title: 'All Products',
                    badge: '${productProvider.allProducts.length}',
                    onTap: () {
                      Navigator.pop(context);
                      productProvider.clearFilters();
                      onNavigateTab?.call(AppTab.shop);
                    },
                  ),
                  _item(
                    context,
                    icon: Icons.favorite_border_rounded,
                    title: 'Wishlist',
                    badge: '${wishlist.itemCount}',
                    onTap: () {
                      Navigator.pop(context);
                      onNavigateTab?.call(AppTab.wishlist);
                    },
                  ),
                  _item(
                    context,
                    icon: Icons.shopping_bag_outlined,
                    title: 'Bag',
                    badge: '${cart.itemCount}',
                    onTap: () {
                      Navigator.pop(context);
                      onNavigateTab?.call(AppTab.bag);
                    },
                  ),
                  if (categories.isNotEmpty) ...[
                    const _Divider(),
                    const _Label('Categories'),
                    for (final category in categories)
                      _item(
                        context,
                        icon: _categoryIcon(category.name),
                        title: category.name,
                        selected:
                            productProvider.selectedCategory == category.name,
                        onTap: () {
                          Navigator.pop(context);
                          productProvider.setSearchQuery('');
                          productProvider.setSelectedCategory(category.name);
                          onNavigateTab?.call(AppTab.shop);
                        },
                      ),
                  ],
                  const _Divider(),
                  const _Label('Help & information'),
                  _item(
                    context,
                    icon: Icons.receipt_long_outlined,
                    title: 'Track Orders',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => auth.isAuthenticated
                              ? const OrdersScreen()
                              : const LoginScreen(),
                        ),
                      );
                    },
                  ),
                  _item(
                    context,
                    icon: Icons.info_outline_rounded,
                    title: 'About IT Store',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AboutScreen()),
                      );
                    },
                  ),
                  _item(
                    context,
                    icon: Icons.support_agent_outlined,
                    title: 'Help & Support',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ContactScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            // Single account action, pinned to the bottom.
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.base,
                AppSpacing.sm,
                AppSpacing.base,
                AppSpacing.base,
              ),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    if (auth.isAuthenticated) {
                      Navigator.pop(context);
                      auth.logout();
                    } else {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    auth.isAuthenticated ? 'Sign Out' : 'Sign in',
                    style: AppTypography.button.copyWith(
                      color: AppColors.onPrimary,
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

  Widget _buildHeader(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.base,
      AppSpacing.md,
      AppSpacing.sm,
      AppSpacing.md,
    ),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.navy, const Color(0xFF0D2545)],
      ),
      border: const Border(bottom: BorderSide(color: AppColors.border)),
    ),
    child: Row(
      children: [
        Image.asset(
          AppAssets.brandLockup,
          height: 38,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => Text(
            'IT STORE',
            style: AppTypography.headingSmall.copyWith(
              color: AppColors.onPrimary,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const Spacer(),
        IconButton(
          tooltip: 'Close menu',
          onPressed: () => Navigator.pop(context),
          style: IconButton.styleFrom(
            minimumSize: const Size(48, 48),
            maximumSize: const Size(48, 48),
            foregroundColor: AppColors.onPrimary,
          ),
          icon: const Icon(Icons.close_rounded, size: 20),
        ),
      ],
    ),
  );

  IconData _categoryIcon(String name) {
    final n = name.toLowerCase();
    if (n.contains('phone')) return Icons.phone_android_outlined;
    if (n.contains('laptop') || n.contains('computer')) {
      return Icons.laptop_mac_outlined;
    }
    if (n.contains('game')) return Icons.sports_esports_outlined;
    if (n.contains('audio') ||
        n.contains('headphone') ||
        n.contains('speaker')) {
      return Icons.headphones_outlined;
    }
    if (n.contains('camera')) return Icons.camera_alt_outlined;
    if (n.contains('wearable') || n.contains('watch')) {
      return Icons.watch_outlined;
    }
    if (n.contains('accessor')) return Icons.cable_rounded;
    return Icons.devices_other_outlined;
  }

  Widget _item(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    String? badge,
    bool selected = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected
            ? AppColors.primary.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: AppRadius.pillBorder,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: selected ? AppColors.primary : AppColors.textPrimary,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: selected
                            ? AppColors.primary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (badge != null)
                    Text(
                      badge,
                      style: AppTypography.bodySmall.copyWith(
                        color: selected
                            ? AppColors.primary
                            : AppColors.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.md,
      AppSpacing.md,
      AppSpacing.sm,
    ),
    child: Divider(height: 1, color: AppColors.border),
  );
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      0,
      AppSpacing.md,
      AppSpacing.sm,
    ),
    child: Text(
      text.toUpperCase(),
      style: AppTypography.badge.copyWith(
        color: AppColors.textMuted,
        letterSpacing: 1.2,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
