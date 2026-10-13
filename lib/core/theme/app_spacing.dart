/// Single source of truth for the IT Store spacing scale.
///
/// Canonical scale: 4, 8, 12, 16, 24, 32.
///
/// [lg] (20) is an extra half-step that predates the scale and is kept for
/// existing layout gutters; prefer [xl] (24) for new work.
///
///   xs 4 · sm 8 · md 12 · base 16 · lg 20 · xl 24 · xxl 32
class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double base = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
}
