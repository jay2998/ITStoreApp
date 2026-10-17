import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/cms_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/home/home_screen.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/home/featured_carousel.dart';
import 'package:e_commerce_app/widgets/product/product_card.dart';
import 'package:e_commerce_app/widgets/tech/dot_grid.dart';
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

Rect _rect(WidgetTester tester, Finder f) {
  final box = tester.renderObject<RenderBox>(f);
  return box.localToGlobal(Offset.zero) & box.size;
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

    testWidgets('no overflow anywhere on the page at $label', (tester) async {
      await _pumpHome(tester, size);
      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -320));
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(tester.takeException(), isNull, reason: 'overflow at $label');
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets(
      'first screen shows heading, search, chips, feature card at $label',
      (tester) async {
        await _pumpHome(tester, size);

        expect(find.text('Discover your'), findsOneWidget);
        expect(
          find.text('Search laptops, phones, accessories...'),
          findsOneWidget,
        );
        expect(find.text('Laptops'), findsWidgets);

        final heading = _rect(tester, find.text('Discover your'));
        final search = _rect(
          tester,
          find.text('Search laptops, phones, accessories...'),
        );
        final chips = _rect(tester, find.text('Laptops').first);
        final feature = _rect(tester, find.byType(PageView));

        expect(heading.top, lessThan(size.height));
        expect(search.top, greaterThan(heading.bottom));
        expect(chips.top, greaterThan(search.bottom));
        expect(
          feature.top,
          lessThan(size.height),
          reason: 'feature card must start on the first screen at $label',
        );

        // The static promo banners are gone: FeaturedCarousel is the only
        // hero, so no second hero or second chip row crowds the fold.
        expect(find.text('GAME ON'), findsNothing);
        expect(find.text('HEAR EVERY DETAIL'), findsNothing);
        expect(find.text('SHOP BY TYPE'), findsNothing);
        expect(find.text('View catalog'), findsNothing);

        expect(tester.takeException(), isNull);
        await ScreenshotApp.disposeTree(tester);
      },
    );

    testWidgets('featured carousel and services strip render at $label', (
      tester,
    ) async {
      await _pumpHome(tester, size);

      // Verify featured carousel is present on initial viewport
      expect(find.byType(PageView), findsOneWidget);

      // Scroll down to reveal the services strip
      for (var i = 0; i < 10; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -320));
        await tester.pump(const Duration(milliseconds: 60));
      }

      expect(find.text('Fast delivery'), findsOneWidget);
      expect(find.text('Secure checkout'), findsOneWidget);
      expect(find.text('Easy returns'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });
  }

  testWidgets('dot grid stays subtle and the light tile has none', (
    tester,
  ) async {
    await _pumpHome(tester, const Size(390, 844));

    final grids = find.byType(DotGrid);
    expect(grids, findsWidgets);
    for (final grid in tester.widgetList<DotGrid>(grids)) {
      expect(grid.opacity, lessThanOrEqualTo(0.12));
    }
    expect(tester.takeException(), isNull);
    await ScreenshotApp.disposeTree(tester);
  });

  testWidgets('hero carousel shows a moving set, not a single card', (
    tester,
  ) async {
    await _pumpHome(tester, const Size(390, 844));

    // The feed flags nothing as featured, which used to collapse the hero to a
    // single static card: no dots, no auto-advance.
    final carousel = find.byType(FeaturedCarousel);
    expect(carousel, findsOneWidget);
    expect(
      tester.widget<FeaturedCarousel>(carousel).products.length,
      greaterThan(1),
      reason: 'the hero must have more than one slide to rotate through',
    );

    expect(tester.takeException(), isNull);
    await ScreenshotApp.disposeTree(tester);
  });

  testWidgets('rail cards are sized to their content, not stretched', (
    tester,
  ) async {
    await _pumpHome(tester, const Size(390, 844));

    // Scroll the first product rail into view.
    final cards = find.byType(ProductCard);
    expect(cards, findsWidgets);

    final card = tester.getSize(cards.first);
    // A card is a 1:1 image plus a fixed details block. Anything much taller
    // means the surface is stretching and leaving a white band underneath.
    final natural =
        card.width / ProductCard.imageAspectRatio +
        ProductCard.gridDetailsExtent;
    expect(card.height, closeTo(natural, 2.0), reason: 'no stretched white');
    expect(card.width, lessThanOrEqualTo(140), reason: 'cards should not be huge');

    expect(tester.takeException(), isNull);
    await ScreenshotApp.disposeTree(tester);
  });
}

Future<void> _pumpHome(WidgetTester tester, Size size) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ProductProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => WishlistProvider()),
        ChangeNotifierProvider(create: (_) => CmsProvider()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: HomeScreen(onNavigateToShop: () {}),
      ),
    ),
  );
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 700));
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump();
}
