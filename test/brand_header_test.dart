import 'package:e_commerce_app/core/constants/app_assets.dart';
import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/cms_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/shop/shop_screen.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/common/app_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await installFixtures();
  });

  testWidgets('top bar shows the IT Store lockup, not a text wordmark', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 900);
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
          debugShowCheckedModeBanner: false,
          home: const ShopScreen(),
        ),
      ),
    );
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 700));

    final bar = tester.widget<AppTopBar>(find.byType(AppTopBar));
    expect(bar.showLogo, isTrue);
    expect(bar.titleText, isNull);
    expect(AppTopBar.brandName, 'IT Store');

    // The centred title is the brand lockup image asset.
    final image = find.descendant(
      of: find.byType(AppTopBar),
      matching: find.byType(Image),
    );
    expect(image, findsOneWidget);
    expect(
      (tester.widget<Image>(image).image as AssetImage).assetName,
      AppAssets.brandLockup,
    );

    // It is exposed to screen readers as the brand, and the legacy ALMINA
    // wordmark is gone for good.
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'IT Store',
      ),
      findsWidgets,
    );
    expect(find.text('ALMINA'), findsNothing);

    await ScreenshotApp.disposeTree(tester);
  });
}
