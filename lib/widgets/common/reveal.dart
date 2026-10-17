import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';

/// Entrance animation used to stagger sections as a page loads.
///
/// Slides up while fading in. Honours `MediaQuery.disableAnimations`, in which
/// case the child is shown immediately with no motion and no timers.
class Reveal extends StatefulWidget {
  final Widget child;

  /// Stagger offset before this section starts animating.
  final Duration delay;

  /// How long the section takes to arrive.
  final Duration duration;

  /// Vertical travel in logical pixels.
  final double offsetY;

  /// Optional scale-in from this value (1 = no scaling).
  final double scaleFrom;

  const Reveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = AppMotion.slow,
    this.offsetY = 18,
    this.scaleFrom = 1,
  });

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _timer;
  bool _showImmediately = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);

    if (widget.delay == Duration.zero) {
      _start();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _start();
      });
    }
  }

  void _start() {
    if (!appAnimationsEnabled(context)) {
      _showImmediately = true;
      _controller.value = 1;
      return;
    }
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Re-check if the accessibility setting is toggled while mounted.
    if (!appAnimationsEnabled(context) && _controller.value < 1) {
      _showImmediately = true;
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showImmediately) return widget.child;

    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    Widget result = FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset(0, widget.offsetY),
          end: Offset.zero,
        ).animate(curved),
        child: widget.child,
      ),
    );

    if (widget.scaleFrom != 1) {
      result = ScaleTransition(
        scale: Tween<double>(begin: widget.scaleFrom, end: 1).animate(curved),
        child: result,
      );
    }

    return result;
  }
}
