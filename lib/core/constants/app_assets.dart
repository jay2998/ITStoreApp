class AppAssets {
  AppAssets._();

  static const String logo = 'assets/images/logo.png';

  /// Master artwork for the IT Store brand. Source of truth for the PNGs below
  /// (Flutter cannot render SVG without flutter_svg).
  static const String logoSvg = 'assets/images/ITStoreLogo.svg';

  /// Rasterised [logoSvg] — icon + "IT / STORE" wordmark, @3x (435x192).
  static const String brandLockup = 'assets/images/it_store_lockup.png';

  /// Launcher icon source (1024x1024).
  static const String appIcon = 'assets/images/app_icon.png';

  /// Android adaptive-icon foreground (glyph only, transparent).
  static const String appIconForeground =
      'assets/images/app_icon_foreground.png';

  /// Decorative tech product photo used as the splash backdrop.
  static const String splashTech = 'assets/images/splash_tech.jpg';

  /// Local fallback art — bundled in the APK, never fetched over the network.
  /// Regenerate with `python tool/make_placeholders.py`.
  static const String placeholderProduct =
      'assets/images/placeholder_product.png';
  static const String placeholderHero = 'assets/images/placeholder_hero.png';
  static const String placeholderAbout = 'assets/images/placeholder_about.png';

  static const String fallbackProductImage = placeholderProduct;
  static const String fallbackHeroImage = placeholderHero;
  static const String fallbackAboutImage = placeholderAbout;
}
