import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/models/product_model.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/cms_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/shop/shop_screen.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/product/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_test_harness.dart';

Widget _shopApp() => MultiProvider(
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

Widget _cardApp(Widget card) => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => CartProvider()),
    ChangeNotifierProvider(create: (_) => WishlistProvider()),
  ],
  child: MaterialApp(
    theme: AppTheme.light,
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: Center(child: SizedBox(width: 200, height: 400, child: card)),
    ),
  ),
);

/// The Shop screen keeps a shimmer running, so `pumpAndSettle` never
/// returns; pump a bounded number of frames instead.
Future<void> _pumpAfterTap(WidgetTester tester) async {
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _pumpCard(WidgetTester tester, Widget card) async {
  await tester.pumpWidget(_cardApp(card));
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _pumpShop(WidgetTester tester) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(390, 900);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(_shopApp());
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 700));
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await installFixtures();
  });

  group('ProductModel colours', () {
    test('parses colour options with fallbacks', () {
      final withData = ProductModel.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'Test Monitor',
        'slug': 'test-monitor',
        'price': '100',
        'colors': <String>['#111', '#222222'],
      });
      expect(withData.colors, ['#111', '#222222']);

      final withoutData = ProductModel.fromJson(<String, dynamic>{
        'id': 2,
        'name': 'Plain',
        'slug': 'plain',
        'price': '10',
      });
      expect(withoutData.colors, isEmpty);
    });

    test('reads a comma separated colour string', () {
      final product = ProductModel.fromJson(<String, dynamic>{
        'id': 3,
        'name': 'Skirt',
        'slug': 'skirt',
        'price': '10',
        'colour_options': '#abc, #AABBCC',
      });
      expect(product.colors, ['#abc', '#AABBCC']);
    });
  });

  group('card helpers', () {
    test('sentence-cases titles but preserves brand tokens', () {
      // First letter is capitalised; interior casing is left intact.
      expect(productCardTitle('portable desk lamp'), 'Portable desk lamp');
      expect(
        productCardTitle('Samsung Galaxy S24 Ultra'),
        'Samsung Galaxy S24 Ultra',
      );
      expect(
        productCardTitle('WH-1000XM5 headphones'),
        'WH-1000XM5 headphones',
      );
    });

    test('parses swatch hex strings', () {
      expect(parseSwatchColor('#0A7BC4'), const Color(0xFF0A7BC4));
      expect(parseSwatchColor('#abc'), const Color(0xFFAABBCC));
      expect(parseSwatchColor('nonsense'), isNull);
    });
  });

  testWidgets('category chips use the real catalogue and drop the leftover', (
    tester,
  ) async {
    await _pumpShop(tester);

    final provider = tester
        .element(find.byType(ShopScreen))
        .read<ProductProvider>();
    expect(provider.catalogueCategories, contains('Laptops'));
    expect(provider.catalogueCategories, contains('Smartphones'));
    expect(provider.catalogueCategories, contains('Cameras'));
    expect(
      provider.catalogueCategories.any(
        (c) => c.toLowerCase().contains('fresh'),
      ),
      isFalse,
      reason: 'the fragrance leftover must not become a chip',
    );

    expect(find.text('Laptops'), findsWidgets);
    expect(find.text('Fresh & Citrus'), findsNothing);

    await ScreenshotApp.disposeTree(tester);
  });

  testWidgets('brand chips live on Shop and drive the search query', (
    tester,
  ) async {
    await _pumpShop(tester);

    // Brands were a second chip row on Home; they now sit in the Shop filter.
    expect(find.text('Apple'), findsOneWidget);
    expect(find.text('Samsung'), findsOneWidget);
    expect(find.text('Razer'), findsOneWidget);

    final provider = tester
        .element(find.byType(ShopScreen))
        .read<ProductProvider>();

    await tester.tap(find.text('Apple'));
    await _pumpAfterTap(tester);
    expect(provider.searchQuery, 'Apple');
    expect(provider.selectedCategory, 'All Products');

    // Tapping the active brand again clears it rather than double-filtering.
    await tester.tap(find.text('Apple'));
    await _pumpAfterTap(tester);
    expect(provider.searchQuery, isEmpty);

    expect(tester.takeException(), isNull);
    await ScreenshotApp.disposeTree(tester);
  });

  testWidgets('category chips filter the grid from the catalogue list', (
    tester,
  ) async {
    await _pumpShop(tester);

    final provider = tester
        .element(find.byType(ShopScreen))
        .read<ProductProvider>();
    final allCount = provider.filteredProducts.length;
    expect(allCount, greaterThan(1));

    await tester.tap(find.text('Laptops').first);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));

    final laptops = provider.filteredProducts;
    expect(laptops, isNotEmpty);
    expect(laptops.length, lessThan(allCount));
    expect(
      laptops.every((p) => (p.categoryName ?? '').toLowerCase() == 'laptops'),
      isTrue,
    );
    // The readout is split into a count and a label so it can read as an
    // instrument panel rather than a sentence.
    expect(find.text('${laptops.length} '), findsWidgets);
    expect(find.text('RESULTS'), findsWidgets);

    await ScreenshotApp.disposeTree(tester);
  });

  testWidgets('grid cards expose colour swatches', (tester) async {
    await _pumpShop(tester);

    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Colour 1',
      ),
      findsWidgets,
    );

    await ScreenshotApp.disposeTree(tester);
  });

  testWidgets('sold-out card paints a dimmed overlay badge', (tester) async {
    await _pumpCard(
      tester,
      ProductCard(
        product: ProductModel(
          id: 99,
          title: 'Gone',
          slug: 'gone',
          price: 10,
          stockQuantity: 0,
        ),
      ),
    );

    expect(find.text('Sold out'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in-stock card has no sold-out badge', (tester) async {
    await _pumpCard(
      tester,
      ProductCard(
        product: ProductModel(
          id: 100,
          title: 'Here',
          slug: 'here',
          price: 10,
          stockQuantity: 4,
        ),
      ),
    );

    expect(find.text('Sold out'), findsNothing);
  });

  testWidgets('empty filter shows the no-match state with Clear filters', (
    tester,
  ) async {
    await _pumpShop(tester);

    final provider = tester
        .element(find.byType(ShopScreen))
        .read<ProductProvider>();

    // Search for something no product matches.
    await tester.enterText(find.byType(TextField), 'zzz-no-match');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));

    expect(provider.filteredProducts, isEmpty);
    expect(find.text('No products match your filters'), findsOneWidget);
    expect(find.text('Clear filters'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('No products match your filters'), findsNothing);

    await ScreenshotApp.disposeTree(tester);
  });
}
