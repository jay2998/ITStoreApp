import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/constants/app_assets.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text_styles.dart';
import '../../providers/product_provider.dart';
import '../../providers/cms_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../widgets/tech/dot_grid.dart';
import '../main_navigation_screen.dart';

/// The style the rest of the app runs with (see `main.dart`). Restored when the
/// splash hands off to the home screen.
const SystemUiOverlayStyle _appSystemUiStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
);

/// IT Store flat launch screen: solid navy (#0A1A2F) background with primary blue DotGrid,
/// centred 112dp logo (radius 28), "IT STORE" in Space Grotesk 20px bold (letter spacing 4),
/// "TECHNOLOGY & ACCESSORIES" in JetBrains Mono 11px white70 (letter spacing 1.5),
/// and a thin 120dp primary-blue indeterminate progress line.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _reveal;
  late final AnimationController _sweep;
  late final CurvedAnimation _fade;

  bool _syncedMotionPreference = false;
  String? _bootstrapError;

  @override
  void initState() {
    super.initState();

    _reveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _sweep = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fade = CurvedAnimation(parent: _reveal, curve: Curves.easeOut);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bootstrapAppData();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_syncedMotionPreference) {
      if (MediaQuery.disableAnimationsOf(context) && _reveal.value < 1) {
        _reveal.value = 1;
      }
      return;
    }
    _syncedMotionPreference = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      _reveal.value = 1;
    } else {
      _reveal.forward();
      _sweep.repeat();
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    _reveal.dispose();
    _sweep.dispose();
    super.dispose();
  }

  Future<void> _bootstrapAppData() async {
    final start = DateTime.now();
    try {
      await Future.wait([
        Provider.of<ProductProvider>(context, listen: false).loadProducts(),
        Provider.of<CmsProvider>(context, listen: false).loadCmsData(),
        Provider.of<CartProvider>(context, listen: false).fetchCart(),
        Provider.of<WishlistProvider>(context, listen: false).fetchWishlist(),
      ]);
    } catch (error) {
      if (!mounted) return;
      setState(() => _bootstrapError = error.toString());
    }

    final elapsed = DateTime.now().difference(start).inMilliseconds;
    if (elapsed < 1800) {
      await Future.delayed(Duration(milliseconds: 1800 - elapsed));
    }

    if (mounted) {
      SystemChrome.setSystemUIOverlayStyle(_appSystemUiStyle);
      if (_bootstrapError == null) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 300),
            pageBuilder: (_, animation, secondaryAnimation) =>
                const MainNavigationScreen(),
            transitionsBuilder: (_, animation, secondaryAnimation, child) {
              return FadeTransition(opacity: animation, child: child);
            },
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.navy,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Positioned.fill(
              child: DotGrid(
                color: AppColors.primary,
                opacity: 0.10,
                spacing: 16,
              ),
            ),
            if (_bootstrapError != null)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildLogo(),
                    const SizedBox(height: 16),
                    _buildWordmark(),
                    const SizedBox(height: 6),
                    _buildTagline(),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      decoration: BoxDecoration(
                        color: AppColors.errorBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.error,
                            size: 32,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Unable to load the store',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyMedium.copyWith(
                              color: AppColors.onPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _bootstrapError!,
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.onPrimary.withValues(alpha: 0.7),
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () {
                              setState(() => _bootstrapError = null);
                              _bootstrapAppData();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.onPrimary,
                              elevation: 0,
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                            ),
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else
              FadeTransition(
                opacity: _fade,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildLogo(),
                      const SizedBox(height: 16),
                      _buildWordmark(),
                      const SizedBox(height: 6),
                      _buildTagline(),
                      const SizedBox(height: 64),
                      _buildProgressLine(),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogo() {
    const double size = 112;
    const double radius = 28;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: AppColors.softShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          AppAssets.appIcon,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Image.asset(
            AppAssets.logo,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => ColoredBox(
              color: AppColors.surfaceMuted,
              child: const Center(
                child: Icon(
                  Icons.memory_rounded,
                  size: 48,
                  color: AppColors.surfaceMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWordmark() {
    return Text(
      AppAssets.storeName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: AppTextStyles.price.copyWith(
        fontSize: 20,
        color: AppColors.onPrimary,
        letterSpacing: 4,
        fontFeatures: const [],
      ),
    );
  }

  Widget _buildTagline() {
    return Text(
      'Technology & Accessories',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: AppTextStyles.tag.copyWith(
        fontWeight: FontWeight.w500,
        color: Colors.white70,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildProgressLine() {
    const double width = 120;
    const double barHeight = 3;

    return SizedBox(
      width: width,
      height: barHeight,
      child: ClipRRect(
        borderRadius: AppRadius.pillBorder,
        child: ColoredBox(
          color: AppColors.onPrimary.withValues(alpha: 0.12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double track = constraints.maxWidth;
              final double bar = track * 0.42;

              return AnimatedBuilder(
                animation: _sweep,
                builder: (context, _) {
                  if (!_sweep.isAnimating) {
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: bar,
                        height: barHeight,
                        child: const ColoredBox(color: AppColors.primary),
                      ),
                    );
                  }

                  final double t = Curves.easeInOut.transform(_sweep.value);
                  final double travel = track + bar;

                  return Stack(
                    children: <Widget>[
                      Positioned(
                        left: -bar + travel * t,
                        top: 0,
                        bottom: 0,
                        width: bar,
                        child: const ColoredBox(color: AppColors.primary),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
