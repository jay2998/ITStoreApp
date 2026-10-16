import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:e_commerce_app/core/api/api_client.dart';
import 'package:e_commerce_app/core/constants/app_assets.dart';
import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/core/utils/currency_formatter.dart';
import 'package:e_commerce_app/core/utils/validators.dart';
import 'package:e_commerce_app/main.dart';
import 'package:e_commerce_app/models/cart_model.dart';
import 'package:e_commerce_app/models/product_model.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/cms_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/home/home_screen.dart';
import 'package:e_commerce_app/screens/main_navigation_screen.dart';
import 'package:e_commerce_app/screens/shop/shop_screen.dart';
import 'package:e_commerce_app/screens/splash/splash_screen.dart';
import 'package:e_commerce_app/widgets/navigation/app_nav_bar.dart';
import 'package:e_commerce_app/theme/app_style_guide_screen.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/navigation/app_drawer.dart';
import 'package:e_commerce_app/widgets/navigation/app_tabs.dart';
import 'package:e_commerce_app/widgets/product/product_card.dart';

/// Serves empty collections for every API call so provider bootstrap settles
/// synchronously inside the fake-async test zone.
class _EmptyJsonAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(<String, dynamic>{'data': <dynamic>[]}),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakeCartProvider extends CartProvider {
  dynamic addedProductId;
  int addedQuantity = 0;

  @override
  Future<void> fetchCart() async {}

  @override
  Future<bool> addToCart(
    dynamic productId, {
    int quantity = 1,
    bool skipRefetch = false,
    bool throwOnError = false,
  }) async {
    addedProductId = productId;
    addedQuantity = quantity;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ApiClient().dio.httpClientAdapter = _EmptyJsonAdapter();
    await StorageService.init();
  });

  testWidgets('style guide fits a 360px screen at 1.3 text scale', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const AppStyleGuideScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('IT Store style guide'), findsOneWidget);
    expect(find.byType(ElevatedButton), findsOneWidget);
    expect(find.byType(OutlinedButton), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.byType(Chip), findsNWidgets(2));
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.byType(Card), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('product card fits a 360px screen at 1.3 text scale', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final product = ProductModel(
      id: 7,
      title: 'Portable workstation with a long two-line product name',
      slug: 'portable-workstation',
      price: 259900,
      originalPrice: 299900,
      categoryName: 'Laptops',
      rating: 4.8,
      reviewCount: 14,
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => CartProvider()),
            ChangeNotifierProvider(create: (_) => WishlistProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: GridView.count(
                padding: const EdgeInsets.all(16),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.47,
                children: [ProductCard(product: product)],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text(product.title), findsOneWidget);
    expect(find.text('4.8'), findsOneWidget);
    expect(find.byTooltip('Add to wishlist'), findsOneWidget);
    expect(find.byTooltip('Add to bag'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('product card list layout fits 360px at 1.3 scale', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final product = ProductModel(
      id: 8,
      title: 'Portable workstation with a long two-line product name',
      slug: 'portable-workstation-list',
      price: 259900,
      originalPrice: 299900,
      categoryName: 'Laptops',
      rating: 4.8,
      reviewCount: 14,
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => CartProvider()),
            ChangeNotifierProvider(create: (_) => WishlistProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [ProductCard(product: product, isListLayout: true)],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text(product.title), findsOneWidget);
    expect(find.text('4.8'), findsOneWidget);
    expect(find.byTooltip('Add to wishlist'), findsOneWidget);
    expect(find.byTooltip('Add to bag'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping Add on a product card calls addToCart with product id', (
    tester,
  ) async {
    final fakeCart = _FakeCartProvider();
    final product = ProductModel(
      id: 42,
      title: 'Gaming Headset',
      slug: 'gaming-headset',
      price: 15000,
      categoryName: 'Accessories',
      rating: 4.5,
      reviewCount: 5,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CartProvider>.value(value: fakeCart),
          ChangeNotifierProvider(create: (_) => WishlistProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                height: 380,
                child: ProductCard(product: product),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final addBagButton = find.byTooltip('Add to bag');
    expect(addBagButton, findsOneWidget);

    await tester.tap(addBagButton);
    await tester.pump();

    expect(fakeCart.addedProductId, equals(42));
    expect(fakeCart.addedQuantity, equals(1));

    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Shop controls stay usable at 360px and 1.3 scale', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final cart = CartProvider();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ProductProvider()),
          ChangeNotifierProvider(create: (_) => CmsProvider()),
          ChangeNotifierProvider<CartProvider>.value(value: cart),
          ChangeNotifierProvider(create: (_) => WishlistProvider()),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const ShopScreen()),
      ),
    );
    await _settleApiCalls(tester);
    await tester.pump(const Duration(milliseconds: 600));
    await _settleApiCalls(tester);

    expect(find.text('All Products'), findsWidgets);
    // The result readout is split into a count and a pluralised label; zero is
    // still plural ("0 RESULTS").
    expect(find.text('0 '), findsOneWidget);
    expect(find.text('RESULTS'), findsOneWidget);
    // Quoted from CartProvider.freeShippingThreshold, not hard-coded, so Shop
    // and Cart can never quote different numbers.
    expect(
      find.text(
        'Free delivery over ${CurrencyFormatter.format(cart.freeShippingThreshold)}',
      ),
      findsOneWidget,
    );
    // The bar and the search field now live in a fixed header above the
    // scroll view, so there are no sticky slivers left.
    expect(find.byType(SliverPersistentHeader), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip('Grid view'), findsOneWidget);
    expect(find.byTooltip('List view'), findsOneWidget);
    expect(_toggleSelected(tester, 'Grid view'), isTrue);
    expect(_toggleSelected(tester, 'List view'), isFalse);
    expect(
      tester.getSize(find.byTooltip('Grid view')).height,
      greaterThanOrEqualTo(48),
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('List view'));
    await tester.pump();
    // The layout toggle is a custom control, so its state lives on the
    // Semantics wrapper rather than a SegmentedButton.
    expect(_toggleSelected(tester, 'Grid view'), isFalse);
    expect(_toggleSelected(tester, 'List view'), isTrue);
    await tester.tap(find.text('Sort'));
    await tester.pumpAndSettle();
    expect(find.text('Price: low to high'), findsOneWidget);
    expect(find.text('Price: high to low'), findsOneWidget);
    expect(find.text('Name: A to Z'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('Validators', () {
    test('email is required', () {
      expect(Validators.validateEmail(null), 'Email is required');
      expect(Validators.validateEmail('   '), 'Email is required');
    });

    test('email format is enforced', () {
      expect(
        Validators.validateEmail('not-an-email'),
        'Enter a valid email address',
      );
      expect(Validators.validateEmail('user@zeescents.com'), isNull);
    });

    test('password requires 8 characters', () {
      expect(Validators.validatePassword(''), 'Password is required');
      expect(
        Validators.validatePassword('short'),
        'Password must be at least 8 characters',
      );
      expect(Validators.validatePassword('longenough'), isNull);
    });

    test('phone requires 10 digits', () {
      expect(Validators.validatePhone(null), 'Phone number is required');
      expect(Validators.validatePhone('12345'), 'Enter a valid phone number');
      expect(Validators.validatePhone('03001234567'), isNull);
    });

    test('required field reports its label', () {
      expect(
        Validators.validateRequired('', 'Full Name'),
        'Full Name is required',
      );
      expect(Validators.validateRequired('Zee', 'Full Name'), isNull);
    });
  });

  group('CurrencyFormatter', () {
    test('formats numeric prices with grouping', () {
      expect(CurrencyFormatter.format(2500), 'Rs. 2,500');
      expect(CurrencyFormatter.format(2500.4), 'Rs. 2,500');
    });

    test('handles string, null and invalid input', () {
      expect(CurrencyFormatter.format('1234567'), 'Rs. 1,234,567');
      expect(CurrencyFormatter.format(null), 'Rs. 0');
      expect(CurrencyFormatter.format('abc'), 'Rs. 0');
    });
  });

  group('ProductModel', () {
    test('parses API payload and computes discount', () {
      final product = ProductModel.fromJson(<String, dynamic>{
        'id': 7,
        'name': 'Oud Royale',
        'slug': 'oud-royale',
        'price': '4500',
        'original_price': '6000',
        'stock_quantity': '4',
        'is_featured': 1,
      });

      expect(product.title, 'Oud Royale');
      expect(product.slug, 'oud-royale');
      expect(product.price, 4500.0);
      expect(product.isFeatured, isTrue);
      expect(product.isSoldOut, isFalse);
      expect(product.hasDiscount, isTrue);
      expect(product.discountPercentage, 25);
    });

    test('flags sold out stock and missing discount data', () {
      final product = ProductModel.fromJson(<String, dynamic>{
        'id': 11,
        'name': 'Discontinued',
        'slug': 'discontinued',
        'price': '1000',
        'stock_quantity': '0',
      });

      expect(product.isSoldOut, isTrue);
      expect(product.hasDiscount, isFalse);
      expect(product.discountPercentage, 0);
    });

    test('resolves relative images against the media host', () {
      final product = ProductModel.fromJson(<String, dynamic>{
        'id': 8,
        'name': 'Amber Noir',
        'slug': 'amber-noir',
        'price': 3000,
        'image': '/uploads/amber.jpg',
      });

      expect(
        product.mainImage,
        'https://api.itstore.alrehmaneyehospital.com/uploads/amber.jpg',
      );
    });

    test('keeps absolute image URLs untouched', () {
      final product = ProductModel.fromJson(<String, dynamic>{
        'id': 10,
        'name': 'Hosted',
        'slug': 'hosted',
        'price': 1200,
        'image': 'https://cdn.example.com/hosted.png',
      });

      expect(product.mainImage, 'https://cdn.example.com/hosted.png');
    });

    test('falls back to a placeholder image when none is provided', () {
      final product = ProductModel.fromJson(<String, dynamic>{
        'id': 9,
        'name': 'No Image',
        'slug': 'no-image',
        'price': 1000,
      });

      expect(product.mainImage, AppAssets.placeholderProduct);
      expect(product.mainImage, startsWith('assets/'));
      expect(product.allImages.length, 1);
    });
  });

  group('CartModel', () {
    test('aggregates subtotal, quantity and free shipping', () {
      final cart = CartModel.fromJson(<String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'product_id': 2,
            'title': 'A',
            'price': 1000,
            'quantity': 2,
          },
          <String, dynamic>{
            'id': 3,
            'product_id': 4,
            'title': 'B',
            'price': 1500,
            'quantity': 1,
          },
        ],
      });

      expect(cart.items.length, 2);
      expect(cart.totalQuantity, 3);
      expect(cart.subtotal, 3500.0);
    });

    test('tolerates an empty or malformed payload', () {
      expect(CartModel.fromJson(null).items, isEmpty);
      expect(CartModel.fromJson(<String, dynamic>{}).items, isEmpty);
      expect(CartModel.fromJson(<dynamic>[]).items, isEmpty);
    });
  });

  testWidgets('splash screen renders the IT Store brand', (tester) async {
    await tester.pumpWidget(const ItStoreApp());
    await _settleApiCalls(tester);

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('IT STORE'), findsOneWidget);
    expect(find.text('Technology & Accessories'), findsOneWidget);
    // One tagline only: the old bottom line is gone.
    expect(find.text('TECH FOR EVERY DAY'), findsNothing);
    expect(find.text('TECHNOLOGY & ACCESSORIES'), findsNothing);
    // The tiny spinner was replaced by the indeterminate progress line.
    expect(find.byType(CircularProgressIndicator), findsNothing);

    // Let the minimum splash delay elapse and the home shimmer settle so no
    // timer outlives the test.
    await tester.pump(const Duration(seconds: 2));
    await _settleApiCalls(tester);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('home fits 360px at 1.3 scale and opens Shop search', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    var openedShop = false;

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
          home: HomeScreen(onNavigateToShop: () => openedShop = true),
        ),
      ),
    );
    await _settleApiCalls(tester);
    await tester.pump(const Duration(milliseconds: 700));
    await _settleApiCalls(tester);
    await tester.pump();

    expect(find.text('Search laptops, phones, accessories...'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Search laptops, phones, accessories...'));
    await tester.pump();
    expect(openedShop, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('app boots into the main navigation shell', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(const ItStoreApp());
    await _settleApiCalls(tester);
    await tester.pump(const Duration(seconds: 2));
    await _settleApiCalls(tester);
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byType(MainNavigationScreen), findsOneWidget);
    // Floating AppNavBar with five destinations replaces NavigationBar.
    expect(find.byType(AppNavBar), findsOneWidget);
    for (final label in ['Home', 'Shop', 'Wishlist', 'Bag', 'Profile']) {
      expect(find.text(label), findsOneWidget, reason: '$label destination');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('drawer fits 360px at 1.3 scale and keeps navigation actions', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    AppTab? selectedTab;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => ProductProvider()),
          ChangeNotifierProvider(create: (_) => CartProvider()),
          ChangeNotifierProvider(create: (_) => WishlistProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            drawer: AppDrawer(onNavigateTab: (tab) => selectedTab = tab),
            body: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await _settleApiCalls(tester);

    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();

    // The primary destinations are 2x2 tiles, so the Shop tile is the short
    // "Shop all" label rather than "All Products".
    expect(find.text('Shop all'), findsOneWidget);
    expect(find.text('About IT Store'), findsOneWidget);
    expect(find.text('Help & Support'), findsOneWidget);
    // A single account action, pinned to the bottom of the drawer.
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Sign in / Register'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    await tester.tap(find.text('Shop all'));
    await tester.pumpAndSettle();
    expect(selectedTab, AppTab.shop);
    expect(tester.takeException(), isNull);
  });
}

/// Drains the zero-duration timers Dio schedules inside the fake-async zone.
Future<void> _settleApiCalls(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Reads the `selected` flag off the Semantics wrapper of a layout toggle.
bool? _toggleSelected(WidgetTester tester, String tooltip) {
  final semantics = find
      .ancestor(of: find.byTooltip(tooltip), matching: find.byType(Semantics))
      .first;
  return tester.widget<Semantics>(semantics).properties.selected;
}
