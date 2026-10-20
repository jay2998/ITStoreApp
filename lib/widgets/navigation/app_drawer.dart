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
import '../../core/theme/app_spacing.dart';
import '../../widgets/navigation/app_tabs.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/info/about_screen.dart';
import '../../screens/info/contact_screen.dart';
import '../../screens/orders/orders_screen.dart';
import 'category_icon.dart';

/// Navigation drawer.
///
/// Three deliberate blocks instead of one long list:
///   1. the four primary destinations as a 2x2 tile grid,
///   2. categories as wrapped chips (the feed can return a dozen),
///   3. help links as a compact list.
///
/// A single flat list of everything was the main source of clutter here, and
/// it made the panel far taller than the information it carried.
class AppDrawer extends StatelessWidget {
  final void Function(AppTab)? onNavigateTab;

  const AppDrawer({super.key, this.onNavigateTab});

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final categories = Provider.of<ProductProvider>(context).categories;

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
      child: DecoratedBox(
        // A breath of brand tint at the top so the panel is not a flat white
        // sheet sitting next to the navy nav pill.
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF6FAFE), AppColors.surface],
            stops: [0.0, 0.30],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(context, auth),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.base,
                    AppSpacing.base,
                    AppSpacing.base,
                    AppSpacing.base,
                  ),
                  children: [
                    _buildPrimaryNav(context),
                    if (categories.isNotEmpty) ...[
                      const _Divider(),
                      _buildCategorySection(context),
                    ],
                    const _Divider(),
                    const _Label('Help & information'),
                    _item(
                      context,
                      icon: Icons.receipt_long_outlined,
                      title: 'Track Orders',
                      onTap: () {
                        // Capture the navigator before popping: the drawer's
                        // own context is deactivated the moment the route is
                        // removed, and pushing through it afterwards is
                        // unsafe.
                        final nav = Navigator.of(context);
                        nav.pop();
                        nav.push(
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
                      trailingChevron: true,
                      onTap: () {
                        final nav = Navigator.of(context);
                        nav.pop();
                        nav.push(
                          MaterialPageRoute(
                            builder: (_) => const AboutScreen(),
                          ),
                        );
                      },
                    ),
                    _item(
                      context,
                      icon: Icons.support_agent_outlined,
                      title: 'Help & Support',
                      trailingChevron: true,
                      onTap: () {
                        final nav = Navigator.of(context);
                        nav.pop();
                        nav.push(
                          MaterialPageRoute(
                            builder: (_) => const ContactScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              _buildAccountFooter(context, auth),
            ],
          ),
        ),
      ),
    );
  }

  /// The four destinations that mirror the bottom bar, as a 2x2 tile grid.
  /// Two rows instead of four list lines keeps the panel short and gives the
  /// primary destinations real visual weight.
  Widget _buildPrimaryNav(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);
    final wishlist = Provider.of<WishlistProvider>(context);
    final cart = Provider.of<CartProvider>(context);

    final entries = <_NavEntry>[
      _NavEntry(
        icon: Icons.home_outlined,
        title: 'Home',
        onTap: () {
          Navigator.pop(context);
          onNavigateTab?.call(AppTab.home);
        },
      ),
      _NavEntry(
        icon: Icons.storefront_outlined,
        title: 'Shop all',
        badge: '${productProvider.allProducts.length}',
        onTap: () {
          Navigator.pop(context);
          productProvider.clearFilters();
          onNavigateTab?.call(AppTab.shop);
        },
      ),
      _NavEntry(
        icon: Icons.favorite_border_rounded,
        title: 'Wishlist',
        badge: '${wishlist.itemCount}',
        onTap: () {
          Navigator.pop(context);
          onNavigateTab?.call(AppTab.wishlist);
        },
      ),
      _NavEntry(
        icon: Icons.shopping_bag_outlined,
        title: 'Bag',
        badge: '${cart.itemCount}',
        onTap: () {
          Navigator.pop(context);
          onNavigateTab?.call(AppTab.bag);
        },
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.md - 4;
        final tileWidth = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final entry in entries)
              SizedBox(
                width: tileWidth,
                child: _NavTile(entry: entry),
              ),
          ],
        );
      },
    );
  }

  /// Categories as tidy two-across cards (icon badge above label). Wrapped
  /// chips looked flat and ragged; cards give each category real visual weight
  /// while keeping the section compact.
  Widget _buildCategorySection(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);
    final categories = productProvider.categories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Label('Categories'),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = (constraints.maxWidth - AppSpacing.sm) / 2;
            return Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final category in categories)
                  SizedBox(
                    width: cardWidth,
                    child: _CategoryCard(
                      icon: categoryIconFor(category.name),
                      label: category.name,
                      selected:
                          productProvider.selectedCategory == category.name,
                      onTap: () {
                        Navigator.pop(context);
                        productProvider.setSearchQuery('');
                        productProvider.setSelectedCategory(category.name);
                        onNavigateTab?.call(AppTab.shop);
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  /// Navy header: brand lockup, a soft glow, and the account identity so the
  /// panel opens with context rather than a bare logo.
  Widget _buildHeader(BuildContext context, AuthProvider auth) {
    final user = auth.user;
    final name = user == null
        ? 'Guest shopper'
        : '${user.firstName} ${user.lastName}'.trim();
    final initials = user == null
        ? null
        : '${user.firstName}${user.lastName}'
              .trim()
              .split(RegExp(r'\s+'))
              .where((p) => p.isNotEmpty)
              .take(2)
              .map((p) => p[0].toUpperCase())
              .join();

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.base,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D2545), AppColors.navy],
        ),
      ),
      child: Stack(
        children: [
          // Soft brand bloom, clipped by the header box.
          Positioned(
            right: -50,
            top: -60,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.blueLight.withValues(alpha: 0.22),
                    AppColors.blueLight.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Image.asset(
                    AppAssets.brandLockup,
                    height: 38,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => Text(
                      AppAssets.storeName,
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
                      backgroundColor: AppColors.onPrimary.withValues(
                        alpha: 0.10,
                      ),
                    ),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.base),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.onPrimary.withValues(alpha: 0.14),
                      border: Border.all(
                        color: AppColors.onPrimary.withValues(alpha: 0.22),
                      ),
                    ),
                    child: initials == null
                        ? const Icon(
                            Icons.person_outline_rounded,
                            size: 19,
                            color: AppColors.onPrimary,
                          )
                        : Text(
                            initials,
                            style: AppTypography.button.copyWith(
                              color: AppColors.onPrimary,
                              fontSize: 13,
                              letterSpacing: 0.4,
                            ),
                          ),
                  ),
                  const SizedBox(width: AppSpacing.md - 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          name.isEmpty ? 'Guest shopper' : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMedium.copyWith(
                            color: AppColors.onPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          auth.isAuthenticated
                              ? 'Signed in'
                              : 'Sign in to sync',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.blueLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Pinned account action.
  Widget _buildAccountFooter(BuildContext context, AuthProvider auth) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.md,
        AppSpacing.base,
        AppSpacing.base,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, -6),
          ),
        ],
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
              // Capture the navigator before popping (see _item's onTap).
              final nav = Navigator.of(context);
              nav.pop();
              nav.push(MaterialPageRoute(builder: (_) => const LoginScreen()));
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: auth.isAuthenticated
                ? AppColors.navy
                : AppColors.primary,
            foregroundColor: AppColors.onPrimary,
            elevation: 0,
            shape: const StadiumBorder(),
          ),
          child: Text(
            auth.isAuthenticated ? 'Sign Out' : 'Sign in',
            style: AppTypography.button.copyWith(color: AppColors.onPrimary),
          ),
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool trailingChevron = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.pillBorder,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.tint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 17, color: AppColors.primary),
                  ),
                  const SizedBox(width: AppSpacing.md - 4),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (trailingChevron)
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppColors.textMuted,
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

/// One primary destination in the 2x2 grid.
class _NavEntry {
  final IconData icon;
  final String title;
  final String? badge;
  final VoidCallback onTap;

  const _NavEntry({
    required this.icon,
    required this.title,
    required this.onTap,
    this.badge,
  });
}

class _NavTile extends StatelessWidget {
  final _NavEntry entry;

  const _NavTile({required this.entry});

  /// Badge counts are folded into the tile's semantic label ("Bag, 3 items")
  /// so TalkBack announces the count once, with the destination, instead of
  /// reading a bare number bubble separately.
  String? get _semanticsLabel {
    final badge = entry.badge;
    if (badge == null || badge.isEmpty || badge == '0') return null;
    return '${entry.title}, $badge';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      label: _semanticsLabel ?? entry.title,
      child: Material(
        color: AppColors.surface,
        borderRadius: AppRadius.lgBorder,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            entry.onTap();
          },
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: AppRadius.lgBorder,
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: AppColors.navy.withValues(alpha: 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.tint, Color(0xFFE4F0FB)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(entry.icon, size: 20, color: AppColors.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMedium.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (entry.badge != null) ...[
                          const SizedBox(height: 3),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.tint,
                              borderRadius: AppRadius.pillBorder,
                            ),
                            child: Text(
                              entry.badge!,
                              style: AppTypography.bodySmall.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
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

/// A category card: icon badge above the label. Selected state fills the card
/// navy; unselected keeps a soft border so the row doesn't merge into the
/// neighbours.
class _CategoryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryCard({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: AppRadius.lgBorder,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surface,
            borderRadius: AppRadius.lgBorder,
            border: selected
                ? null
                : Border.all(
                    color: AppColors.border.withValues(alpha: 0.5),
                    width: 1,
                  ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.onPrimary.withValues(alpha: 0.15)
                      : AppColors.tint.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 15,
                  color: selected ? AppColors.onPrimary : AppColors.primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall.copyWith(
                  color: selected ? AppColors.onPrimary : AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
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
    padding: EdgeInsets.only(top: AppSpacing.base, bottom: AppSpacing.md),
    child: Divider(height: 1, color: AppColors.border),
  );
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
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
