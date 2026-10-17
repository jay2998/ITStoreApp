import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/services/storage_service.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/navigation/app_nav_bar.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/skeleton_box.dart';
import '../../widgets/navigation/app_tabs.dart';
import '../auth/login_screen.dart';
import '../auth/signup_screen.dart';
import '../info/about_screen.dart';
import '../info/contact_screen.dart';
import '../orders/orders_screen.dart';

class ProfileScreen extends StatefulWidget {
  final void Function(AppTab)? onNavigateTab;

  const ProfileScreen({super.key, this.onNavigateTab});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// Drives the top bar's bottom border.
  final ValueNotifier<bool> _scrolledUnder = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _scrolledUnder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.user;
    // A token without a loaded user means the profile request is still in
    // flight; showing the guest card there would flash a "Sign in" prompt at
    // an already signed-in user.
    final awaitingProfile = user == null && StorageService.getToken() != null;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // Fixed header: the bar sits outside the scroll view so it can never
          // scroll away.
          AppTopBarFixed(
            bar: AppTopBar(
              scrolledUnder: _scrolledUnder,
              showLogo: true,
              showDrawerButton: true,
            ),
          ),
          Expanded(
            child: TopBarScrollSync(
              notifier: _scrolledUnder,
              child: RefreshIndicator(
                color: AppColors.primary,
                backgroundColor: AppColors.onPrimary,
                onRefresh: () async {
                  if (auth.isAuthenticated) {
                    await auth.fetchProfile();
                  } else {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Sign in to refresh your profile.'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  }
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.base,
                          AppSpacing.base,
                          AppSpacing.base,
                          AppSpacing.xl + AppNavBar.contentPadding(context),
                        ),
                        child: auth.isAuthenticated && user != null
                            ? _buildSignedIn(
                                context,
                                user.firstName,
                                user.fullName,
                                user.email,
                                user.phone,
                              )
                            : awaitingProfile
                            ? _buildProfileSkeleton()
                            : _buildGuest(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Guest ─────────────────────────────────────────────────────────────

  Widget _buildProfileSkeleton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.base),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const SkeletonBox(width: 60, height: 60, borderRadius: 30),
              const SizedBox(width: AppSpacing.base),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    SkeletonBox(height: 14, borderRadius: 6),
                    SizedBox(height: 10),
                    SkeletonBox(height: 12, borderRadius: 6),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const _QuickActionsSkeleton(),
      ],
    );
  }

  Widget _buildGuest(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceAlt,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_outline_rounded,
                  size: 36,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.base),
              Text(
                'Sign in to IT Store',
                textAlign: TextAlign.center,
                style: AppTypography.headingMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Sign in to track orders and save your wishlist',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LoginScreen(),
                            ),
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
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Sign in',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.onPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SignupScreen(),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                          ),
                          side: const BorderSide(
                            color: AppColors.primary,
                            width: 1.2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Register',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _buildSettingsGroup(context, title: 'Help & information'),
      ],
    );
  }

  // ─── Signed in ─────────────────────────────────────────────────────────

  Widget _buildSignedIn(
    BuildContext context,
    String firstName,
    String fullName,
    String email,
    String? phone,
  ) {
    final initial = firstName.trim().isEmpty
        ? 'I'
        : firstName.trim().characters.first.toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.base),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  initial,
                  style: AppTypography.headingLarge.copyWith(
                    color: AppColors.onPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.base),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headingSmall,
                    ),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall,
                      ),
                    ],
                    if (phone != null && phone.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        phone,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _buildQuickActions(context),
        const SizedBox(height: AppSpacing.xl),
        _buildSettingsGroup(context, title: 'Help & information'),
        const SizedBox(height: AppSpacing.xl),
        _buildSignOut(context),
      ],
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    final tiles = <Widget>[
      _QuickActionTile(
        icon: Icons.receipt_long_outlined,
        label: 'Orders',
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const OrdersScreen()),
          );
        },
      ),
      _QuickActionTile(
        icon: Icons.favorite_border_rounded,
        label: 'Wishlist',
        onTap: () => widget.onNavigateTab?.call(AppTab.wishlist),
      ),
      _QuickActionTile(
        icon: Icons.support_agent_outlined,
        label: 'Support',
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ContactScreen()),
          );
        },
      ),
    ];

    return Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.md),
          Expanded(child: tiles[i]),
        ],
      ],
    );
  }

  Widget _buildSettingsGroup(BuildContext context, {required String title}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpacing.xs, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: AppTypography.badge.copyWith(
              color: AppColors.textMuted,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _SettingsRow(
                icon: Icons.info_outline_rounded,
                title: 'About IT Store',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AboutScreen()),
                  );
                },
              ),
              // Inset on both sides so the rule never touches the card edge.
              const Divider(
                height: 1,
                indent: AppSpacing.base,
                endIndent: AppSpacing.base,
                color: AppColors.border,
              ),
              _SettingsRow(
                icon: Icons.mail_outline_rounded,
                title: 'Contact us',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ContactScreen()),
                  );
                },
              ),
              const Divider(
                height: 1,
                indent: AppSpacing.base,
                endIndent: AppSpacing.base,
                color: AppColors.border,
              ),
              // There is no separate help screen; the FAQ list lives on the
              // support screen, so both rows intentionally open it.
              _SettingsRow(
                icon: Icons.help_outline_rounded,
                title: 'Help & FAQ',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ContactScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSignOut(BuildContext context) {
    return CustomButton(
      text: 'Sign Out',
      isOutlined: true,
      textColor: AppColors.primary,
      height: 48,
      borderRadius: 16,
      icon: const Icon(
        Icons.logout_rounded,
        size: 18,
        color: AppColors.primary,
      ),
      onPressed: () => _confirmSignOut(context),
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);

    final shouldSignOut = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Sign out?', style: AppTypography.headingMedium),
        content: Text(
          'You will need to sign in again to view your orders and wishlist.',
          style: AppTypography.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: AppColors.textSecondary,
            ),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: AppColors.primary,
            ),
            child: Text(
              'Sign out',
              style: AppTypography.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );

    if (shouldSignOut == true) {
      auth.logout();
    }
  }
}

/// Mirrors the signed-in quick-action row while the profile loads.
class _QuickActionsSkeleton extends StatelessWidget {
  const _QuickActionsSkeleton();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.md),
          const Expanded(child: SkeletonBox(height: 96, borderRadius: 18)),
        ],
      ],
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        container: true,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 96,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 24, color: AppColors.primary),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      label: title,
      child: InkWell(
        onTap: onTap,
        child: Container(
          // Keeps the row at the 48dp minimum tap target.
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.base,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(icon, size: 22, color: AppColors.primary),
              const SizedBox(width: AppSpacing.base),
              Expanded(
                child: ExcludeSemantics(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              // Every row uses this one chevron: same icon, size and slot.
              const ExcludeSemantics(
                child: Padding(
                  padding: EdgeInsets.only(left: AppSpacing.sm),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
