import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../theme/app_spacing.dart';

class AppSnackbar {
  AppSnackbar._();

  /// Positive confirmation (item added, code sent, profile saved).
  static void success(BuildContext context, String message) {
    _show(context, message, Icons.check_circle_rounded, AppColors.success);
  }

  /// Failure that needs the user's attention — accent is the error red so it
  /// never reads as a success at a glance.
  static void error(BuildContext context, String message) {
    _show(context, message, Icons.error_rounded, AppColors.error);
  }

  /// Neutral, non-judgemental notice.
  static void info(BuildContext context, String message) {
    _show(context, message, Icons.info_rounded, AppColors.blueLight);
  }

  /// Success/error notice with a single inline action (e.g. UNDO).
  static void action(
    BuildContext context,
    String message, {
    required String actionLabel,
    required VoidCallback onPressed,
    IconData icon = Icons.check_circle_rounded,
    Color accent = AppColors.success,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.surface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            label: actionLabel,
            textColor: AppColors.blueLight,
            onPressed: onPressed,
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.navy,
          duration: const Duration(milliseconds: 4000),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.mdBorder),
        ),
      );
  }

  static void _show(
    BuildContext context,
    String message,
    IconData icon,
    Color accent,
  ) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.surface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.navy,
          duration: const Duration(milliseconds: 2500),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.mdBorder),
        ),
      );
  }
}
