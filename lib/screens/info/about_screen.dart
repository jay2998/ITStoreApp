import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../providers/cms_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/tech/dot_grid.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cms = Provider.of<CmsProvider>(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text('About IT Store', style: AppTypography.headingMedium),
        leading: IconButton(
          tooltip: 'Go back',
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: AppColors.textPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: Colors.white,
        onRefresh: () => cms.loadCmsData(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _TechHero(),
              const SizedBox(height: AppSpacing.xl),

              const _SectionTitle(
                'Our promise',
                'Three things we hold to on every order.',
              ),
              const SizedBox(height: AppSpacing.md),
              const _PromiseTiles(),

              const SizedBox(height: AppSpacing.xl),

              const _SectionTitle(
                'What you get',
                'Short answers, no fine print.',
              ),
              const SizedBox(height: AppSpacing.md),
              const _ValueCards(),

              const SizedBox(height: AppSpacing.xl),

              const _SectionTitle(
                'Why shop with us',
                'The short version.',
              ),
              const SizedBox(height: AppSpacing.md),
              const _WhyList(),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionTitle(this.title, this.subtitle);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTypography.headingMedium),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}

/// Flat navy hero card with DotGrid.
class _TechHero extends StatelessWidget {
  const _TechHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 208),
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: AppColors.primary,
      ),
      child: Stack(
        alignment: Alignment.center,
        fit: StackFit.loose,
        children: [
          const Positioned.fill(
            child: DotGrid(
              color: AppColors.onPrimary,
              opacity: 0.12,
              spacing: 20,
            ),
          ),
          Positioned(
            right: -14,
            top: 18,
            child: Icon(
              Icons.devices_rounded,
              size: 132,
              color: AppColors.onPrimary.withValues(alpha: 0.10),
            ),
          ),
          Positioned(
            right: 34,
            bottom: -10,
            child: Icon(
              Icons.memory_rounded,
              size: 74,
              color: AppColors.onPrimary.withValues(alpha: 0.10),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'IT STORE',
                    style: AppTypography.badge.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Tech you can rely on',
                  style: AppTypography.displayMedium.copyWith(
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Laptops, phones, gaming, audio and more — '
                  'chosen for reliability, not hype.',
                  style: AppTypography.bodySmall.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                    height: 1.5,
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

class _PromiseTiles extends StatelessWidget {
  const _PromiseTiles();

  @override
  Widget build(BuildContext context) {
    const promises = <(IconData, String, String)>[
      (
        Icons.verified_user_outlined,
        'Genuine products',
        'Sourced from authorised sellers.',
      ),
      (
        Icons.local_shipping_outlined,
        'Nationwide delivery',
        'Delivered across Pakistan.',
      ),
      (
        Icons.lock_outline_rounded,
        'Secure checkout',
        'Pay how you prefer, safely.',
      ),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < promises.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceAlt,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      promises[i].$1,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    promises[i].$2,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    promises[i].$3,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(
                      fontSize: 11,
                      color: AppColors.textMuted,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ValueCards extends StatelessWidget {
  const _ValueCards();

  @override
  Widget build(BuildContext context) {
    const values = <(IconData, String, String)>[
      (
        Icons.inventory_2_outlined,
        'Wide range',
        'Laptops, smartphones, gaming, audio, cameras, wearables and '
            'accessories in one place.',
      ),
      (
        Icons.price_check_outlined,
        'Clear pricing',
        'Prices in PKR with any discount shown before you pay.',
      ),
      (
        Icons.replay_rounded,
        'Easy returns',
        'Changed your mind? Returning an item is straightforward.',
      ),
    ];

    return Column(
      children: [
        for (var i = 0; i < values.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.base),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    values[i].$1,
                    size: 21,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        values[i].$2,
                        style: AppTypography.bodyMedium.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        values[i].$3,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _WhyList extends StatelessWidget {
  const _WhyList();

  @override
  Widget build(BuildContext context) {
    const reasons = <(IconData, String)>[
      (Icons.check_rounded, 'Add to bag and check out in a few taps'),
      (Icons.receipt_long_outlined, 'Track every order from placed to delivered'),
      (Icons.support_agent_outlined, 'Reach us by email or phone'),
      (Icons.favorite_border_rounded, 'Save items to your wishlist for later'),
    ];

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
          for (var i = 0; i < reasons.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(reasons[i].$1, size: 18, color: AppColors.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    reasons[i].$2,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textPrimary,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
