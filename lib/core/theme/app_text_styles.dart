import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Single source of truth for the IT Store type system.
///
/// One heading family and one body family, exactly as the design system asks:
///   * Headings, prices and buttons → Space Grotesk
///   * Body, captions and nav labels → Inter
///
/// Screens must not override [TextStyle.fontFamily]; use these tokens (or the
/// matching `ThemeData.textTheme` slot) so every heading renders the same
/// family. The mono [tag] treatment is kept as a deliberate technical accent.
class AppTextStyles {
  AppTextStyles._();

  // ── Headings: Space Grotesk ─────────────────────────────────────
  static final TextStyle display = GoogleFonts.spaceGrotesk(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  static final TextStyle h1 = GoogleFonts.spaceGrotesk(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  static final TextStyle h2 = GoogleFonts.spaceGrotesk(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
  );

  /// Light-weight heading — the first line of two-line auth headings.
  ///
  /// Declared through [GoogleFonts.spaceGrotesk] rather than
  /// `h1.copyWith(fontWeight: …)` because google_fonts pins the family to the
  /// weight-specific face, so a later `copyWith` cannot change the glyph
  /// weight.
  static final TextStyle h1Light = GoogleFonts.spaceGrotesk(
    fontSize: 22,
    fontWeight: FontWeight.w300,
    color: AppColors.ink,
  );

  // ── Body: Inter ─────────────────────────────────────────────────
  static final TextStyle body = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.ink,
    height: 1.4,
  );

  static final TextStyle caption = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
    height: 1.3,
  );

  // ── Nav labels: Inter ───────────────────────────────────────────
  static final TextStyle navLabel = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.textMuted,
    height: 1.3,
  );

  static final TextStyle navLabelActive = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
    height: 1.3,
  );

  // ── Prices: Space Grotesk (tabular figures) ─────────────────────
  static final TextStyle price = GoogleFonts.spaceGrotesk(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );

  static final TextStyle priceLarge = GoogleFonts.spaceGrotesk(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );

  static final TextStyle priceOriginal = GoogleFonts.spaceGrotesk(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
    decoration: TextDecoration.lineThrough,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );

  // ── Buttons: Space Grotesk ──────────────────────────────────────
  static final TextStyle button = GoogleFonts.spaceGrotesk(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.onPrimary,
  );

  // ── Tiny tags: JetBrains Mono (technical accent) ────────────────
  static final TextStyle tag = GoogleFonts.jetBrainsMono(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
  );

  static final TextStyle badge = tag;
}
