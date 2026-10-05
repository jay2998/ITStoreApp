import 'package:flutter/material.dart';

/// Central theme tokens.
///
/// [primary] is the single place to adjust the blue ink value — every button,
/// chip, badge, icon, progress bar and navigation indicator derives from it.
class AppColors {
  AppColors._();

  // ── Tokens (Rule 1) ───────────────────────────────────────────────────
  static const Color primary = Color(0xFF0A7BC4);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color navy = Color(0xFF0B1B2E);
  static const Color tint = Color(0xFFEAF4FB);
  static const Color surfaceMuted = Color(0xFFF3F7FA);
  static const Color border = Color(0xFFE1EAF1);
  static const Color textMuted = Color(0xFF5B6B7B);
  static const Color background = Color(0xFFFFFFFF);
  static const Color error = Color(0xFFD93025);
  static const Color success = Color(0xFF1E8E3E);

  // ── Derived Surfaces & Text ───────────────────────────────────────────
  static const Color surface = background; // #FFFFFF
  static const Color textPrimary = navy; // #0B1B2E
  static const Color textSecondary = textMuted; // #5B6B7B
  static const Color textLight = onPrimary; // #FFFFFF
  static const Color surfaceAlt = surfaceMuted; // #F3F7FA
  static const Color borderLight = border; // #E1EAF1

  // ── Status & Accent Helpers ───────────────────────────────────────────
  static const Color errorBg = Color(0xFFFEF2F2);
  static const Color successText = Color(0xFF15752F);
  static const Color successBg = Color(0xFFEAF8F0);

  // ── Legacy & Compatibility Aliases ────────────────────────────────────
  static const Color primaryDark = primary;
  static const Color primaryBright = primary;
  static const Color primaryDeep = primary;
  static const Color heroBlue = primary;
  static const Color brandBlue = primary;
  static const Color secondary = primary;
  static const Color accentGold = primary;
  static const Color accentGoldLight = tint;
  static const Color cyan = primary;
  static const Color danger = error;
  static const Color slate = textMuted;

  static const Color splashBackground = background;

  // Former metallic neutrals
  static const Color metalMist = surface;
  static const Color metalSteel = surfaceMuted;
  static const Color metalChrome = border;
  static const Color metalGunmetal = textPrimary;

  /// Neutral soft shadow: black at 6%, blur 24, offset (0, 8).
  static const List<BoxShadow> softShadow = <BoxShadow>[
    BoxShadow(color: Color(0x0F000000), blurRadius: 24, offset: Offset(0, 8)),
  ];
}
