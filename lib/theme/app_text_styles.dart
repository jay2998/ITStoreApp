import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  // Headings: Space Grotesk
  static final TextStyle display = GoogleFonts.spaceGrotesk(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: AppColors.navy,
  );

  static final TextStyle h1 = GoogleFonts.spaceGrotesk(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.navy,
  );

  static final TextStyle h2 = GoogleFonts.spaceGrotesk(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.navy,
  );

  // Body: Plus Jakarta Sans
  static final TextStyle body = GoogleFonts.plusJakartaSans(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.navy,
    height: 1.4,
  );

  static final TextStyle caption = GoogleFonts.plusJakartaSans(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
  );

  // Prices: Space Grotesk with tabular figures
  static final TextStyle price = GoogleFonts.spaceGrotesk(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.navy,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );

  static final TextStyle priceLarge = GoogleFonts.spaceGrotesk(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.navy,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );

  static final TextStyle priceOriginal = GoogleFonts.spaceGrotesk(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
    decoration: TextDecoration.lineThrough,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );

  // Buttons & Nav Labels: Space Grotesk
  // White text on primary >= 15px semibold (Rule 8)
  static final TextStyle button = GoogleFonts.spaceGrotesk(
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );

  static final TextStyle navLabel = GoogleFonts.spaceGrotesk(
    fontSize: 12,
    fontWeight: FontWeight.w600,
  );

  // Tiny tags ONLY: JetBrains Mono
  static final TextStyle tag = GoogleFonts.jetBrainsMono(
    fontSize: 11,
    fontWeight: FontWeight.w600,
  );

  static final TextStyle badge = tag;
}
