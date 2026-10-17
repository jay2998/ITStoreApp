import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text_styles.dart';

enum TechTagVariant { tint, neutral, success, primary }

/// A tiny label (JetBrains Mono, 11px, weight 500, uppercase, letter spacing 0.8)
/// in a pill container with variants:
/// - tint: tint background (#EAF4FB) and navy text (#0A1A2F) [default]
/// - neutral: surfaceMuted background (#F3F7FA) and navy text (#0A1A2F)
/// - success: pale green background (#EAF8F0) and green text (#15752F)
/// - primary: primary background (#0A7BC4) and white text (#FFFFFF)
///
/// Display-only: nothing tappable inside, so it needs no tap-target padding.
class TechTag extends StatelessWidget {
  final String label;
  final TechTagVariant variant;
  final EdgeInsetsGeometry? padding;

  const TechTag({
    super.key,
    required this.label,
    this.variant = TechTagVariant.tint,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (backgroundColor, textColor) = switch (variant) {
      TechTagVariant.tint => (palette.tint, palette.navy),
      TechTagVariant.neutral => (palette.surfaceMuted, palette.navy),
      TechTagVariant.success => (palette.successBg, palette.successText),
      TechTagVariant.primary => (palette.primary, palette.onPrimary),
    };

    return Container(
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: AppRadius.pillBorder,
      ),
      child: Text(
        label.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.tag.copyWith(
          fontSize: 11, // was 10; 11sp is the app's minimum legible size
          fontWeight: FontWeight.w500,
          color: textColor,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
