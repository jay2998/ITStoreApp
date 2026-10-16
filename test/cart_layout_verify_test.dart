import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/cart/cart_screen.dart';
import 'package:e_commerce_app/theme/app_spacing.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/cart/cart_item_tile.dart';
import 'package:e_commerce_app/widgets/navigation/app_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_test_harness.dart';

Future<void> _settle(WidgetTester tester, {int rounds = 16}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Rect _rect(WidgetTester tester, Finder f) {
  final box = tester.renderObject<RenderBox>(f.first);
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Width the text wants when nothing constrains it, at the tested 1.3 scale.
double _intrinsicWidth(Text text) {
  final painter = TextPainter(
    text: TextSpan(text: text.data, style: text.style),
    maxLines: text.maxLines,
    textDirection: TextDirection.ltr,
    textScaler: const TextScaler.linear(1.3),
  )..layout();
  return painter.width;
}

/// Mirrors MainNavigationScreen: the cart sits in a Scaffold body with
/// extendBody, under a bottom nav that floats over that body.
Widget _host() => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => AuthProvider()),
    ChangeNotifierProvider(create: (_) => ProductProvider()),
    ChangeNotifierProvider(create: (_) => CartProvider()),
    ChangeNotifierProvider(create: (_) => WishlistProvider()),
  ],
  child: MaterialApp(
    theme: AppTheme.light,
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      extendBody: true,
      body: CartScreen(onNavigateToShop: () {}, onNavigateTab: (_) {}),
      bottomNavigationBar: AppNavBar(
        currentIndex: 3,
        onTap: (_) {},
        items: const [
          AppNavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: 'Home',
          ),
          AppNavItem(
            icon: Icons.storefront_outlined,
            activeIcon: Icons.storefront,
            label: 'Shop',
          ),
          AppNavItem(
            icon: Icons.favorite_border_rounded,
            activeIcon: Icons.favorite_rounded,
            label: 'Wishlist',
          ),
          AppNavItem(
            icon: Icons.shopping_bag_outlined,
            activeIcon: Icons.shopping_bag_rounded,
            label: 'Bag',
          ),
          AppNavItem(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Profile',
          ),
        ],
      ),
    ),
  ),
);

Finder _checkoutBar() => find.byWidgetPredicate(
  (w) =>
      w is Container &&
      w.decoration is BoxDecoration &&
      ((w.decoration! as BoxDecoration).boxShadow?.isNotEmpty ?? false),
);

Finder _summaryCard() =>
    find.ancestor(of: find.text('Delivery'), matching: find.byType(Container));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await installFixtures();
  });

  for (final size in <Size>[
    const Size(360, 640),
    const Size(390, 600),
    const Size(411, 891),
  ]) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('cart bottom geometry is single-padded at $label', (
      tester,
    ) async {
      await _pump(tester, size);

      final navRect = _rect(tester, find.byType(AppNavBar).first);
      final barRect = _rect(tester, _checkoutBar());
      final viewportFinder = find.byType(Scrollable).first;
      final viewport = _rect(tester, viewportFinder);

      // Jump to the very end of the scroll extent.
      tester
          .state<ScrollableState>(viewportFinder)
          .position
          .jumpTo(
            tester
                .state<ScrollableState>(viewportFinder)
                .position
                .maxScrollExtent,
          );
      await _settle(tester, rounds: 8);

      final summary = _rect(tester, _summaryCard().first);

      // The summary and promo cards are real slivers, reachable at the end.
      expect(find.text('Subtotal'), findsOneWidget);
      expect(find.text('Delivery'), findsOneWidget);
      expect(find.text('Promo code'), findsOneWidget);

      // The lift on the sticky bar already removes the nav from the viewport,
      // so the sliver padding contributes exactly the 16dp breathing room.
      expect(
        viewport.bottom - summary.bottom,
        closeTo(AppSpacing.base, 1.0),
        reason: 'only $label:breathing-room should remain under the summary',
      );

      // The scroll viewport ends flush with the sticky bar.
      expect(barRect.top - viewport.bottom, closeTo(0, 1.0));

      // The totals bar floats above the nav with a small deliberate gap
      // rather than touching it, and the Checkout button is never covered.
      expect(navRect.top - barRect.bottom, closeTo(10, 1.0));
      expect(
        navRect.top - barRect.bottom,
        greaterThanOrEqualTo(8),
        reason: 'gap must stay in the 8-12dp band',
      );
      expect(
        _rect(tester, find.text('Checkout')).bottom,
        lessThanOrEqualTo(navRect.top),
      );

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets('cart list is a virtualised sliver list at $label', (
      tester,
    ) async {
      await _pump(tester, size);

      // One scroll view, with a real sliver list doing the item work.
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(Column), findsWidgets);
      expect(find.byType(CustomScrollView), findsOneWidget);
      expect(find.byType(SliverList), findsWidgets);
      expect(find.byType(CartItemTile), findsWidgets);

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets('summary card shows subtotal and delivery only at $label', (
      tester,
    ) async {
      await _pump(tester, size);

      final cart = tester.element(find.byType(CartScreen)).read<CartProvider>();
      if (cart.discount > 0) {
        await tester.enterText(find.byType(TextField), 'SAVE10');
        await tester.tap(find.text('Apply'));
        await _settle(tester);
      }

      // Estimated total is only in the sticky bar.
      expect(find.text('Estimated total'), findsOneWidget);
      expect(find.text('Discount'), findsNothing);

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets(
      'item row is compact with the stepper beside the total at $label',
      (tester) async {
        await _pump(tester, size);

        final tiles = find.byType(CartItemTile);
        expect(tiles, findsWidgets);
        final tile = _rect(tester, tiles.first);

        final name = _rect(tester, find.text('Samsung Galaxy S24 Ultra').first);
        final stepper = _rect(
          tester,
          find.byTooltip('Decrease quantity').first,
        );
        final total = _rect(tester, find.text('Rs. 189,999').last);

        // Image on the left, everything else to its right.
        expect(name.left, greaterThan(tile.left + 88));

        // The stepper row sits under the name, not below the card: it is inside
        // the tile and its right edge stops short of the delete button.
        expect(stepper.top, greaterThanOrEqualTo(name.bottom));
        expect(stepper.bottom, lessThanOrEqualTo(tile.bottom));
        expect(stepper.right, lessThan(total.left));
        expect(total.bottom, lessThanOrEqualTo(tile.bottom));

        // The line total must not be clipped by its own box. A RichText box is
        // already trimmed to fit, so compare against the unconstrained width.
        final lineTotal = find.text('Rs. 189,999').last;
        final intrinsic = _intrinsicWidth(tester.widget<Text>(lineTotal));
        expect(
          intrinsic,
          lessThanOrEqualTo(_rect(tester, lineTotal).width + 0.5),
          reason: 'line total ellipsised at $label',
        );

        expect(tester.takeException(), isNull);
        await ScreenshotApp.disposeTree(tester);
      },
    );
  }
}

Future<void> _pump(WidgetTester tester, Size size) async {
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
      child: _host(),
    ),
  );
  await _settle(tester);
  await ScreenshotApp.warmUpImages(tester, rounds: 6);
  await _settle(tester, rounds: 8);
  await tester.pump();
}
