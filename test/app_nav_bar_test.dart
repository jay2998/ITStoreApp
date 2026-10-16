import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/navigation/app_nav_bar.dart';

const Size _size = Size(390, 844);

List<AppNavItem> _items({int wishlistBadge = 0, int bagBadge = 0}) =>
    <AppNavItem>[
      const AppNavItem(
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: 'Home',
      ),
      const AppNavItem(
        icon: Icons.storefront_outlined,
        activeIcon: Icons.storefront,
        label: 'Shop',
      ),
      AppNavItem(
        icon: Icons.favorite_border_rounded,
        activeIcon: Icons.favorite_rounded,
        label: 'Wishlist',
        badgeCount: wishlistBadge,
      ),
      AppNavItem(
        icon: Icons.shopping_bag_outlined,
        activeIcon: Icons.shopping_bag_rounded,
        label: 'Bag',
        badgeCount: bagBadge,
      ),
      const AppNavItem(
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        label: 'Profile',
      ),
    ];

/// Mounts the bar directly under a phone-sized [MediaQuery] so its geometry is
/// exactly what the constants describe (zero safe-area inset).
Future<void> _pumpBar(
  WidgetTester tester, {
  int currentIndex = 0,
  List<AppNavItem>? items,
  bool disableAnimations = false,
  ValueChanged<int>? onTap,
  bool interactive = false,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = _size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  int index = currentIndex;

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(size: _size, disableAnimations: disableAnimations),
        child: Scaffold(
          backgroundColor: Colors.white,
          body: const SizedBox.expand(),
          bottomNavigationBar: interactive
              ? StatefulBuilder(
                  builder: (context, setState) => AppNavBar(
                    currentIndex: index,
                    onTap: (i) {
                      onTap?.call(i);
                      setState(() => index = i);
                    },
                    items: items ?? _items(),
                  ),
                )
              : AppNavBar(
                  currentIndex: index,
                  onTap: onTap ?? (_) {},
                  items: items ?? _items(),
                ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

double _indicatorCenterX(WidgetTester tester) {
  final rect = tester.getRect(find.byKey(AppNavBar.indicatorKey));
  return (rect.left + rect.right) / 2;
}

void main() {
  testWidgets('floats a rounded pill inset from the edges', (tester) async {
    await _pumpBar(tester);

    final navRect = tester.getRect(find.byType(AppNavBar));

    // The bar spans the host width and reserves its own height, floating
    // margin and safe-area inset at the bottom.
    expect(navRect.width, _size.width);
    expect(navRect.bottom, _size.height);
    expect(navRect.height, AppNavBar.height + AppNavBar.margin);

    final context = tester.element(find.byType(AppNavBar));
    expect(AppNavBar.reservedHeight(context), navRect.height);
    expect(
      AppNavBar.contentPadding(context),
      greaterThan(AppNavBar.reservedHeight(context)),
    );

    // The pill top edge is where the reserved space starts.
    final indicator = tester.getRect(find.byKey(AppNavBar.indicatorKey));
    expect(indicator.top, greaterThan(navRect.top));
    expect(indicator.bottom, lessThan(navRect.top + AppNavBar.height));
    expect(indicator.left, greaterThanOrEqualTo(AppNavBar.margin));
    expect(indicator.right, lessThanOrEqualTo(_size.width - AppNavBar.margin));

    // Five real tap targets, all at least 48dp square.
    for (final label in ['Home', 'Shop', 'Wishlist', 'Bag', 'Profile']) {
      final slot = find.bySemanticsLabel(RegExp('^$label'));
      expect(slot, findsOneWidget, reason: '$label slot exists');
      final size = tester.getSize(slot);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }

    expect(tester.takeException(), isNull);
  });

  testWidgets('indicator parks on the selected slot and follows taps', (
    tester,
  ) async {
    int? tapped;
    await _pumpBar(tester, interactive: true, onTap: (i) => tapped = i);

    // Starts on Home (index 0).
    expect(
      _indicatorCenterX(tester),
      closeTo(AppNavBar.slotCenterX(_size.width, 0, 5), 1),
    );

    await tester.tap(find.bySemanticsLabel(RegExp('^Bag')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tapped, 3);
    expect(
      _indicatorCenterX(tester),
      closeTo(AppNavBar.slotCenterX(_size.width, 3, 5), 1),
    );

    // Tapping the already-selected tab is a no-op.
    tapped = null;
    await tester.tap(find.bySemanticsLabel(RegExp('^Bag')));
    await tester.pump();
    expect(tapped, isNull);

    expect(tester.takeException(), isNull);
  });

  testWidgets('count badges cap at 9+ and label their count', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpBar(tester, items: _items(wishlistBadge: 3, bagBadge: 12));

    expect(find.text('3'), findsOneWidget);
    expect(find.text('9+'), findsOneWidget);
    // The count is announced as part of the destination's label.
    expect(find.bySemanticsLabel(RegExp('^Wishlist, 3 items')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Bag, 12 items')), findsOneWidget);

    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('reduced motion snaps the indicator without animating', (
    tester,
  ) async {
    await _pumpBar(
      tester,
      currentIndex: 0,
      interactive: true,
      disableAnimations: true,
    );

    await tester.tap(find.bySemanticsLabel(RegExp('^Profile')));
    await tester.pump();

    // With animations disabled the implicit animations are zero-length, so the
    // indicator is already parked and nothing is left ticking.
    expect(
      _indicatorCenterX(tester),
      closeTo(AppNavBar.slotCenterX(_size.width, 4, 5), 1),
    );
    expect(tester.binding.hasScheduledFrame, isFalse);

    expect(tester.takeException(), isNull);
  });
}
