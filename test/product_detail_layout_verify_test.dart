import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/models/product_model.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/cms_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/shop/product_detail_screen.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/navigation/app_tabs.dart';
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

final ProductModel kProduct = ProductModel.fromJson(<String, dynamic>{
  'id': 7,
  'name': 'Samsung Galaxy S24 Ultra',
  'slug': 'samsung-galaxy-s24-ultra',
  'price': '189999',
  'original_price': '214999',
  'stock_quantity': '4',
  'description': 'A flagship phone with a 6.8 inch display.',
});

Rect _rect(WidgetTester tester, Finder f) {
  final box = tester.renderObject<RenderBox>(f);
  return box.localToGlobal(Offset.zero) & box.size;
}

/// The gallery page-dot row; only present when the product has 2+ images.
Finder _pageDots() => find.byKey(ProductDetailScreen.galleryDotsKey);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await installFixtures();
  });

  for (final size in kTargets) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('sticky bar is one row and untruncated at $label', (
      tester,
    ) async {
      await _pump(tester, size);

      expect(find.text('Add to bag'), findsOneWidget);
      expect(find.text('Buy now'), findsOneWidget);
      // Price lives on its own second line inside the bar, not fused into the
      // label. (The info block above shows the same amount, so scope to the bar.)
      final addButton = find.widgetWithText(ElevatedButton, 'Add to bag');
      expect(
        find.descendant(of: addButton, matching: find.text('Rs. 189,999')),
        findsOneWidget,
      );
      expect(find.textContaining('Add to bag ·'), findsNothing);

      final stepper = find.byTooltip('Decrease quantity');
      final add = find.text('Add to bag');
      final buy = find.text('Buy now');

      // Single row: stepper, add, buy now share a vertical band.
      final sRect = _rect(tester, stepper);
      final aRect = _rect(tester, add);
      final bRect = _rect(tester, buy);
      final bandTop = sRect.top;
      final bandBottom = sRect.bottom;
      expect(aRect.top, greaterThanOrEqualTo(bandTop - 1));
      expect(aRect.bottom, lessThanOrEqualTo(bandBottom + 1));
      expect(bRect.top, greaterThanOrEqualTo(bandTop - 1));
      expect(bRect.bottom, lessThanOrEqualTo(bandBottom + 1));

      // Order left to right, with no overlap.
      expect(sRect.right, lessThanOrEqualTo(aRect.left));
      expect(aRect.right, lessThanOrEqualTo(bRect.left));

      // Nothing is ellipsised: painted text fits its own box.
      for (final t in <Finder>[
        add,
        buy,
        find.descendant(of: addButton, matching: find.text('Rs. 189,999')),
      ]) {
        final tp = tester.widget<Text>(t);
        expect(tp.overflow, isNot(TextOverflow.ellipsis));
        final outer = _rect(tester, t);
        final inner = tester.getRect(
          find.descendant(of: t, matching: find.byType(RichText)),
        );
        expect(
          inner.width,
          lessThanOrEqualTo(outer.width + 0.5),
          reason: 'text overflows its box at $label',
        );
      }

      expect(tester.takeException(), isNull, reason: 'overflow at $label');
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets('stepper keeps 40dp visuals and 48dp targets at $label', (
      tester,
    ) async {
      await _pump(tester, size);

      for (final label in <String>['Decrease quantity', 'Increase quantity']) {
        final hit = find.byTooltip(label);
        expect(hit, findsOneWidget);
        expect(_rect(tester, hit).width, greaterThanOrEqualTo(48));
        expect(_rect(tester, hit).height, greaterThanOrEqualTo(48));

        final sem = find
            .ancestor(of: hit, matching: find.byType(Semantics))
            .first;
        final props = tester.widget<Semantics>(sem).properties;
        expect(props.button, isTrue);
        expect(props.label, label);
      }

      // 40dp visual circle inside the 48dp target.
      final visualWidths = find
          .descendant(
            of: find.byTooltip('Increase quantity'),
            matching: find.byType(SizedBox),
          )
          .evaluate()
          .map((e) => tester.getSize(find.byWidget(e.widget)).width);
      expect(visualWidths, contains(40.0));

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets('every icon button target is at least 48dp at $label', (
      tester,
    ) async {
      await _pump(tester, size);

      for (final tip in <String>[
        'Back',
        'Add to wishlist',
        'View full screen',
      ]) {
        expect(find.byTooltip(tip), findsOneWidget, reason: '$tip at $label');
        final r = _rect(tester, find.byTooltip(tip));
        expect(r.width, greaterThanOrEqualTo(48), reason: '$tip width');
        expect(r.height, greaterThanOrEqualTo(48), reason: '$tip height');
      }

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });
  }

  testWidgets('narrower than 360dp stacks the stepper above the actions', (
    tester,
  ) async {
    await _pump(tester, const Size(320, 640));

    final stepper = _rect(tester, find.byTooltip('Decrease quantity'));
    final add = _rect(tester, find.text('Add to bag'));
    final buy = _rect(tester, find.text('Buy now'));

    expect(stepper.bottom, lessThanOrEqualTo(add.top + 1));
    expect(add.right, lessThanOrEqualTo(buy.left));

    // Both buttons share the row below the stepper. Compare the buttons, not
    // the text: Add to bag stacks two lines while Buy now has one.
    final addRect = _rect(
      tester,
      find.widgetWithText(ElevatedButton, 'Add to bag'),
    );
    final buyRect = _rect(
      tester,
      find.widgetWithIcon(OutlinedButton, Icons.flash_on_rounded),
    );
    expect(addRect.top, closeTo(buyRect.top, 1));
    expect(addRect.height, closeTo(buyRect.height, 1));

    expect(tester.takeException(), isNull);
    await ScreenshotApp.disposeTree(tester);
  });

  testWidgets('reviews tab keeps the sticky bar clear at max scroll', (
    tester,
  ) async {
    await _pump(tester, const Size(360, 640));

    // The segment is labelled "Reviews (N)", so match the prefix rather than the
    // bare word; the count also changes once reviews load.
    await tester.tap(find.textContaining('Reviews'));
    await _settle(tester);
    expect(find.text('Write a review'), findsOneWidget);

    // Measured, not recomputed: the scroll view must reserve exactly the bar
    // it sits above plus 16dp of breathing space.
    final scaffold = tester.widget<Scaffold>(
      find.descendant(
        of: find.byType(ProductDetailScreen),
        matching: find.byType(Scaffold),
      ),
    );
    final barRect = _rect(tester, find.byWidget(scaffold.bottomNavigationBar!));

    final svFinder = find.descendant(
      of: find.byType(ProductDetailScreen),
      matching: find.byType(SingleChildScrollView),
    );
    final sv = tester.widget<SingleChildScrollView>(svFinder);
    expect(
      (sv.padding! as EdgeInsets).bottom,
      closeTo(barRect.height + 16, 0.5),
      reason: 'scroll padding must be sticky bar height + 16dp',
    );

    // Scroll to the very end and check the last review card still clears
    // the bar by at least 16dp.
    // The page has more than one Scrollable: its own vertical view plus the
    // horizontal gallery carousel. The page view is first in tree order.
    final position = tester
        .state<ScrollableState>(
          find
              .descendant(of: svFinder, matching: find.byType(Scrollable))
              .first,
        )
        .position;
    expect(position.maxScrollExtent, greaterThan(0), reason: 'must scroll');
    position.jumpTo(position.maxScrollExtent);
    await _settle(tester);
    expect(position.pixels, position.maxScrollExtent);

    final lastCard = find
        .ancestor(
          of: find.text('Exactly as described, arrived a day early.'),
          matching: find.byType(Container),
        )
        .first;
    expect(
      _rect(tester, lastCard).bottom,
      lessThanOrEqualTo(barRect.top - 16),
      reason: 'last review card must sit 16dp above the sticky bar',
    );

    expect(tester.takeException(), isNull);
    await ScreenshotApp.disposeTree(tester);
  });

  testWidgets('VIEW BAG pops the page and switches to the Bag tab', (
    tester,
  ) async {
    AppTab? switchedTo;

    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: MultiProvider(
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
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ProductDetailScreen(
                          product: kProduct,
                          onNavigateTab: (tab) => switchedTo = tab,
                        ),
                      ),
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);

    await tester.tap(find.text('open'));
    await _settle(tester);
    expect(find.byType(ProductDetailScreen), findsOneWidget);

    await tester.tap(find.text('Add to bag'));
    await _settle(tester);

    expect(find.text('VIEW BAG'), findsOneWidget);
    await tester.tap(find.text('VIEW BAG'));
    await _settle(tester);

    expect(switchedTo, AppTab.bag, reason: 'must select the Bag tab');
    expect(find.byType(ProductDetailScreen), findsNothing, reason: 'must pop');

    expect(tester.takeException(), isNull);
    await ScreenshotApp.disposeTree(tester);
  });

  testWidgets('detail screen has no overflow anywhere at any target', (
    tester,
  ) async {
    for (final size in kTargets) {
      await _pump(tester, size);
      for (var i = 0; i < 6; i++) {
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, -300),
        );
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(
        tester.takeException(),
        isNull,
        reason: 'overflow at ${size.width.toInt()}x${size.height.toInt()}',
      );
      await ScreenshotApp.disposeTree(tester);
    }
  });

  testWidgets('gallery dots only render when there is more than one image', (
    tester,
  ) async {
    const size = Size(390, 900);

    // One image: a single pip floating on the photo is noise, not an
    // indicator.
    await _pump(tester, size);
    expect(_pageDots(), findsNothing, reason: 'one image needs no dots');

    // Several images: the dots come back, one per page.
    final multi = ProductModel.fromJson(<String, dynamic>{
      'id': 8,
      'name': 'Multi Image Phone',
      'slug': 'multi-image-phone',
      'price': '99999',
      // Distinct paths, or allImages dedupes them back down to one.
      'images': [
        'assets/images/placeholder_product.png',
        'assets/images/placeholder_hero.png',
        'assets/images/placeholder_about.png',
      ],
    });
    expect(multi.allImages.length, greaterThan(1));

    await _pump(tester, size, product: multi);
    expect(_pageDots(), findsOneWidget);

    expect(tester.takeException(), isNull);
    await ScreenshotApp.disposeTree(tester);
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _pump(
  WidgetTester tester,
  Size size, {
  ProductModel? product,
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
      child: MultiProvider(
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
          home: ProductDetailScreen(product: product ?? kProduct),
        ),
      ),
    ),
  );
  await _settle(tester);
  await ScreenshotApp.warmUpImages(tester, rounds: 6);
  await _settle(tester);
  await tester.pump();
}
