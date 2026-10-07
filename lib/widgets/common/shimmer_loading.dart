import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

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

/// Luxury Shimmer effect container with sweeping gradient beam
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
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isLoading) {
      return widget.child;
    }

    final from = widget.baseColor ?? AppColors.surfaceMuted;
    final to = widget.highlightColor ?? AppColors.border;

    // Flat, monochrome loading pulse: the pulse colour itself sweeps across
    // the tile, so no gradient and no ShaderMask are needed.
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => ShimmerPulse(
        color: Color.lerp(
          from,
          to,
          Curves.easeInOut.transform(_controller.value),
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
