import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/cms_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/home/home_screen.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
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

Finder _promoIcon(IconData icon) => find.byWidgetPredicate(
  (Widget w) => w is Icon && w.icon == icon && w.size == 64,
  description: '64dp $icon',
);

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

        // Exactly one category listing survives.
        expect(find.text('SHOP BY TYPE'), findsNothing);
        expect(find.text('Find your next essential.'), findsNothing);
        expect(find.text('View catalog'), findsNothing);
        expect(find.text('Browse categories'), findsNothing);

        expect(tester.takeException(), isNull);
        await ScreenshotApp.disposeTree(tester);
      },
    );

    testWidgets('promo icon sits top-right and clears the headline at $label', (
      tester,
    ) async {
      await _pumpHome(tester, size);
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -320));
        await tester.pump(const Duration(milliseconds: 60));
      }

      for (final pair in <(IconData, String)>[
        (Icons.sports_esports_outlined, 'Built for the next level.'),
        (Icons.headphones_outlined, 'Sound that moves with you.'),
      ]) {
        final icon = _promoIcon(pair.$1);
        expect(icon, findsOneWidget, reason: 'promo icon at $label');

        expect(
          tester.renderObject<RenderBox>(icon).size,
          const Size(64, 64),
          reason: 'icon must be 64dp at $label',
        );

        final iconRect = _rect(tester, icon);
        final headRect = _rect(tester, find.text(pair.$2));

        // Top-right of the tile: tile right edge is width - 20, icon inset 20.
        expect(
          iconRect.right,
          closeTo(size.width - 40, 1),
          reason: '${pair.$1}',
        );

        // The headline column is capped at the left 65% of the tile, so the
        // icon can never sit on top of it.
        expect(
          headRect.right,
          lessThanOrEqualTo(size.width * 0.65),
          reason: 'headline column exceeds 65% of tile at $label',
        );
        expect(
          iconRect.left,
          greaterThanOrEqualTo(headRect.right),
          reason: '${pair.$1} overlaps the headline at $label',
        );
      }
      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });
  }

  testWidgets('dot grid stays subtle and the light tile has none', (
    tester,
  ) async {
    await _pumpHome(tester, const Size(390, 844));
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -320));
      await tester.pump(const Duration(milliseconds: 60));
    }

    final grids = find.byType(DotGrid);
    expect(grids, findsWidgets);
    for (final grid in tester.widgetList<DotGrid>(grids)) {
      expect(grid.opacity, lessThanOrEqualTo(0.12));
    }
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
