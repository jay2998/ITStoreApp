import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../models/product_model.dart';
import '../../core/theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../common/app_image.dart';
import '../common/skeleton_box.dart';
import '../tech/corner_brackets.dart';
import '../tech/dot_grid.dart';
import '../tech/tech_tag.dart';

/// Animated featured-products carousel for the Home screen.
///
/// Features:
/// - [PageView] with 0.88 viewport fraction so adjacent cards peek in.
/// - Auto-advances every 4.5s with a smooth 450ms [Curves.easeOutCubic] slide.
/// - Auto-advance pauses on user interaction (touch/drag) and resumes after
///   3s of inactivity.
/// - Auto-advance stops when [isActive] is false (Home tab invisible), when
///   the app is backgrounded, or when reduced motion is requested.
/// - Cards feature a navy-to-deep-blue gradient, a pulsing radial glow, tag chip,
///   product name, price, "Shop now" pill button, gentle floating image motion,
///   and horizontal scroll parallax.
/// - Progress dots below the card where the active dot stretches into a pill
///   and fills with a progress bar over 4.5 seconds.
class FeaturedCarousel extends StatefulWidget {
  final List<ProductModel> products;
  final void Function(ProductModel product) onShopNow;
  final bool isLoading;
  final bool isActive;

  const FeaturedCarousel({
    super.key,
    required this.products,
    required this.onShopNow,
    this.isLoading = false,
    this.isActive = true,
  });

  @override
  State<FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<FeaturedCarousel>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  late final PageController _pageController;
  late final AnimationController _pulseController;
  late final AnimationController _floatController;
  late final AnimationController _progressController;

  Timer? _autoAdvanceTimer;
  Timer? _resumeTimer;

  int _currentIndex = 0;
  double _pageOffset = 0.0;
  bool _isUserInteracting = false;

  /// Last reduced-motion value seen by [didChangeDependencies].
  ///
  /// [appAnimationsEnabled] reads a MediaQuery aspect, so *every* MediaQuery
  /// change (keyboard inset, text scale, orientation) re-enters
  /// [didChangeDependencies]. Restarting the auto-advance there reset the
  /// progress pill and the 4.5s countdown mid-slide, so only a real change of
  /// the reduced-motion flag is allowed to restart.
  bool? _lastAnimationsEnabled;

  static const Duration _autoAdvanceInterval = Duration(milliseconds: 4500);
  static const Duration _pageTransitionDuration = Duration(milliseconds: 450);
  static const Duration _resumeDelay = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _pageController = PageController(viewportFraction: 0.88);
    _pageController.addListener(_onPageScroll);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _progressController = AnimationController(
      vsync: this,
      duration: _autoAdvanceInterval,
    );
  }

  void _onPageScroll() {
    if (_pageController.hasClients) {
      setState(() {
        _pageOffset = _pageController.page ?? _currentIndex.toDouble();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = appAnimationsEnabled(context);
    if (_lastAnimationsEnabled == enabled) return;
    _lastAnimationsEnabled = enabled;
    _startAnimationsAndTimers();
  }

  @override
  void didUpdateWidget(covariant FeaturedCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive ||
        widget.products.length != oldWidget.products.length) {
      _startAnimationsAndTimers();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startAnimationsAndTimers();
    } else {
      _stopAllTimersAndAnimations();
    }
  }

  void _startAnimationsAndTimers() {
    if (!mounted) return;

    final enableAnimations = appAnimationsEnabled(context);

    // Pulse/float only run while the Home tab is actually visible; when
    // [isActive] turns false the widget stays mounted and would otherwise tick
    // both infinite controllers behind a hidden subtree.
    if (enableAnimations && widget.isActive) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
      if (!_floatController.isAnimating) {
        _floatController.repeat(reverse: true);
      }
    } else {
      _pulseController.stop();
      _floatController.stop();
    }

    if (widget.isActive &&
        enableAnimations &&
        widget.products.length > 1 &&
        !_isUserInteracting) {
      _restartAutoAdvance();
    } else {
      _stopAutoAdvance();
    }
  }

  void _stopAllTimersAndAnimations() {
    _stopAutoAdvance();
    _pulseController.stop();
    _floatController.stop();
  }

  void _stopAutoAdvance() {
    _autoAdvanceTimer?.cancel();
    _autoAdvanceTimer = null;
    _resumeTimer?.cancel();
    _resumeTimer = null;
    _progressController.stop();
  }

  void _restartAutoAdvance() {
    _autoAdvanceTimer?.cancel();
    _resumeTimer?.cancel();

    if (!mounted || widget.products.length <= 1) return;

    _progressController.forward(from: 0.0);

    _autoAdvanceTimer = Timer(_autoAdvanceInterval, () {
      if (!mounted || _isUserInteracting || !widget.isActive) return;
      // The PageView is not always attached while we are mounted - it can be
      // rebuilt, or live in a tab the shell is not painting - and
      // animateToPage asserts on a detached controller.
      if (!_pageController.hasClients) return;
      final nextIndex = (_currentIndex + 1) % widget.products.length;
      _pageController
          .animateToPage(
            nextIndex,
            duration: _pageTransitionDuration,
            curve: Curves.easeOutCubic,
          )
          .then((_) {
            if (mounted) {
              _precacheNextImage(nextIndex);
            }
          });
    });
  }

  void _onPointerDown() {
    _isUserInteracting = true;
    _stopAutoAdvance();
  }

  void _onPointerUpOrCancel() {
    _isUserInteracting = false;
    _resumeTimer?.cancel();
    _resumeTimer = Timer(_resumeDelay, () {
      if (mounted && widget.isActive && appAnimationsEnabled(context)) {
        _restartAutoAdvance();
      }
    });
  }

  void _precacheNextImage(int index) {
    if (widget.products.isEmpty) return;
    final nextIdx = (index + 1) % widget.products.length;
    final nextProduct = widget.products[nextIdx];
    final url = nextProduct.mainImage;
    if (url.isEmpty) return;

    if (url.startsWith('http://') || url.startsWith('https://')) {
      precacheImage(CachedNetworkImageProvider(url), context);
    } else {
      precacheImage(AssetImage(url), context);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopAllTimersAndAnimations();
    _pageController.removeListener(_onPageScroll);
    _pageController.dispose();
    _pulseController.dispose();
    _floatController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading) {
      return const _CarouselSkeleton();
    }

    if (widget.products.isEmpty) {
      return const SizedBox.shrink();
    }

    final count = widget.products.length;

    return RepaintBoundary(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Listener(
            onPointerDown: (_) => _onPointerDown(),
            onPointerUp: (_) => _onPointerUpOrCancel(),
            onPointerCancel: (_) => _onPointerUpOrCancel(),
            child: SizedBox(
              height: 220,
              child: PageView.builder(
                controller: _pageController,
                itemCount: count,
                onPageChanged: (index) {
                  setState(() {
                    _currentIndex = index;
                  });
                  _precacheNextImage(index);
                  if (!_isUserInteracting &&
                      widget.isActive &&
                      appAnimationsEnabled(context)) {
                    _restartAutoAdvance();
                  }
                },
                itemBuilder: (context, index) {
                  final product = widget.products[index];
                  final pageOffset = _pageOffset - index;
                  return _FeaturedCardItem(
                    product: product,
                    onShopNow: () => widget.onShopNow(product),
                    pageOffset: pageOffset,
                    pulseAnimation: _pulseController,
                    floatAnimation: _floatController,
                  );
                },
              ),
            ),
          ),
          if (count > 1) ...[
            const SizedBox(height: 12),
            _ProgressDotsRow(
              count: count,
              currentIndex: _currentIndex,
              progressController: _progressController,
              onDotTap: (index) {
                if (!_pageController.hasClients) return;
                _pageController.animateToPage(
                  index,
                  duration: _pageTransitionDuration,
                  curve: Curves.easeOutCubic,
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _FeaturedCardItem extends StatelessWidget {
  final ProductModel product;
  final VoidCallback onShopNow;
  final double pageOffset;
  final Animation<double> pulseAnimation;
  final Animation<double> floatAnimation;

  const _FeaturedCardItem({
    required this.product,
    required this.onShopNow,
    required this.pageOffset,
    required this.pulseAnimation,
    required this.floatAnimation,
  });

  String _tagLabel(ProductModel product) {
    if (product.isNewArrival) return 'NEW ARRIVAL';
    if (product.hasDiscount) return '${product.discountPercentage}% OFF';
    if (product.isBestSeller) return 'BEST SELLER';
    if (product.isFeatured) return 'FEATURED';
    return 'TRENDING';
  }

  @override
  Widget build(BuildContext context) {
    final enableMotion = appAnimationsEnabled(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Container(
        height: 220,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: AppColors.glow(
            color: AppColors.blueLight,
            blur: 20,
            opacity: 0.22,
            offset: const Offset(0, 8),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Navy-to-deep-blue gradient background
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF071426), Color(0xFF0B3A63)],
                  ),
                ),
              ),
            ),

            // Pulsing radial blue glow in top-right corner
            Positioned(
              top: -40,
              right: -40,
              width: 180,
              height: 180,
              child: AnimatedBuilder(
                animation: pulseAnimation,
                builder: (context, _) {
                  final opacity = enableMotion
                      ? 0.25 + (pulseAnimation.value * 0.25)
                      : 0.35;
                  return Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppColors.blueLight.withValues(alpha: opacity),
                          AppColors.blueLight.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Tech dot grid & corner brackets
            Positioned.fill(
              child: DotGrid(
                color: AppColors.primary,
                opacity: 0.08,
                spacing: 16,
              ),
            ),
            CornerBrackets(
              color: AppColors.primary,
              inset: 12,
              bracketSize: 12,
              strokeWidth: 1.5,
              child: Row(
                children: [
                  // Left Content
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TechTag(
                            label: _tagLabel(product),
                            variant: TechTagVariant.primary,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            product.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.h2.copyWith(
                              color: AppColors.onPrimary,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            CurrencyFormatter.format(product.price),
                            style: AppTextStyles.button.copyWith(
                              color: AppColors.blueLight,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              onPressed: onShopNow,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: AppColors.onPrimary,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                                minimumSize: const Size(48, 48),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                'Shop now',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.button.copyWith(
                                  fontSize: 13,
                                  color: AppColors.onPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Right Floating Image with Parallax
                  SizedBox(
                    width: 130,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: AnimatedBuilder(
                        animation: floatAnimation,
                        builder: (context, child) {
                          final floatOffset = enableMotion
                              ? math.sin(floatAnimation.value * 2 * math.pi) * 4
                              : 0.0;
                          final floatRotation = enableMotion
                              ? math.sin(floatAnimation.value * 2 * math.pi) *
                                    0.03
                              : 0.0;
                          final parallaxOffset = pageOffset * -28;

                          return Transform.translate(
                            offset: Offset(parallaxOffset, floatOffset),
                            child: Transform.rotate(
                              angle: floatRotation,
                              child: child,
                            ),
                          );
                        },
                        child: AppImage(
                          imageUrl: product.mainImage,
                          fit: BoxFit.contain,
                          placeholder: (context, url) => const SkeletonBox(
                            borderRadius: 16,
                            color: Colors.white10,
                          ),
                          errorWidget: (context, url, error) => const Center(
                            child: Icon(
                              Icons.devices_other_rounded,
                              size: 36,
                              color: Colors.white54,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressDotsRow extends StatelessWidget {
  final int count;
  final int currentIndex;
  final AnimationController progressController;
  final ValueChanged<int> onDotTap;

  const _ProgressDotsRow({
    required this.count,
    required this.currentIndex,
    required this.progressController,
    required this.onDotTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          // The dot itself stays 7dp, but the tap target is padded to 44dp
          // (the platform minimum) and named "Go to slide N" so TalkBack can
          // reach and describe it. It used to be a bare GestureDetector on a
          // 24dp-tall box with no semantics at all.
          Semantics(
            button: true,
            selected: i == currentIndex,
            label: 'Go to slide ${i + 1}',
            child: GestureDetector(
              onTap: () => onDotTap(i),
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: i == currentIndex
                      ? _ActiveProgressDot(
                          progressController: progressController,
                        )
                      : Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: AppColors.navy.withValues(alpha: 0.25),
                            shape: BoxShape.circle,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ActiveProgressDot extends StatelessWidget {
  final AnimationController progressController;

  const _ActiveProgressDot({required this.progressController});

  @override
  Widget build(BuildContext context) {
    final enableMotion = appAnimationsEnabled(context);

    return Container(
      width: 28,
      height: 7,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(4),
      ),
      clipBehavior: Clip.antiAlias,
      child: enableMotion
          ? AnimatedBuilder(
              animation: progressController,
              builder: (context, _) {
                return FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progressController.value.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                );
              },
            )
          : Container(
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
    );
  }
}

class _CarouselSkeleton extends StatelessWidget {
  const _CarouselSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: SkeletonBox(height: 220, borderRadius: 24),
    );
  }
}
