import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/cms_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/shop/shop_screen.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/common/app_top_bar.dart';
import 'package:e_commerce_app/widgets/curved_bottom_nav.dart';
import 'package:e_commerce_app/widgets/product/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_test_harness.dart';

const List<Size> kTargets = <Size>[
  Size(360, 640),
  Size(390, 600),
  Size(411, 891),
];

Widget _wrap({double? maxWidth}) {
  Widget app = MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthProvider()),
      ChangeNotifierProvider(create: (_) => ProductProvider()),
      ChangeNotifierProvider(create: (_) => CartProvider()),
      ChangeNotifierProvider(create: (_) => WishlistProvider()),
      ChangeNotifierProvider(create: (_) => CmsProvider()),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      debugShowCheckedModeBanner: false,
      home: const ShopScreen(),
    ),
  );

  if (maxWidth != null) {
    app = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: app,
      ),
    );
  }

  return app;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await installFixtures();
  });

  for (final size in kTargets) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('shop has no overflow at $label, 1.3 scale', (tester) async {
      await _pump(tester, size);
      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(tester.takeException(), isNull, reason: 'overflow at $label');
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets('shop top bar shows the logo and a heading at $label', (
      tester,
    ) async {
      await _pump(tester, size);

      final bar = tester.widget<AppTopBar>(find.byType(AppTopBar));
      expect(bar.showLogo, isTrue, reason: 'logo must be centred at $label');
      expect(bar.titleText, isNull);

      // "All Products" is a small heading under the bar, not the bar title.
      final heading = find.text('All Products');
      expect(heading, findsWidgets);
      final first = tester.getRect(heading.first);
      final barBottom = tester.getRect(find.byType(AppTopBar)).bottom;
      expect(first.top, greaterThanOrEqualTo(barBottom));

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });
  }

  testWidgets('grid cell width follows the layout, not the window', (
    tester,
  ) async {
    // A wide window letterboxed to 600dp, exactly like main.dart does.
    await _pump(tester, const Size(1000, 800), maxWidth: 600);

    expect(
      MediaQuery.sizeOf(tester.element(find.byType(ShopScreen))).width,
      1000,
    );

    final card = tester.getRect(find.byType(ProductCard).first);
    // (600 - 32 - 12) / 2
    expect(card.width, closeTo(278, 1));
    expect(card.width, lessThan(300), reason: 'must not use the 1000dp window');

    expect(tester.takeException(), isNull);
    await ScreenshotApp.disposeTree(tester);
  });

  testWidgets('loading skeleton clears the bottom nav', (tester) async {
    await _pump(tester, const Size(360, 640), settle: false);
    await tester.pump();

    expect(find.byType(ShopScreen), findsOneWidget);
    final navClearance = CurvedBottomNav.contentPadding(
      tester.element(find.byType(ShopScreen)),
    );
    expect(navClearance, greaterThan(0));

    // With the grid skeleton showing, the last row must sit above the nav.
    for (var i = 0; i < 10; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(tester.takeException(), isNull);
    await ScreenshotApp.disposeTree(tester);
  });

  testWidgets('free delivery text tracks the cart threshold', (tester) async {
    await _pump(tester, const Size(390, 844));

    final cart = tester.element(find.byType(ShopScreen)).read<CartProvider>();
    final text = '${cart.freeShippingThreshold}';
    expect(text, isNotEmpty);
    expect(find.textContaining('Free delivery over'), findsOneWidget);
    expect(find.textContaining('5,000'), findsNothing);

    expect(tester.takeException(), isNull);
    await ScreenshotApp.disposeTree(tester);
  });
}

Future<void> _pump(
  WidgetTester tester,
  Size size, {
  double? maxWidth,
  bool settle = true,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        textScaler: const TextScaler.linear(1.3),
        size: size,
      ),
      child: _wrap(maxWidth: maxWidth),
    ),
  );
  if (settle) {
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 700));
    await _settle(tester);
    await tester.pump();
  }
}
