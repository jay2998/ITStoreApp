import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_motion.dart';

/// Colour a skeleton tile paints at the current point of the shimmer pulse.
///
/// [ShimmerLoading] rebuilds this on every tick of its controller, so tiles
/// that ask for [of] breathe between [AppColors.surfaceMuted] and
/// [AppColors.border]. Content that is not a tile - a card outline, an image -
/// is deliberately left alone so the pulse never flattens its contrast.
class ShimmerPulse extends InheritedWidget {
  const ShimmerPulse({super.key, required this.color, required super.child});

  /// The colour to paint right now.
  final Color color;

  /// Current pulse colour, or [fallback] when there is no shimmer above.
  static Color of(
    BuildContext context, {
    Color fallback = AppColors.surfaceMuted,
  }) {
    return context.dependOnInheritedWidgetOfExactType<ShimmerPulse>()?.color ??
        fallback;
  }

  @override
  bool updateShouldNotify(ShimmerPulse oldWidget) => color != oldWidget.color;
}

/// Luxury Shimmer effect container with sweeping gradient beam.
///
/// Nesting is cheap: a [ShimmerLoading] (or a [SkeletonBox]) that already sits
/// under another one does not start its own ticker — it reads the ancestor's
/// [ShimmerPulse] colour instead, so a whole skeleton section still runs a
/// single animation. Only the outermost node owns the controller.
class ShimmerLoading extends StatefulWidget {
  final Widget child;
  final bool isLoading;
  final Color? baseColor;
  final Color? highlightColor;

  const ShimmerLoading({
    super.key,
    required this.child,
    this.isLoading = true,
    this.baseColor,
    this.highlightColor,
  });

  @override
  State<ShimmerLoading> createState() => _ShimmerLoadingState();
}

class _ShimmerLoadingState extends State<ShimmerLoading>
    with SingleTickerProviderStateMixin {
  /// Created lazily by [_syncTicker]: only the outermost pulse of a skeleton
  /// section owns a ticker (see [_syncTicker] for why).
  AnimationController? _controller;
  bool _nestedInPulse = false;
  bool _animationsEnabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A ShimmerPulse ancestor means an outer ShimmerLoading already sweeps
    // this subtree — every SkeletonBox below it can simply read that colour.
    _nestedInPulse =
        context.dependOnInheritedWidgetOfExactType<ShimmerPulse>() != null;
    _animationsEnabled = appAnimationsEnabled(context);
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant ShimmerLoading oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isLoading != widget.isLoading) _syncTicker();
  }

  /// Starts the pulse only when this node should own it, and stops it the
  /// moment it shouldn't. Three reasons to stay still:
  ///
  ///  * a parent pulse already drives the subtree (a 16-box skeleton used to
  ///    spin 16 separate infinite controllers for one visual effect);
  ///  * [ShimmerLoading.isLoading] is false (previously the controller kept
  ///    ticking forever behind the early return in [build]);
  ///  * the user asked the platform to reduce motion.
  void _syncTicker() {
    final shouldRun = widget.isLoading && !_nestedInPulse && _animationsEnabled;

    if (shouldRun) {
      final controller = _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1400),
      );
      if (!controller.isAnimating) controller.repeat(reverse: true);
    } else {
      _controller?.stop();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (!widget.isLoading || controller == null) {
      return widget.child;
    }

    final from = widget.baseColor ?? AppColors.surfaceMuted;
    final to = widget.highlightColor ?? AppColors.border;

    // Flat, monochrome loading pulse: the pulse colour itself sweeps across
    // the tile, so no gradient and no ShaderMask are needed.
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) => ShimmerPulse(
        color: Color.lerp(
          from,
          to,
          Curves.easeInOut.transform(controller.value),
        )!,
        child: child!,
      ),
      child: widget.child,
    );
  }
}

/// Shimmer Container Box
class ShimmerBox extends StatelessWidget {
  final double? width;
  final double? height;
  final double borderRadius;
  final Color? color;

  const ShimmerBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 8,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color ?? ShimmerPulse.of(context),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}
