class AppAssets {
  AppAssets._();

  static const String logo = 'assets/images/logo.png';

  /// Master artwork for the IT Store brand. Source of truth for the PNGs below
  /// (Flutter cannot render SVG without flutter_svg).
  static const String logoSvg = 'assets/images/ITStoreLogo.svg';

  /// Rasterised [logoSvg] — icon + "IT / STORE" wordmark, @3x (780x192).
  static const String brandLockup = 'assets/images/it_store_lockup.png';

  /// Launcher icon source (1024x1024).
  static const String appIcon = 'assets/images/app_icon.png';

  /// Android adaptive-icon foreground (glyph only, transparent).
  static const String appIconForeground =
      'assets/images/app_icon_foreground.png';

  /// Decorative tech product photo used as the splash backdrop.
  static const String splashTech = 'assets/images/splash_tech.jpg';
  static const String fallbackProductImage =
      'https://images.unsplash.com/photo-1594035910387-fea47794261f?auto=format&fit=crop&w=1200&q=80';
  static const String fallbackHeroImage =
      'https://images.unsplash.com/photo-1541643600914-78b084683601?auto=format&fit=crop&w=2200&q=90';
  static const String fallbackAboutImage =
      'https://images.unsplash.com/photo-1592945403244-b3fbafd7f539?auto=format&fit=crop&w=2200&q=90';
}
