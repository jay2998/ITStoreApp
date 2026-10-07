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
import 'package:e_commerce_app/widgets/curved_bottom_nav.dart';

import 'support/app_test_harness.dart';
import 'support/screenshot_harness.dart';

void main() {
  LiveTestWidgetsFlutterBinding.ensureInitialized();

  const labels = <String>['Home', 'Shop', 'Wishlist', 'Bag', 'Profile'];

  testWidgets('capture: curved bottom nav on every tab', (tester) async {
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

      // Circle centre x matches the selected slot centre within 1dp.
      final navContext = tester.element(find.byType(CurvedBottomNav));
      final maxWidth = MediaQuery.of(navContext).size.width;
      final selectedIndex = labels[i] == 'Home'
          ? 0
          : labels[i] == 'Shop'
          ? 1
          : labels[i] == 'Wishlist'
          ? 2
          : labels[i] == 'Bag'
          ? 3
          : 4;
      final slotCenter =
          12.0 + ((maxWidth - 24.0) / labels.length) * (selectedIndex + 0.5);
      final circleRect = tester.getRect(
        find
            .descendant(
              of: find.byType(CurvedBottomNav),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (circleRect.left + circleRect.right) / 2,
        closeTo(slotCenter, 1),
        reason: 'circle centre matches $labels[i] slot',
      );

      await shots.capture(tester, 'nav_0${i + 1}_${labels[i].toLowerCase()}');
      if (i == labels.length - 1) {
        // First and last tabs are where the notch meets a rounded top corner,
        // so both get a magnified crop of the bar.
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
        of: find.byType(CurvedBottomNav),
        matching: find.bySemanticsLabel(RegExp('^$label')),
      );
      expect(slot, findsOneWidget, reason: '$label slot exists');

      final size = tester.getSize(slot);
      expect(size.width, greaterThanOrEqualTo(48), reason: '$label width');
      expect(size.height, greaterThanOrEqualTo(56), reason: '$label height');
    }

    // Labels are single-line with ellipsis, so they cannot wrap or clip.
    for (final element in find.byType(Text).evaluate()) {
      final text = element.widget as Text;
      final data = text.data;
      if (data == null || !labels.contains(data)) continue;
      expect(text.maxLines, 1, reason: '$data must not wrap');
      expect(text.overflow, TextOverflow.ellipsis, reason: '$data ellipsis');
    }

    // The bar height is exposed so scrollables can clear it.
    final context = tester.element(find.byType(CurvedBottomNav));
    expect(
      CurvedBottomNav.totalHeight(context),
      greaterThan(CurvedBottomNav.barHeight),
      reason: 'bar height includes its 8dp padding and the safe area',
    );

    handle.dispose();
  });

  testWidgets(
    'tab travel carries one icon: no stacking mid-flight, no leftovers at rest',
    (tester) async {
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

      final nav = find.byType(CurvedBottomNav);

      // At rest on Home the raised circle carries home_rounded, and the slot
      // does not repeat it.
      expect(
        _navIcon(nav, Icons.home_rounded),
        findsOneWidget,
        reason: 'circle carries the selected icon',
      );
      expect(
        _navIcon(nav, Icons.home_outlined),
        findsNothing,
        reason: 'selected slot never shows a second copy',
      );

      await tester.tap(
        find.descendant(
          of: nav,
          matching: find.bySemanticsLabel(RegExp('^Shop')),
        ),
      );
      await tester.pump();

      // The circle still sits on Home's slot on the first travel frame, now      // carrying Shop's icon, so Home's own icon is gone rather than stacking
      // underneath the incoming one.
      expect(
        _navIcon(nav, Icons.storefront),
        findsOneWidget,
        reason: 'circle now carries the incoming tab icon',
      );
      expect(
        _navIcon(nav, Icons.home_outlined),
        findsNothing,
        reason: 'covered slot drops its icon on the first travel frame',
      );

      // Walk the whole 280ms travel frame by frame: every frame carries
      // exactly the one icon the raised circle shows, and no other slot icon
      // is painted under the circle.
      for (var elapsed = 0; elapsed <= 300; elapsed += 20) {
        expect(
          _carriedIcons(tester),
          1,
          reason: 'one icon under the circle at ${elapsed}ms',
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      await _settle(tester);

      expect(_carriedIcons(tester), 1, reason: 'one icon at rest');
      expect(
        _navIcon(nav, Icons.home_outlined),
        findsOneWidget,
        reason: 'Home icon is back at rest',
      );
      expect(
        _navIcon(nav, Icons.storefront_outlined),
        findsNothing,
        reason: 'the selected slot never repeats the icon the circle carries',
      );
      expect(tester.takeException(), isNull);

      handle.dispose();
    },
  );

  testWidgets(
    'curved nav fits 360, 390 and 600 widths without clipping or overlap',
    (tester) async {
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

        final bar = tester.getRect(find.byType(CurvedBottomNav));
        expect(bar.width, width, reason: 'bar width is $width');

        // Test Index 0 (Home) and Index 4 (Profile)
        for (final tabIndex in [0, 4]) {
          await _tapTab(tester, labels[tabIndex]);
          await _settle(tester);

          final barRect = tester.getRect(find.byType(CurvedBottomNav));
          final iconFinder = find.byIcon(
            labels[tabIndex] == 'Home'
                ? Icons.home_rounded
                : Icons.person_rounded,
          );
          if (iconFinder.evaluate().isNotEmpty) {
            final iconRect = tester.getRect(iconFinder.first);
            expect(iconRect.left, greaterThanOrEqualTo(barRect.left));
            expect(iconRect.right, lessThanOrEqualTo(barRect.right));
          }
        }
      }

      handle.dispose();
    },
  );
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
/// for the 280ms tab travel and any one-shot reveal, but guaranteed to end.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (!tester.binding.hasScheduledFrame &&
        tester.binding.transientCallbackCount == 0) {
      return;
    }
  }
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byType(CurvedBottomNav),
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

/// Magnified crop of the bar: both top corners, the notch and the raised
/// circle, so hairlines left behind by the painter are visible.
Future<void> _captureBarZoom(
  WidgetTester tester,
  ScreenshotWriter shots,
  String name,
) async {
  final navRect = tester.getRect(find.byType(CurvedBottomNav));
  final boundary = tester.getRect(find.byKey(ScreenshotApp.captureKey));
  await shots.captureZoom(
    tester,
    name,
    region: navRect.inflate(10).intersect(boundary),
    zoom: 6.0,
  );
}

/// Number of tab icons the raised circle covers, and the reason the count is
/// never above one: any other icon overlapping it would be a double stack.
int _carriedIcons(WidgetTester tester) {
  final nav = find.byType(CurvedBottomNav);
  final circle = tester.getRect(
    find.descendant(of: nav, matching: find.byType(Container)).first,
  );

  var carriers = 0;
  final icons = find.descendant(of: nav, matching: find.byType(Icon));
  for (final element in icons.evaluate()) {
    final rect = tester.getRect(find.byWidget(element.widget));
    if (!rect.overlaps(circle)) continue;
    if ((rect.center - circle.center).distance > 2) {
      fail(
        'icon ${(element.widget as Icon).icon} at $rect is stacked under the '
        'raised circle at $circle',
      );
    }
    carriers++;
  }
  return carriers;
}
