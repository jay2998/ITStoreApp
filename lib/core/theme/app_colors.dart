import 'package:flutter/material.dart';

/// Single source of truth for the IT Store colour system.
///
/// Design direction: futuristic but simple. Light background with brand-blue
/// accents, deep-navy dark surfaces, and a lighter blue reserved for glows and
/// highlights.
///
/// The brand [blue] is the only primary colour — every button, chip, badge,
/// icon, progress bar and navigation indicator derives from it. Do not
/// introduce a second primary.
///
/// ## Core tokens
/// | token       | value     | role                                  |
/// |-------------|-----------|---------------------------------------|
/// | [blue]      | `#0A7BC4` | brand primary (≈ the spec's #0B7BC4)  |
/// | [blueLight] | `#39A7F0` | glows / highlights / dark-mode accent |
/// | [ink]       | `#0A1A2F` | deep navy: headings & dark surfaces   |
/// | [bg]        | `#F4F8FC` | page background                       |
/// | [card]      | `#FFFFFF` | cards & elevated surfaces             |
/// | [line]      | `#E1EAF3` | hairline borders & dividers           |
/// | [muted]     | `#5B6B80` | secondary / supporting text           |
/// | [success]   | `#1E8E3E` | positive states                       |
/// | [error]     | `#D93025` | negative states                       |
class AppColors {
  AppColors._();

  // ── Core tokens ─────────────────────────────────────────────────
  /// Brand primary blue. Kept as the existing app blue (≈ the spec #0B7BC4).
  static const Color blue = Color(0xFF0A7BC4);

  /// Lighter blue reserved for glows, highlights and the dark-mode accent.
  static const Color blueLight = Color(0xFF39A7F0);

  /// Deep navy used for headings and dark surfaces.
  static const Color ink = Color(0xFF0A1A2F);

  /// Page background.
  static const Color bg = Color(0xFFF4F8FC);

  /// Cards and elevated surfaces.
  static const Color card = Color(0xFFFFFFFF);

  /// Hairline borders and dividers.
  static const Color line = Color(0xFFE1EAF3);

  /// Secondary / supporting text.
  ///
  /// Darkened from #6B7C93, which measured ≈3.98:1 on [bg] (#F4F8FC) — below
  /// the WCAG AA 4.5:1 floor for body text. #5B6B80 measures ≈5.1:1.
  static const Color muted = Color(0xFF5B6B80);

  static const Color success = Color(0xFF1E8E3E);
  static const Color error = Color(0xFFD93025);

  // ── Light Theme Tokens ──────────────────────────────────────────
  static const Color _lightBackground = bg;
  static const Color _lightSurface = card;
  static const Color _lightNavy = ink;
  static const Color _lightPrimary = blue;
  static const Color _lightBorder = line;
  static const Color _lightTextMuted = muted;
  static const Color _lightTint = Color(0xFFEAF4FB);
  static const Color _lightSurfaceMuted = Color(0xFFF3F7FA);

  // ── Dark Theme Tokens ───────────────────────────────────────────
  // Deep-navy surfaces with the lighter blue as the accessible accent.
  static const Color _darkBackground = ink;
  static const Color _darkSurface = Color(0xFF12263F);
  static const Color _darkPrimary = blueLight;
  static const Color _darkOnPrimary = Color(0xFF07131F);
  static const Color _darkTextPrimary = Color(0xFFE9F1F9);
  static const Color _darkTextMuted = Color(0xFF9DB2C8);
  static const Color _darkBorder = Color(0xFF1E3A57);
  static const Color _darkSurfaceMuted = Color(0xFF16293F);

  // ── Selected theme values ───────────────────────────────────────
  static const Color primary = _lightPrimary;
  static const Color onPrimary = card;
  static const Color navy = _lightNavy;
  static const Color tint = _lightTint;
  static const Color surfaceMuted = _lightSurfaceMuted;
  static const Color border = _lightBorder;
  static const Color textMuted = _lightTextMuted;
  static const Color background = _lightBackground;
  static const Color surface = _lightSurface;

  // ── Dark theme tokens ───────────────────────────────────────────
  static const Color darkBackground = _darkBackground;
  static const Color darkSurface = _darkSurface;
  static const Color darkPrimary = _darkPrimary;
  static const Color darkOnPrimary = _darkOnPrimary;
  static const Color darkTextPrimary = _darkTextPrimary;
  static const Color darkTextMuted = _darkTextMuted;
  static const Color darkBorder = _darkBorder;
  static const Color darkSurfaceMuted = _darkSurfaceMuted;

  // ── Derived Surfaces & Text ─────────────────────────────────────
  static const Color textPrimary = ink;
  static const Color textSecondary = muted;

  /// Unselected bottom-navigation icon/label tint on the navy bar.
  ///
  /// A cool grey-blue; 6.97:1 on [navy], so the tab labels stay legible.
  static const Color navInactive = Color(0xFF8FA6BF);

  /// Gradient behind the product-card image tiles (#EAF3FB → #F8FBFE).
  ///
  /// These values are genuinely distinct from [tint] (#EAF4FB) and
  /// [surfaceMuted] (#F3F7FA), so they get their own tokens instead of raw
  /// `Color(0x…)` literals in the card.
  static const Color imageTileStart = Color(0xFFEAF3FB);
  static const Color imageTileEnd = Color(0xFFF8FBFE);

  static const Color textLight = onPrimary;
  static const Color surfaceAlt = surfaceMuted;
  static const Color borderLight = border;

  // ── Status & Accent Helpers ─────────────────────────────────────
  static const Color errorBg = Color(0xFFFEF2F2);
  static const Color successText = Color(0xFF15752F);
  static const Color successBg = Color(0xFFEAF8F0);

  // ── Legacy & Compatibility Aliases ──────────────────────────────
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

  // ── Shadows ─────────────────────────────────────────────────────

  /// Neutral soft shadow: black at 6%, blur 24, offset (0, 8).
  static const List<BoxShadow> softShadow = <BoxShadow>[
    BoxShadow(color: Color(0x0F000000), blurRadius: 24, offset: Offset(0, 8)),
  ];

  /// Soft blue glow for active elements — primary buttons, selected chips,
  /// focused cards. Defaults to the [blueLight] highlight hue.
  static List<BoxShadow> glow({
    Color color = blueLight,
    double blur = 24,
    double spread = 0,
    double opacity = 0.35,
    Offset offset = const Offset(0, 8),
  }) {
    return <BoxShadow>[
      BoxShadow(
        color: color.withValues(alpha: opacity),
        blurRadius: blur,
        spreadRadius: spread,
        offset: offset,
      ),
    ];
  }
}
