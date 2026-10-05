import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/constants/app_colors.dart';

enum TechTagVariant { tint, neutral, success, primary }

/// A tiny label (JetBrains Mono, 10px, weight 500, uppercase, letter spacing 0.8)
/// in a pill container with variants:
/// - tint: tint background (#EAF4FB) and navy text (#0B1B2E) [default]
/// - neutral: surfaceMuted background (#F3F7FA) and navy text (#0B1B2E)
/// - success: pale green background (#EAF8F0) and green text (#15752F)
/// - primary: primary background (#0A7BC4) and white text (#FFFFFF)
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
    final (backgroundColor, textColor) = switch (variant) {
      TechTagVariant.tint => (AppColors.tint, AppColors.navy),
      TechTagVariant.neutral => (AppColors.surfaceMuted, AppColors.navy),
      TechTagVariant.success => (AppColors.successBg, AppColors.successText),
      TechTagVariant.primary => (AppColors.primary, AppColors.onPrimary),
    };

    return Container(
      padding: padding ??
          const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 3,
          ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.jetBrainsMono(
          fontSize: 10,
          fontWeight: FontWeight.w500,
          color: textColor,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
