import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../theme/app_motion.dart';

/// One destination in [CurvedBottomNav].
class CurvedNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  /// Optional count bubble drawn at the icon's top-right. Capped at "99+".
  final int badgeCount;

  const CurvedNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
  });
}

/// Custom curved bottom navigation.
///
/// A flat navy bar (#0B1B2E) with rounded top corners (radius 28) and a smooth
/// concave notch CUT out, with a raised primary-blue circle (#0A7BC4) sitting
/// in the notch. Measured using LayoutBuilder constraints.maxWidth.
class CurvedBottomNav extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<CurvedNavItem> items;

  /// Bar fill. Defaults to flat navy (#0B1B2E).
  final Color barColor;

  /// Raised active circle color. Defaults to primary blue (#0A7BC4).
  final Color activeCircleColor;

  const CurvedBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.barColor = AppColors.navy,
    this.activeCircleColor = AppColors.primary,
  });

  /// Bar height excluding the device safe area.
  static const double barHeight = 68.0;

  /// Extra bottom padding inside the bar.
  static const double bottomPadding = 8.0;

  /// Total height the bar occupies, safe area included.
  static double totalHeight(BuildContext context) =>
      barHeight + bottomPadding + MediaQuery.paddingOf(context).bottom;

  /// Padding a scrollable needs so its last item clears the bar.
  static double contentPadding(BuildContext context) =>
      totalHeight(context) + 8.0;

  @override
  State<CurvedBottomNav> createState() => _CurvedBottomNavState();
}

class _CurvedBottomNavState extends State<CurvedBottomNav>
    with SingleTickerProviderStateMixin {
  static const double _sidePadding = 12.0;
  static const double _notchHalfWidth = 34.0;
  static const double _notchDepth = 22.0;
  static const double _raisedCircleRadius = 26.0; // 52dp diameter
  static const double _raise = 6.0; // centre is 6dp above bar top

  /// Half the 24dp icon plus its clearance: while the travelling circle is
  /// within this distance of a slot centre the circle itself covers the slot.
  static const double _iconHalfWidth = 14.0;

  /// Distance over which a covered slot icon fades back in once the circle
  /// has moved clear of it.
  static const double _iconFade = 10.0;

  late final AnimationController _travel;

  double _fromX = 0;
  double _toX = 0;
  bool _ready = false;
  double _lastMaxWidth = 0;

  @override
  void initState() {
    super.initState();
    _travel = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
  }

  @override
  void dispose() {
    _travel.dispose();
    super.dispose();
  }

  double _centreFor(int index, double maxWidth) {
    final availableWidth = maxWidth - (2 * _sidePadding);
    final slotWidth = availableWidth / widget.items.length;
    return _sidePadding + slotWidth * (index + 0.5);
  }

  double _clampCentre(double centre, double maxWidth) {
    final minX = _sidePadding + _raisedCircleRadius;
    final maxX = maxWidth - _sidePadding - _raisedCircleRadius;
    return centre.clamp(minX, maxX);
  }

  void _updatePositions(double maxWidth) {
    final target = _centreFor(widget.currentIndex, maxWidth);
    final clampedTarget = _clampCentre(target, maxWidth);
    if (!_ready || _lastMaxWidth != maxWidth) {
      _fromX = clampedTarget;
      _toX = clampedTarget;
      _travel.value = 1.0;
      _ready = true;
      _lastMaxWidth = maxWidth;
    } else if (_toX != clampedTarget) {
      _fromX = _currentCentre();
      _toX = clampedTarget;
      if (appAnimationsEnabled(context)) {
        _travel.forward(from: 0);
      } else {
        _travel.value = 1.0;
      }
    }
  }

  double _currentCentre() {
    final t = Curves.easeOutCubic.transform(_travel.value);
    return lerpDouble(_fromX, _toX, t)!;
  }

  /// How much of [index]'s slot icon may show while the circle is at [centreX].
  ///
  /// The circle carries the selected icon, so its own slot never shows a
  /// second copy, and every other slot drops its icon while the circle still
  /// sits over it. That keeps one icon visible under the circle at any point
  /// of the travel instead of stacking the outgoing and incoming icons.
  double _slotIconOpacity(int index, double centreX) {
    if (index == widget.currentIndex) return 0;

    // At rest the circle is parked on the selected slot, clear of every other
    // one, so nothing needs hiding however narrow the bar is.
    if (!_travel.isAnimating && _travel.value >= 1.0) return 1;

    final slotCentre = _clampCentre(
      _centreFor(index, _lastMaxWidth),
      _lastMaxWidth,
    );
    final gap = (slotCentre - centreX).abs() - _raisedCircleRadius;
    if (gap <= _iconHalfWidth) return 0;
    if (gap >= _iconHalfWidth + _iconFade) return 1;
    return (gap - _iconHalfWidth) / _iconFade;
  }

  void _handleTap(int index) {
    if (index == widget.currentIndex) return;
    HapticFeedback.selectionClick();
    widget.onTap(index);
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final height =
        CurvedBottomNav.barHeight + CurvedBottomNav.bottomPadding + safeBottom;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        _updatePositions(maxWidth);

        return AnimatedBuilder(
          animation: _travel,
          builder: (context, _) {
            final centre = _currentCentre();
            final clampedCentre = _clampCentre(centre, maxWidth);

            return SizedBox(
              height: height,
              width: maxWidth,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  // Bar + notch CUT.
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _CurvedBarPainter(
                        notchCentre: clampedCentre,
                        barColor: widget.barColor,
                        notchHalfWidth: _notchHalfWidth,
                        notchDepth: _notchDepth,
                      ),
                    ),
                  ),

                  // Raised selected circle (52dp, flat primary blue, centre 6dp above bar top).
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: CurvedBottomNav.barHeight,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: clampedCentre - _raisedCircleRadius,
                          top: -_raise,
                          child: Container(
                            width: _raisedCircleRadius * 2,
                            height: _raisedCircleRadius * 2,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: widget.activeCircleColor,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              widget.items[widget.currentIndex].activeIcon,
                              size: 24,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        // Badge on selected tab at circle's top-right edge (outside circle, white with navy text and 2dp navy border).
                        if (widget.items[widget.currentIndex].badgeCount > 0)
                          Positioned(
                            left: clampedCentre - _raisedCircleRadius,
                            top: -_raise,
                            child: SizedBox(
                              width: _raisedCircleRadius * 2,
                              height: _raisedCircleRadius * 2,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Positioned(
                                    top: 2,
                                    right: 2,
                                    child: _SelectedBadge(
                                      count: widget
                                          .items[widget.currentIndex]
                                          .badgeCount,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Slots / icons / labels row.
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _sidePadding,
                      ),
                      child: Row(
                        children: [
                          for (var i = 0; i < widget.items.length; i++)
                            Expanded(
                              child: _buildSlot(context, i, clampedCentre),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSlot(BuildContext context, int index, double circleCentreX) {
    final item = widget.items[index];
    final isSelected = index == widget.currentIndex;
    final iconOpacity = _slotIconOpacity(index, circleCentreX);

    final icon = Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Icon(item.icon, size: 24, color: Colors.white70),
        if (item.badgeCount > 0)
          Positioned(
            top: -6,
            right: -12,
            child: _UnselectedBadge(count: item.badgeCount),
          ),
      ],
    );

    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${item.label}, ${item.badgeCount} items, tab ${index + 1} of ${widget.items.length}${isSelected ? ', selected' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _handleTap(index),
        child: SizedBox(
          width: double.infinity,
          height: CurvedBottomNav.barHeight,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              // Fully covered icons leave the tree so only the icon the circle
              // carries is ever painted; partially clear ones cross-fade back.
              if (iconOpacity <= 0)
                const SizedBox(height: 24)
              else if (iconOpacity >= 1)
                icon
              else
                Opacity(opacity: iconOpacity, child: icon),
              const SizedBox(height: 4),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.1,
                  color: isSelected ? Colors.white : Colors.white70,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Unselected tab badge (16dp circle at icon top-right).
class _UnselectedBadge extends StatelessWidget {
  final int count;

  const _UnselectedBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    final label = count > 99 ? '99+' : '$count';
    final isWide = label.length > 2;

    return Container(
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      padding: EdgeInsets.symmetric(horizontal: isWide ? 3 : 0),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: const TextStyle(
          color: AppColors.navy,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}

/// Selected tab badge at circle's top-right edge (outside circle, white with navy text and 2dp navy border).
class _SelectedBadge extends StatelessWidget {
  final int count;

  const _SelectedBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    final label = count > 99 ? '99+' : '$count';
    final isWide = label.length > 2;

    return Container(
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      padding: EdgeInsets.symmetric(horizontal: isWide ? 3 : 0),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.navy, width: 2),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: const TextStyle(
          color: AppColors.navy,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}

/// Paints the bar path with a smooth concave notch CUT out, without any white blob above the bar.
class _CurvedBarPainter extends CustomPainter {
  final double notchCentre;
  final Color barColor;
  final double notchHalfWidth;
  final double notchDepth;

  const _CurvedBarPainter({
    required this.notchCentre,
    required this.barColor,
    required this.notchHalfWidth,
    required this.notchDepth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const corner = 28.0;

    final left = notchCentre - notchHalfWidth;
    final right = notchCentre + notchHalfWidth;

    final barPath = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(0, 0, w, h),
          topLeft: const Radius.circular(corner),
          topRight: const Radius.circular(corner),
        ),
      );

    final notchPath = Path()
      ..moveTo(left, -10)
      ..lineTo(left, 0)
      ..cubicTo(
        left + notchHalfWidth * 0.42,
        0,
        notchCentre - notchHalfWidth * 0.34,
        notchDepth,
        notchCentre,
        notchDepth,
      )
      ..cubicTo(
        notchCentre + notchHalfWidth * 0.34,
        notchDepth,
        right - notchHalfWidth * 0.42,
        0,
        right,
        0,
      )
      ..lineTo(right, -10)
      ..close();

    final path = Path.combine(PathOperation.difference, barPath, notchPath);

    canvas.drawPath(path, Paint()..color = barColor);
  }

  @override
  bool shouldRepaint(covariant _CurvedBarPainter oldDelegate) =>
      oldDelegate.notchCentre != notchCentre ||
      oldDelegate.barColor != barColor;
}
