import 'package:flutter/material.dart';

/// Shared motion tokens. All durations sit inside the 150-300ms budget, except
/// [confirmation] which is a deliberate hold, not a transition.
class AppMotion {
  const AppMotion._();

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 300);
  static const Duration confirmation = Duration(milliseconds: 800);
}

/// True unless the platform (accessibility settings) asked to disable motion.
bool appAnimationsEnabled(BuildContext context) =>
    !MediaQuery.disableAnimationsOf(context);

/// [duration] normally, or zero when animations are disabled.
Duration appDuration(BuildContext context, Duration duration) =>
    appAnimationsEnabled(context) ? duration : Duration.zero;

/// Scale used for the "tap confirmed" bounce on small controls.
TweenSequence<double> appBounceTween() => TweenSequence<double>([
  TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 1.32), weight: 40),
  TweenSequenceItem(tween: Tween<double>(begin: 1.32, end: 0.94), weight: 30),
  TweenSequenceItem(tween: Tween<double>(begin: 0.94, end: 1.0), weight: 30),
]);

/// Shared-axis transitions for route pushes, collapsing to an instant change
/// when the user has disabled animations.
///
/// Flutter ships no shared-axis builder, so the axis behaviour is implemented
/// here: the incoming route fades in while sliding in, the outgoing one fades
/// out while sliding away. Dialog-style routes use the vertical axis.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }

    final bool isVertical = route.fullscreenDialog;
    final Offset enterFrom = isVertical
        ? const Offset(0, 0.12)
        : const Offset(0.12, 0);
    final Offset exitTo = isVertical
        ? const Offset(0, -0.12)
        : const Offset(-0.12, 0);

    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: enterFrom, end: Offset.zero).animate(
          curved,
        ),
        child: _SlideOutOnExit(
          animation: animation,
          offset: exitTo,
          child: child,
        ),
      ),
    );
  }
}

/// Slides/fades [child] out as [animation] reverses (0 while idle, 1 while the
/// route is fully pushed).
class _SlideOutOnExit extends StatelessWidget {
  final Animation<double> animation;
  final Offset offset;
  final Widget child;

  const _SlideOutOnExit({
    required this.animation,
    required this.offset,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        // Idle (animation == 1) shows the child untouched; while reversing,
        // drift it towards [offset] and fade it.
        final double t = 1 - animation.value;
        if (t <= 0) return child!;
        return Opacity(
          opacity: 1 - (t * 0.35),
          child: Transform.translate(
            offset: offset * (t * 0.6),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}