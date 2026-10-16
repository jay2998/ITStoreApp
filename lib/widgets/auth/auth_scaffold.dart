import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/app_assets.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text_styles.dart';
import '../../theme/app_spacing.dart';

/// Shared chrome for the login / sign-up / forgot-password screens: back
/// button, IT Store wordmark, headline, one-line subtitle, and a vertically
/// centred or top-aligned scrollable body.
///
/// The body is wrapped in a [SingleChildScrollView] whose minimum height is the
/// viewport height, so short forms (forgot password) can be centred while tall
/// ones scroll freely, including while the keyboard is open.
class AuthScaffold extends StatelessWidget {
  /// First heading line, set in the light weight.
  final String titleLead;

  /// Second heading line, set in the bold weight.
  final String titleTrail;

  final String subtitle;
  final Widget child;
  final VoidCallback? onBack;
  final Widget? illustration;
  final bool centerContent;
  final Widget? footer;

  const AuthScaffold({
    super.key,
    required this.titleLead,
    required this.titleTrail,
    required this.subtitle,
    required this.child,
    this.onBack,
    this.illustration,
    this.centerContent = false,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    const horizontalPadding = EdgeInsets.symmetric(horizontal: AppSpacing.lg);
    const verticalPadding = EdgeInsets.symmetric(vertical: AppSpacing.md);

    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final availableHeight = math.max(
              0.0,
              constraints.maxHeight - AppSpacing.md * 2,
            );

            return SingleChildScrollView(
              padding: horizontalPadding.add(verticalPadding),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: availableHeight),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: centerContent
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
                  children: [
                    _buildTopBar(context),
                    const SizedBox(height: AppSpacing.xl),
                    if (illustration != null) ...[
                      illustration!,
                      const SizedBox(height: AppSpacing.xl),
                    ],
                    _buildHeading(),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    child,
                    if (footer != null) ...[
                      const SizedBox(height: AppSpacing.xl),
                      footer!,
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Two-line heading: light first line, bold second line.
  ///
  /// Colour and size come from the inline span styles (ink 22px), so the
  /// heading renders identically on light and dark backgrounds.
  Widget _buildHeading() {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$titleLead\n', style: AppTextStyles.h1Light),
          TextSpan(text: titleTrail, style: AppTextStyles.h1),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: 'Go back',
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
              style: IconButton.styleFrom(
                minimumSize: const Size(48, 48),
                maximumSize: const Size(48, 48),
                padding: EdgeInsets.zero,
                backgroundColor: AppColors.surface,
                foregroundColor: AppColors.textPrimary,
                shape: const CircleBorder(
                  side: BorderSide(color: AppColors.border),
                ),
              ),
              icon: const Icon(Icons.arrow_back_rounded, size: 20),
            ),
          ),
          const Center(child: AuthWordmark()),
        ],
      ),
    );
  }
}

/// Small IT Store lockup, matching the app bar.
class AuthWordmark extends StatelessWidget {
  const AuthWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            AppColors.blueLight.withValues(alpha: 0.25),
            AppColors.blueLight.withValues(alpha: 0.0),
          ],
        ),
      ),
      child: Semantics(
        label: 'IT Store',
        image: true,
        child: Image.asset(
          AppAssets.brandLockup,
          height: 36,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(
                  Icons.memory_rounded,
                  size: 14,
                  color: AppColors.onPrimary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'IT STORE',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Inline provider/API error, shared by the auth screens.
class AuthErrorBanner extends StatelessWidget {
  final String message;

  const AuthErrorBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: AppRadius.mdBorder,
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppColors.danger,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
