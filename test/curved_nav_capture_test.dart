import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/checkout_provider.dart';
import 'package:e_commerce_app/providers/cms_provider.dart';
import 'package:e_commerce_app/providers/order_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/main_navigation_screen.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/navigation/app_nav_bar.dart';

import 'support/app_test_harness.dart';
import 'support/screenshot_harness.dart';

void main() {
  LiveTestWidgetsFlutterBinding.ensureInitialized();

  const labels = <String>['Home', 'Shop', 'Wishlist', 'Bag', 'Profile'];

  testWidgets('capture: floating nav bar on every tab', (tester) async {
    final handle = tester.ensureSemantics();

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await installFixtures();

    ScreenshotApp.applyPhoneViewport(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ScreenshotApp.wrap(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: MultiProvider(
            providers: _providers(),
            child: const MainNavigationScreen(),
          ),
        ),
      ),
    );
    await _settle(tester);

    final shots = ScreenshotWriter('curved_nav');
    await shots.capture(tester, 'nav_01_home');
    await _captureBarZoom(tester, shots, 'zoom_01_home');

    for (var i = 1; i < labels.length; i++) {
      await _tapTab(tester, labels[i]);
      await _settle(tester);

      // The sliding indicator parks on the selected slot centre (±1dp).
      final barWidth = tester.getRect(find.byType(AppNavBar)).width;
      final indicatorRect = tester.getRect(find.byKey(AppNavBar.indicatorKey));
      expect(
        (indicatorRect.left + indicatorRect.right) / 2,
        closeTo(AppNavBar.slotCenterX(barWidth, i, labels.length), 1),
        reason: 'indicator centre matches ${labels[i]} slot',
      );

      await shots.capture(tester, 'nav_0${i + 1}_${labels[i].toLowerCase()}');
      if (i == labels.length - 1) {
        // First and last tabs are where the pill meets its rounded corners, so
        // both get a magnified crop of the bar.
        await _captureBarZoom(
          tester,
          shots,
          'zoom_0${i + 1}_${labels[i].toLowerCase()}',
        );
      }
      expect(tester.takeException(), isNull, reason: '${labels[i]} render');
    }

    // Geometry: five slots across, each a real tap target.
    for (final label in labels) {
      final slot = find.descendant(
        of: find.byType(AppNavBar),
        matching: find.bySemanticsLabel(RegExp('^$label')),
      );
      expect(slot, findsOneWidget, reason: '$label slot exists');

      final size = tester.getSize(slot);
      expect(size.width, greaterThanOrEqualTo(48), reason: '$label width');
      expect(size.height, greaterThanOrEqualTo(48), reason: '$label height');
    }

    // Labels are single-line with ellipsis, so they cannot wrap or clip.
    for (final element in find.byType(Text).evaluate()) {
      final text = element.widget as Text;
      final data = text.data;
      if (data == null || !labels.contains(data)) continue;
      expect(text.maxLines, 1, reason: '$data must not wrap');
      expect(text.overflow, TextOverflow.ellipsis, reason: '$data ellipsis');
    }

    // The bar exposes its reserved height so scrollables can clear it.
    final context = tester.element(find.byType(AppNavBar));
    expect(
      AppNavBar.reservedHeight(context),
      greaterThan(AppNavBar.height),
      reason: 'reserved height includes the floating margin and safe area',
    );
    expect(
      AppNavBar.contentPadding(context),
      greaterThan(AppNavBar.reservedHeight(context)),
    );

    handle.dispose();
  });

  testWidgets('the selected tab shows exactly one filled icon', (tester) async {
    final handle = tester.ensureSemantics();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await installFixtures();

    ScreenshotApp.applyPhoneViewport(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ScreenshotApp.wrap(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: MultiProvider(
            providers: _providers(),
            child: const MainNavigationScreen(),
          ),
        ),
      ),
    );
    await _settle(tester);

    final nav = find.byType(AppNavBar);

    // At rest on Home: the filled icon is shown, the outlined one is not.
    expect(
      _navIcon(nav, Icons.home_rounded),
      findsOneWidget,
      reason: 'selected tab shows the filled icon',
    );
    expect(
      _navIcon(nav, Icons.home_outlined),
      findsNothing,
      reason: 'selected tab never shows the outlined icon too',
    );
    expect(_navIcon(nav, Icons.storefront_outlined), findsOneWidget);

    await _tapTab(tester, 'Shop');
    await _settle(tester);

    // Selection moved: Shop is filled, Home falls back to its outline.
    expect(_navIcon(nav, Icons.storefront), findsOneWidget);
    expect(_navIcon(nav, Icons.storefront_outlined), findsNothing);
    expect(_navIcon(nav, Icons.home_outlined), findsOneWidget);
    expect(_navIcon(nav, Icons.home_rounded), findsNothing);

    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('the bar hides on a drag down and returns on a drag up', (
    tester,
  ) async {
    expect(
      AppNavBar.enableScrollHide,
      isTrue,
      reason: 'set AppNavBar.enableScrollHide to false to switch this off',
    );

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await installFixtures();

    ScreenshotApp.applyPhoneViewport(tester);

    await tester.pumpWidget(
      ScreenshotApp.wrap(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: MultiProvider(
            providers: _providers(),
            child: const MainNavigationScreen(),
          ),
        ),
      ),
    );
    await _settle(tester);

    // Measure a node inside the bar: AppNavBar's own box does not include the
    // AnimatedSlide transform, so its rect would never move.
    double barTop() => tester.getRect(find.byKey(AppNavBar.indicatorKey)).top;
    final restingTop = barTop();

    // Drag the page up (content scrolls down): the bar slides out of the way.
    await _dragBy(tester, const Offset(195, 450), const Offset(0, -600));
    await _pumpFrames(tester);
    final hiddenTop = barTop();
    expect(
      hiddenTop,
      greaterThan(restingTop),
      reason: 'a downward drag hides the floating bar',
    );

    // Drag back down: the bar comes back exactly where it started.
    await _dragBy(tester, const Offset(195, 450), const Offset(0, 600));
    await _pumpFrames(tester);
    expect(barTop(), closeTo(restingTop, 1));

    // Tapping a tab while the bar is out never happens - it is off screen -
    // so switching tabs from the restored state must leave it restored.
    await _tapTab(tester, 'Shop');
    expect(barTop(), closeTo(restingTop, 1));

    expect(tester.takeException(), isNull);
  });

  testWidgets('nav bar fits 360, 390 and 600 widths without overflow', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await installFixtures();

    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    for (final width in [360.0, 390.0, 600.0]) {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: MultiProvider(
            providers: _providers(),
            child: Center(
              child: SizedBox(
                width: width,
                child: const MainNavigationScreen(),
              ),
            ),
          ),
        ),
      );
      await _settle(tester);

      final bar = tester.getRect(find.byType(AppNavBar));
      expect(bar.width, width, reason: 'bar spans $width');

      // The indicator stays inside the bar at both ends.
      for (final tabIndex in [0, 4]) {
        await _tapTab(tester, labels[tabIndex]);
        await _settle(tester);

        final barRect = tester.getRect(find.byType(AppNavBar));
        final indRect = tester.getRect(find.byKey(AppNavBar.indicatorKey));
        expect(indRect.left, greaterThanOrEqualTo(barRect.left));
        expect(indRect.right, lessThanOrEqualTo(barRect.right));
      }

      expect(tester.takeException(), isNull, reason: 'no overflow at $width');
    }

    handle.dispose();
  });
}

List<SingleChildWidget> _providers() => <SingleChildWidget>[
  ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
  ChangeNotifierProvider<ProductProvider>(create: (_) => ProductProvider()),
  ChangeNotifierProvider<CartProvider>(create: (_) => CartProvider()),
  ChangeNotifierProvider<WishlistProvider>(create: (_) => WishlistProvider()),
  ChangeNotifierProvider<CheckoutProvider>(create: (_) => CheckoutProvider()),
  ChangeNotifierProvider<OrderProvider>(create: (_) => OrderProvider()),
  ChangeNotifierProvider<CmsProvider>(create: (_) => CmsProvider()),
];

/// Pumps until the tree is genuinely quiescent - no frame scheduled and no
/// running ticker - then returns.
///
/// A plain [WidgetTester.pumpAndSettle] never returns while a skeleton is
/// shimmering or an image is still fading in, so the wait is capped: enough
/// for the 300ms indicator slide and any one-shot reveal, but guaranteed to
/// end.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (!tester.binding.hasScheduledFrame &&
        tester.binding.transientCallbackCount == 0) {
      return;
    }
  }
}

/// A real finger-style drag in small steps, so the scrollable reports drag
/// details on every update (a ballistic `fling` never does).
Future<void> _dragBy(
  WidgetTester tester,
  Offset from,
  Offset delta, {
  int steps = 12,
}) async {
  final gesture = await tester.startGesture(from);
  final step = delta / steps.toDouble();
  for (var i = 0; i < steps; i++) {
    await gesture.moveBy(step);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
}

/// Pumps a fixed number of frames: enough for the 220ms bar slide without
/// waiting on the shimmer ticks a settling screen keeps scheduling.
Future<void> _pumpFrames(WidgetTester tester, {int frames = 14}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byType(AppNavBar),
    matching: find.bySemanticsLabel(RegExp('^$label')),
  );
  await tester.ensureVisible(tab);
  await tester.pump(const Duration(milliseconds: 120));
  await tester.tap(tab);
  await tester.pump(const Duration(milliseconds: 400));
  await _settle(tester);
}

Finder _navIcon(Finder nav, IconData icon) =>
    find.descendant(of: nav, matching: find.byIcon(icon));

/// Magnified crop of the bar: both rounded corners, the sliding indicator and
/// the badges, so hairlines and the pill edge are visible at full size.
Future<void> _captureBarZoom(
  WidgetTester tester,
  ScreenshotWriter shots,
  String name,
) async {
  final navRect = tester.getRect(find.byType(AppNavBar));
  final boundary = tester.getRect(find.byKey(ScreenshotApp.captureKey));
  await shots.captureZoom(
    tester,
    name,
    region: navRect.inflate(10).intersect(boundary),
    zoom: 6.0,
  );
}
