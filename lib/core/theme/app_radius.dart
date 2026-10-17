import 'package:flutter/material.dart';

/// Single source of truth for the IT Store corner-radius scale.
///
/// Canonical scale: 12, 16, 18 (card), 20, 26, pill.
///
///   none 0   · sm 4    · base 8   · md 12 · lg 16 · card 18 · xl 20 · xxl 26 · pill 999
///   (sm/base are legacy small radii: tags and inputs.)
///
///   md 12  product cards
///   lg 16  surface cards, inputs
///   card 18  card radius used across checkout / order / contact surfaces
///   xl 20  large surface cards
///   xxl 26 marketing / hero surfaces
///   pill 999  pill buttons & chips
class AppRadius {
  AppRadius._();

  static const double none = 0;
  static const double sm = 4;
  static const double base = 8;
  static const double md = 12;
  static const double lg = 16;

  /// Card radius used across the checkout, order and contact surfaces, which
  /// all call `BorderRadius.circular(18)` inline today (and `cardTheme` uses
  /// 20). Kept as an explicit token so those ~20 sites can migrate onto the
  /// scale later instead of sprinkling magic numbers.
  static const double card = 18;

  static const double xl = 20;
  static const double xxl = 26;
  static const double pill = 999;

  static BorderRadius get noneBorder => BorderRadius.circular(none);
  static BorderRadius get smBorder => BorderRadius.circular(sm);
  static BorderRadius get baseBorder => BorderRadius.circular(base);
  static BorderRadius get mdBorder => BorderRadius.circular(md);
  static BorderRadius get lgBorder => BorderRadius.circular(lg);
  static BorderRadius get cardBorder => BorderRadius.circular(card);
  static BorderRadius get xlBorder => BorderRadius.circular(xl);
  static BorderRadius get xxlBorder => BorderRadius.circular(xxl);
  static BorderRadius get pillBorder => BorderRadius.circular(pill);
}
