import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../theme/app_spacing.dart';

enum StatusChipTone { neutral, sale, success, danger }

class StatusChip extends StatelessWidget {
  final String label;
  final StatusChipTone tone;
  final bool compact;

  const StatusChip({
    super.key,
    required this.label,
    this.tone = StatusChipTone.neutral,
    this.compact = false,
  });

  Color get _foreground => switch (tone) {
    StatusChipTone.danger => AppColors.error,
    StatusChipTone.sale => AppColors.navy,
    StatusChipTone.neutral || StatusChipTone.success => AppColors.primary,
  };

  Color get _background => switch (tone) {
    StatusChipTone.danger => AppColors.errorBg,
    StatusChipTone.sale => AppColors.tint,
    StatusChipTone.neutral || StatusChipTone.success => AppColors.surfaceMuted,
  };

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: compact ? AppSpacing.xs : AppSpacing.sm,
      vertical: compact ? 2 : AppSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: _background,
      borderRadius: AppRadius.pillBorder,
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.bodySmall.copyWith(
        color: _foreground,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
