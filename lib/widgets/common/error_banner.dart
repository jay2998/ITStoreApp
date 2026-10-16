import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../theme/app_spacing.dart';

/// Compact inline failure notice for one section of a scroll view.
///
/// [ErrorState] takes over the whole screen, which is wrong when only part of
/// a page failed (one feed, one rail): the rest of the page would vanish with
/// it. This stays in the flow, so the page keeps rendering and the failed
/// part says plainly what went wrong and offers a retry.
///
/// The banner owns the 16dp screen gutter ([AppSpacing.base]) so a caller can
/// drop it straight into a scroll view without re-padding it.
class ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final String retryLabel;

  const ErrorBanner({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel = 'Retry',
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      // The visual text is already announced by the message node; the label
      // only prefixes it so a screen reader hears the urgency first.
      label: 'Error. $message',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.base,
          AppSpacing.xs,
          AppSpacing.base,
          AppSpacing.xs,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.xs,
            AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: AppColors.errorBg,
            borderRadius: AppRadius.lgBorder,
            border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 20,
                color: AppColors.error,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.error,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  // 48dp tap target even though the label is small.
                  minimumSize: const Size(48, 48),
                  foregroundColor: AppColors.error,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                ),
                child: Text(
                  retryLabel,
                  maxLines: 1,
                  style: AppTypography.button.copyWith(
                    fontSize: 13,
                    color: AppColors.error,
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
