import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/curved_bottom_nav.dart';

/// Regression test for the bar outline: the notch used to be stitched into the
/// rounded corners with a `lineTo` that ran backwards past the corner, which
/// filled a small sliver of navy *outside* the corner arc (the "stray marks"
/// seen at the top corners of tabs 1 and 5). The bar is now painted as a rounded
/// rect with the notch cut out, so every column must start on the ideal
/// silhouette: circular 28dp top corners plus the notch cubics.
const double _kZoom = 6.0;
const double _kBoxHeight = 96.0; // capture box
const double _kBarHeight = 76.0; // CurvedBottomNav.barHeight + bottomPadding
const double _kBarTop = _kBoxHeight - _kBarHeight;
const double _kCorner = 28.0;
const double _kNotchHalfWidth = 34.0;
const double _kNotchDepth = 22.0;
const double _kCircleRadius = 26.0; // raised circle paints over the outline
const double _kSidePadding = 12.0;

List<CurvedNavItem> _items() => const <CurvedNavItem>[
  CurvedNavItem(
    icon: Icons.home_outlined,
    activeIcon: Icons.home_rounded,
    label: 'Home',
  ),
  CurvedNavItem(
    icon: Icons.storefront_outlined,
    activeIcon: Icons.storefront,
    label: 'Shop',
  ),
  CurvedNavItem(
    icon: Icons.favorite_border,
    activeIcon: Icons.favorite,
    label: 'Wishlist',
  ),
  CurvedNavItem(
    icon: Icons.shopping_bag_outlined,
    activeIcon: Icons.shopping_bag,
    label: 'Bag',
    badgeCount: 3,
  ),
  CurvedNavItem(
    icon: Icons.person_outline,
    activeIcon: Icons.person,
    label: 'Profile',
  ),
];

/// Mirrors `_CurvedBarPainter`'s rounded top corners (RRect => circular arcs).
double _cornerY(double x, double width) {
  if (x < _kCorner) {
    return _kCorner -
        math.sqrt(_kCorner * _kCorner - (_kCorner - x) * (_kCorner - x));
  }
  if (x > width - _kCorner) {
    final xx = width - x;
    return _kCorner -
        math.sqrt(_kCorner * _kCorner - (_kCorner - xx) * (_kCorner - xx));
  }
  return 0;
}

Offset _cubic(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
  final u = 1 - t;
  final a = u * u * u;
  final b = 3 * u * u * t;
  final c = 3 * u * t * t;
  final d = t * t * t;
  return Offset(
    a * p0.dx + b * p1.dx + c * p2.dx + d * p3.dx,
    a * p0.dy + b * p1.dy + c * p2.dy + d * p3.dy,
  );
}

/// Depth of the notch cut at column [x]; 0 outside the notch span.
double _notchY(double x, double centre) {
  final left = centre - _kNotchHalfWidth;
  final right = centre + _kNotchHalfWidth;
  if (x < left || x > right) return 0;

  const steps = 400;
  var best = 0.0;
  var bestDistance = double.infinity;
  for (var i = 0; i <= steps; i++) {
    final t = i / steps;
    final Offset point;
    if (x <= centre) {
      point = _cubic(
        Offset(left, 0),
        Offset(left + _kNotchHalfWidth * 0.42, 0),
        Offset(centre - _kNotchHalfWidth * 0.34, _kNotchDepth),
        Offset(centre, _kNotchDepth),
        t,
      );
    } else {
      point = _cubic(
        Offset(centre, _kNotchDepth),
        Offset(centre + _kNotchHalfWidth * 0.34, _kNotchDepth),
        Offset(right - _kNotchHalfWidth * 0.42, 0),
        Offset(right, 0),
        t,
      );
    }
    final distance = (point.dx - x).abs();
    if (distance < bestDistance) {
      bestDistance = distance;
      best = point.dy;
    }
  }
  return best;
}

double _idealTop(double x, double width, double centre) =>
    math.max(_cornerY(x, width), _notchY(x, centre));

/// Same placement rule as `_CurvedBarPainter`'s caller.
double _centreFor(int index, double width) {
  const count = 5;
  final slotWidth = (width - 2 * _kSidePadding) / count;
  final centre = _kSidePadding + slotWidth * (index + 0.5);
  return centre.clamp(
    _kSidePadding + _kCircleRadius,
    width - _kSidePadding - _kCircleRadius,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('nav bar outline stays on its path at every tab', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 200);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    for (var index = 0; index < _items().length; index++) {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            backgroundColor: Colors.white,
            body: Align(
              alignment: Alignment.bottomCenter,
              child: RepaintBoundary(
                key: key,
                child: SizedBox(
                  width: 390,
                  height: _kBoxHeight,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: CurvedBottomNav(
                      currentIndex: index,
                      onTap: (_) {},
                      items: _items(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final capture = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: _kZoom);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final bytes = data!.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        final size = Size(image.width.toDouble(), image.height.toDouble());
        image.dispose();
        return (bytes, size);
      });
      expect(capture, isNotNull, reason: 'tab ${index + 1} captured an image');
      final (bytes, size) = capture!;
      final widthPx = size.width.floor();
      final heightPx = size.height.floor();
      final logicalWidth = size.width / _kZoom;
      final centre = _centreFor(index, logicalWidth);

      var strayDepth = 0.0;
      var strayX = -1.0;
      var mismatch = 0.0;
      var mismatchX = -1.0;

      for (var px = 0; px < widthPx; px++) {
        // Columns the raised circle (and its badge) paint over are skipped:
        // navy below the outline there belongs to the bar under the circle.
        final logicalX = px / _kZoom;
        if ((logicalX - centre).abs() <= _kCircleRadius + 1) continue;

        var topRow = -1;
        for (var py = 0; py < heightPx; py++) {
          final i = (py * widthPx + px) * 4;
          final a = bytes[i + 3];
          if (a <= 128) continue;
          // Un-premultiply, then accept anything close to the bar navy.
          final r = bytes[i] * 255 ~/ a;
          final g = bytes[i + 1] * 255 ~/ a;
          final b = bytes[i + 2] * 255 ~/ a;
          final distance = math.sqrt(
            (r - 11) * (r - 11) + (g - 27) * (g - 27) + (b - 46) * (b - 46),
          );
          if (distance < 100) {
            topRow = py;
            break;
          }
        }
        if (topRow < 0) continue;

        final actual = topRow / _kZoom;
        // Sample the ideal silhouette across one column so steep corners keep
        // a sane tolerance, then allow 1dp for antialiasing / threshold bias.
        final near = <double>[
          for (final dx in [-1 / _kZoom, 0.0, 1 / _kZoom])
            _kBarTop + _idealTop((logicalX + dx).clamp(0, logicalWidth), logicalWidth, centre),
        ];
        final low = near.reduce(math.min) - 1.0;
        final high = near.reduce(math.max) + 1.0;

        if (actual < low) {
          final depth = low - actual;
          if (depth > strayDepth) {
            strayDepth = depth;
            strayX = logicalX;
          }
        }
        final error = actual > high
            ? actual - high
            : (actual < low ? low - actual : 0.0);
        if (error > mismatch) {
          mismatch = error;
          mismatchX = logicalX;
        }
      }

      expect(
        strayDepth,
        lessThanOrEqualTo(0.0),
        reason:
            'tab ${index + 1}: navy painted ${strayDepth.toStringAsFixed(2)}dp '
            'outside the outline at x=${strayX.toStringAsFixed(1)}',
      );
      expect(
        mismatch,
        lessThanOrEqualTo(1.0),
        reason:
            'tab ${index + 1}: outline drifts ${mismatch.toStringAsFixed(2)}dp '
            'at x=${mismatchX.toStringAsFixed(1)}',
      );

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
