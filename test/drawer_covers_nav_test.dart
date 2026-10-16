import 'dart:ui' as ui;

import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/cms_provider.dart';
import 'package:e_commerce_app/providers/order_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/main_navigation_screen.dart';
import 'package:e_commerce_app/theme/app_colors.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/navigation/app_nav_bar.dart';
import 'package:e_commerce_app/widgets/navigation/app_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_test_harness.dart';

const Size _size = Size(360, 640);
const Key _frameKey = Key('drawer-cover-frame');

Rect _rect(WidgetTester tester, Finder f) {
  final box = tester.renderObject<RenderBox>(f);
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Samples one logical pixel of [_frameKey] as it is painted right now.
Future<Color> _sample(WidgetTester tester, Offset point) async {
  Color? sampled;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_frameKey),
    );
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final index = ((point.dy.floor() * image.width) + point.dx.floor()) * 4;
    sampled = Color.fromARGB(
      255,
      bytes!.getUint8(index),
      bytes.getUint8(index + 1),
      bytes.getUint8(index + 2),
    );
    image.dispose();
  });
  return sampled!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await StorageService.clearSession();
    await installFixtures();
  });

  testWidgets('open drawer dims the floating nav under its scrim', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _size;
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
            ChangeNotifierProvider(create: (_) => OrderProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
              key: _frameKey,
              child: const MainNavigationScreen(),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final nav = find.byType(AppNavBar);
    expect(nav, findsOneWidget, reason: 'the shell hosts the floating nav');
    final closedNav = _rect(tester, nav);

    // Inside the navy pill, just under its top edge and clear of the rounded
    // corners, the active indicator, the icons and the labels.
    final probe = Offset(
      _size.width - AppNavBar.margin - 26,
      closedNav.top + 6,
    );
    final bright = await _sample(tester, probe);
    expect(bright, isNot(Colors.black54));
    // The pill is navy at 92% over a blurred backdrop, so it is never the exact
    // token: assert the fill is dark and blue-dominant instead.
    expect(
      bright.b,
      greaterThan(bright.r),
      reason: 'uncovered pill paints its navy fill at $probe',
    );
    expect(
      bright.computeLuminance(),
      lessThan(0.12),
      reason: 'uncovered pill fill is dark navy at $probe',
    );

    await tester.tap(find.byIcon(Icons.menu_rounded).first);
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // The nav is covered by the drawer, not removed or collapsed.
    expect(find.byType(AppDrawer), findsOneWidget);
    expect(find.byType(AppNavBar), findsOneWidget);
    final openNav = _rect(tester, nav);
    expect(openNav, closedNav, reason: 'the bar must not move or shrink');

    // The 304dp drawer panel stops short of the probe, so what is left there
    // is the scrim over the bar.
    final drawerRect = _rect(tester, find.byType(AppDrawer));
    expect(drawerRect.right, lessThan(probe.dx));

    final dimmed = await _sample(tester, probe);
    expect(dimmed, isNot(AppColors.navy), reason: 'scrim must darken the bar');
    expect(dimmed.r, lessThan(bright.r));
    expect(dimmed.g, lessThan(bright.g));
    expect(dimmed.b, lessThan(bright.b));
    expect(
      dimmed.r,
      lessThan(bright.r * 0.7),
      reason: 'black54 scrim over navy at $probe: $bright -> $dimmed',
    );

    expect(tester.takeException(), isNull);
    await ScreenshotApp.disposeTree(tester);
  });
}
