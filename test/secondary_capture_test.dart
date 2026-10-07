import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/auth/forgot_password_screen.dart';
import 'package:e_commerce_app/screens/auth/login_screen.dart';
import 'package:e_commerce_app/screens/auth/signup_screen.dart';
import 'package:e_commerce_app/screens/info/about_screen.dart';
import 'package:e_commerce_app/screens/info/contact_screen.dart';
import 'package:e_commerce_app/screens/main_navigation_screen.dart';
import 'package:e_commerce_app/screens/orders/order_detail_screen.dart';
import 'package:e_commerce_app/screens/orders/orders_screen.dart';
import 'package:e_commerce_app/screens/splash/splash_screen.dart';

import 'support/app_fixtures.dart';
import 'support/app_test_harness.dart';
import 'support/screenshot_harness.dart';

/// Captures the secondary screens: auth pages, the CMS-driven info pages,
/// and the empty states that a populated bag would otherwise hide.
void main() {
  LiveTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture: auth and info screens', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await installFixtures();

    ScreenshotApp.applyPhoneViewport(tester);
    final shots = ScreenshotWriter('app');

    await tester.pumpWidget(ScreenshotApp.app);
    await _settle(tester);
    expect(find.byType(SplashScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await _settle(tester);

    // ---- About -----------------------------------------------------------
    // Pushed directly rather than tapped through the drawer: the tile sits
    // below the drawer's scroll fold, and these screens are plain
    // presentational widgets, so the captured frame is identical.
    await _push(tester, const AboutScreen());
    await _settle(tester);
    if (find.byType(AboutScreen).evaluate().isNotEmpty) {
      await shots.capture(tester, '26_about');
      await _scrollBy(tester, -800);
      await _settle(tester);
      await shots.capture(tester, '27_about_story');
    }
    await _popRoute(tester);

    // ---- Contact ---------------------------------------------------------
    await _push(tester, const ContactScreen());
    await _settle(tester);
    if (find.byType(ContactScreen).evaluate().isNotEmpty) {
      await shots.capture(tester, '28_contact');
      await _scrollBy(tester, -900);
      await _settle(tester);
      await shots.capture(tester, '29_contact_faq');
    }
    await _popRoute(tester);

    // ---- Drawer, then the guest order gate --------------------------------
    await _openDrawer(tester);
    await shots.capture(tester, '25_drawer_categories');
    await _dismissOverlays(tester);

    // ---- Auth pages ------------------------------------------------------
    await _tapNav(tester, 'Profile');
    await _settle(tester);

    // The guest card CTA is the literal 'Sign in' button; textContaining is
    // case-sensitive, so this must track profile_screen.dart exactly.
    await _tapWhenVisible(tester, find.text('Sign in'));
    await _settle(tester);
    if (find.byType(LoginScreen).evaluate().isNotEmpty) {
      await shots.capture(tester, '31_login');

      final forgot = find.textContaining('Forgot');
      if (forgot.evaluate().isNotEmpty) {
        await tester.tap(forgot.first, warnIfMissed: false);
        await _settle(tester);
        if (find.byType(ForgotPasswordScreen).evaluate().isNotEmpty) {
          await shots.capture(tester, '32_forgot_password');
          await _popRoute(tester);
        }
      }

      // "Create account" sits below the fold on a 390x844 viewport.
      await _scrollBy(tester, -400);
      await _settle(tester);
      await _tapWhenVisible(tester, find.text('Create account'));
      await _settle(tester);
      if (find.byType(SignupScreen).evaluate().isNotEmpty) {
        await shots.capture(tester, '33_signup');
        await _scrollBy(tester, -700);
        await _settle(tester);
        await shots.capture(tester, '34_signup_scrolled');
      }
    }
    await _popRoute(tester);
    await _dismissOverlays(tester);

    // ---- Empty states ----------------------------------------------------
    // The providers fetched at boot, so swapping the adapter alone is not
    // enough; refetch explicitly to pull the empty payloads.
    await installFixtures(
      routeOverrides: <String, dynamic>{
        '/cart': AppFixtures.emptyCartPayload(),
        '/wishlist': <String, dynamic>{'success': true, 'data': <dynamic>[]},
      },
    );

    final context = tester.element(find.byType(MainNavigationScreen));
    await context.read<CartProvider>().fetchCart();
    await context.read<WishlistProvider>().fetchWishlist();
    await _settle(tester);

    await _tapNav(tester, 'Bag');
    await _settle(tester);
    expect(find.text('Your bag is empty'), findsOneWidget);
    await shots.capture(tester, '35_cart_empty');

    await _tapNav(tester, 'Wishlist');
    await _settle(tester);
    expect(find.text('Your wishlist is empty'), findsOneWidget);
    await shots.capture(tester, '36_wishlist_empty');

    // Guest order history is gated behind sign-in.
    await _push(tester, const OrdersScreen());
    await _settle(tester);
    if (find.byType(OrdersScreen).evaluate().isNotEmpty) {
      await shots.capture(tester, '30_orders_guest_gate');
    }
    await _popRoute(tester);

    // ---- Order detail: loading skeleton, then error state ----------------
    // A delayed fixture freezes the shimmer skeleton long enough to grab it;
    // an unparsable payload leaves the screen on its retryable error state.
    installApiAdapter(<String, dynamic>{
      ...AppFixtures.routes(),
      '/cart': AppFixtures.emptyCartPayload(),
      '/wishlist': <String, dynamic>{'success': true, 'data': <dynamic>[]},
      '/orders/1042': () => Future<dynamic>.delayed(
        const Duration(seconds: 3),
        AppFixtures.orderDetailPayload,
      ),
    });

    await _push(tester, const OrderDetailScreen(orderId: '1042'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Order #1042'), findsOneWidget);
    expect(find.text('Something went wrong'), findsNothing);
    await shots.captureImmediately(tester, '37_order_detail_loading');
    await tester.pump(const Duration(seconds: 4));
    await _settle(tester);
    expect(
      find.textContaining('Order #'),
      findsOneWidget,
      reason: 'the delayed fixture must resolve to the loaded order',
    );
    await _popRoute(tester);

    installApiAdapter(<String, dynamic>{
      ...AppFixtures.routes(),
      '/cart': AppFixtures.emptyCartPayload(),
      '/wishlist': <String, dynamic>{'success': true, 'data': <dynamic>[]},
      '/orders/9999': <String, dynamic>{'data': 'unavailable'},
    });

    await _push(tester, const OrderDetailScreen(orderId: '9999'));
    await _settle(tester);
    expect(find.text('Something went wrong'), findsOneWidget);
    await shots.capture(tester, '38_order_detail_error');
    await _popRoute(tester);

    await ScreenshotApp.disposeTree(tester);

    // ignore: avoid_print
    print(
      'CAPTURED ${shots.written.length} frames:\n  ${shots.written.join('\n  ')}',
    );
  });
}

/// Drains pending frames, timers and image decoding.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _dismissOverlays(WidgetTester tester) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
  while (navigator.canPop()) {
    navigator.pop();
    await tester.pump();
  }
  await _settle(tester);
}

Future<void> _scrollBy(WidgetTester tester, double dy) async {
  final scrollables = find.byType(Scrollable);
  if (scrollables.evaluate().isEmpty) return;
  await tester.drag(scrollables.first, Offset(0, dy), warnIfMissed: false);
  await tester.pump();
}

Future<void> _tapNav(WidgetTester tester, String label) async {
  await _dismissOverlays(tester);
  final target = find.text(label);
  if (target.evaluate().isEmpty) return;
  await tester.tap(target.last, warnIfMissed: false);
  await tester.pump();
}

Future<void> _openDrawer(WidgetTester tester) async {
  await _dismissOverlays(tester);
  final menu = find.byIcon(Icons.menu_rounded).first;
  if (menu.evaluate().isNotEmpty) {
    await tester.tap(menu, warnIfMissed: false);
    await tester.pump();
    await _settle(tester);
  }
}

/// Pushes [screen] onto the app's navigator.
///
/// Used for presentational screens whose drawer entry sits below the scroll
/// fold, so a tap would be unreliable while the captured frame is identical.
Future<void> _push(WidgetTester tester, Widget screen) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
  navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _tapWhenVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) return;
  await tester.ensureVisible(finder.first);
  await tester.pump();
  await tester.tap(finder.first, warnIfMissed: false);
  await tester.pump();
}

Future<void> _popRoute(WidgetTester tester) async {
  final back = find.byType(BackButton);
  if (back.evaluate().isNotEmpty) {
    await tester.tap(back.first, warnIfMissed: false);
  } else {
    // `Finder.first` throws on an empty match, so the guard has to come first.
    final icons = find.byType(IconButton);
    if (icons.evaluate().isNotEmpty) {
      await tester.tap(icons.first, warnIfMissed: false);
    }
  }
  await _settle(tester);
}
