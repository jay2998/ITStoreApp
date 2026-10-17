import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/screens/auth/login_screen.dart';
import 'package:e_commerce_app/screens/auth/signup_screen.dart';
import 'package:e_commerce_app/screens/checkout/checkout_screen.dart';
import 'package:e_commerce_app/screens/checkout/order_success_screen.dart';
import 'package:e_commerce_app/screens/orders/order_detail_screen.dart';
import 'package:e_commerce_app/screens/orders/orders_screen.dart';
import 'package:e_commerce_app/screens/profile/profile_screen.dart';
import 'package:e_commerce_app/screens/splash/splash_screen.dart';

import 'support/app_test_harness.dart';
import 'support/screenshot_harness.dart';

/// Boots the real app against fixtures and walks the shopper journey from the
/// splash screen through to a placed order, capturing every screen on the way.
///
/// Uses the live binding (not the default fake-async one) because
/// `CachedNetworkImage` performs real HTTP and file IO for its cache.
void main() {
  LiveTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture: full shopper journey', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await installFixtures();

    ScreenshotApp.applyPhoneViewport(tester);
    final shots = ScreenshotWriter('app');

    // ---- 01 Splash -------------------------------------------------------
    await tester.pumpWidget(ScreenshotApp.app);
    // Advance far enough for the 800ms reveal to finish, but stay inside the
    // 1800ms bootstrap window so the splash is still on screen.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(SplashScreen), findsOneWidget);
    await shots.captureImmediately(tester, '01_splash');

    // ---- 02 Home ---------------------------------------------------------
    await tester.pump(const Duration(seconds: 2));
    await _settle(tester);
    await shots.capture(tester, '02_home');

    // ---- 03/04 Home, scrolled -------------------------------------------
    await _scrollBy(tester, -700);
    await _settle(tester);
    await shots.capture(tester, '03_home_collections');

    await _scrollBy(tester, -900);
    await _settle(tester);
    await shots.capture(tester, '04_home_reviews');

    await _scrollBy(tester, -900);
    await _settle(tester);
    await shots.capture(tester, '05_home_footer');

    // ---- 06 Drawer -------------------------------------------------------
    await _scrollBy(tester, 2600);
    await _settle(tester);
    final menu = find.byIcon(Icons.menu_rounded).first;
    if (menu.evaluate().isNotEmpty) {
      await tester.tap(menu);
      await _settle(tester);
      await shots.capture(tester, '06_drawer');
      await _closeDrawer(tester);
    }

    // ---- 07 Shop ---------------------------------------------------------
    await _tapNav(tester, 'Shop');
    await _settle(tester);
    await shots.capture(tester, '07_shop');

    await _scrollBy(tester, -800);
    await _settle(tester);
    await shots.capture(tester, '08_shop_grid');

    // ---- 09/10 Product detail --------------------------------------------
    await _scrollBy(tester, 1000);
    await _settle(tester);
    await _tapWhenVisible(tester, find.text('Samsung Galaxy S24 Ultra').first);
    await _settle(tester);

    await shots.capture(tester, '09_product_detail');

    await _scrollBy(tester, -700);
    await _settle(tester);
    await shots.capture(tester, '10_product_detail_specs');

    // ---- 10b Reviews tab --------------------------------------------------
    await _tapWhenVisible(tester, find.textContaining('Reviews'));
    await _settle(tester);
    expect(find.text('Write a review'), findsOneWidget);
    expect(find.text('No reviews yet'), findsNothing);
    await shots.capture(tester, '10b_product_detail_reviews');

    await _popRoute(tester);

    // ---- 11 Wishlist -----------------------------------------------------
    await _tapNav(tester, 'Wishlist');
    await _settle(tester);
    await shots.capture(tester, '11_wishlist');

    // ---- 12/13 Cart ------------------------------------------------------
    await _tapNav(tester, 'Bag');
    await _settle(tester);
    await shots.capture(tester, '12_cart');

    await _scrollBy(tester, -700);
    await _settle(tester);
    await shots.capture(tester, '13_cart_summary');

    // ---- 14 Checkout -----------------------------------------------------
    await _scrollBy(tester, 900);
    await _settle(tester);
    await _tapWhenVisible(tester, find.text('Checkout').first);
    await _settle(tester);

    if (find.byType(CheckoutScreen).evaluate().isNotEmpty) {
      await shots.capture(tester, '14_checkout');

      await _fillCheckout(tester);
      await _settle(tester);
      await shots.capture(tester, '15_checkout_filled');

      await _scrollBy(tester, -900);
      await _settle(tester);
      await shots.capture(tester, '16_checkout_address_scrolled');

      // ---- Step 2 Payment --------------------------------------------------
      await _tapWhenVisible(tester, find.text('Continue to payment'));
      await _settle(tester);
      await shots.capture(tester, '17_checkout_payment');

      // ---- Step 3 Review ---------------------------------------------------
      await _tapWhenVisible(tester, find.text('Continue to review'));
      await _settle(tester);
      await shots.capture(tester, '18_checkout_review');

      // ---- Order placed ---------------------------------------------------
      await _tapWhenVisible(tester, find.textContaining('Place order'));
      await _settle(tester);
      await _settle(tester);
      if (find.byType(OrderSuccessScreen).evaluate().isNotEmpty) {
        await shots.capture(tester, '19_order_success');
      }
    }

    // ---- Profile (guest), then signed in ----------------------------------
    await _tapNav(tester, 'Profile');
    await _settle(tester);
    await shots.capture(tester, '21_profile_guest');

    // The guest card offers two buttons: 'Sign in' opens LoginScreen,
    // 'Register' opens SignupScreen.
    await _tapWhenVisible(tester, find.text('Sign in'));
    await _settle(tester);
    if (find.byType(LoginScreen).evaluate().isNotEmpty) {
      await shots.capture(tester, '19_login');
    }
    await _popRoute(tester);

    // Capture the sign-up screen from the guest profile flow.
    await _tapWhenVisible(tester, find.text('Register'));
    await _settle(tester);
    if (find.byType(SignupScreen).evaluate().isNotEmpty) {
      await shots.capture(tester, '20_signup');
    }
    await _popRoute(tester);

    // Authenticate through the shared AuthProvider so the profile capture
    // shows the signed-in card, not the guest prompt. The token is written to
    // storage first because `AuthProvider.isAuthenticated` requires both.
    final auth = Provider.of<AuthProvider>(
      tester.element(find.byType(MaterialApp).first),
      listen: false,
    );
    await StorageService.setToken('journey.jwt.token');
    await StorageService.saveUserJson(
      '{"id":88,"first_name":"Zeeshan","last_name":"Tahir",'
      '"email":"zeeshan@example.com","phone":"03001234567"}',
    );
    await auth.fetchProfile();
    expect(auth.isAuthenticated, isTrue, reason: 'fake auth must be live');
    await _settle(tester);
    await _tapNav(tester, 'Profile');
    await _settle(tester);
    if (find.byType(ProfileScreen).evaluate().isNotEmpty) {
      final scrollableState = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(ProfileScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      scrollableState.position.jumpTo(0);
      await _settle(tester);
      await shots.capture(tester, '20_profile_signed_in');

      await _scrollBy(tester, -500);
      await _settle(tester);
      await shots.capture(tester, '20b_profile_signed_in_scrolled');

      scrollableState.position.jumpTo(0);
      await _settle(tester);
    }

    // ---- Orders ----------------------------------------------------------
    await _tapWhenVisible(tester, find.text('Orders'));
    await _settle(tester);
    if (find.byType(OrdersScreen).evaluate().isNotEmpty) {
      await shots.capture(tester, '21_orders');

      await _scrollBy(tester, -600);
      await _settle(tester);
      await shots.capture(tester, '22_orders_scrolled');

      await _scrollBy(tester, 800);
      await _settle(tester);
      await _tapWhenVisible(tester, find.textContaining('Order #').first);
      await _settle(tester);
      if (find.byType(OrderDetailScreen).evaluate().isNotEmpty) {
        await shots.capture(tester, '23_order_detail');

        await _scrollBy(tester, -800);
        await _settle(tester);
        await shots.capture(tester, '24_order_detail_items');
      }
    }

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

/// Closes any open bottom sheet, dialog or drawer.
///
/// Sheets opened by a stray tap otherwise cover the screen and swallow every
/// later tap, which silently truncates the capture run.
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

/// Taps a bottom navigation destination by its visible label.
Future<void> _tapNav(WidgetTester tester, String label) async {
  await _dismissOverlays(tester);
  final target = find.text(label);
  if (target.evaluate().isEmpty) return;
  await tester.tap(target.last, warnIfMissed: false);
  // Not pumpAndSettle: the shell keeps a carousel and shimmer ticking, so it
  // never reaches a quiescent frame.
  await _settle(tester);
}

/// Scrolls [finder] into view inside its nearest scrollable, then taps it.
Future<void> _tapWhenVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) return;
  await tester.ensureVisible(finder.first);
  await tester.pump();
  await tester.tap(finder.first, warnIfMissed: false);
  await tester.pump();
}

/// Fills the checkout address and contact form.
///
/// Fields are matched by hint text, which `CustomTextField` forwards to the
/// underlying `TextFormField`; the visible label is a sibling `Text`.
Future<void> _fillCheckout(WidgetTester tester) async {
  Future<void> enter(String hint, String value) async {
    final field = find.widgetWithText(TextFormField, hint);
    if (field.evaluate().isEmpty) return;
    await tester.enterText(field.first, value);
    await tester.pump();
  }

  await enter('Zeeshan Tahir', 'Zeeshan Tahir');
  await enter('Email', 'zeeshan@example.com');
  await enter('03XX XXXXXXX', '03001234567');
  await enter('House #, Street, Area', 'House 42, Street 7, Gulberg III');
  await enter('City', 'Lahore');
  await enter('54000', '54660');
}

/// Pops the current route via the app bar back button when present.
Future<void> _popRoute(WidgetTester tester) async {
  final back = find.byType(BackButton);
  if (back.evaluate().isNotEmpty) {
    await tester.tap(back.first, warnIfMissed: false);
  } else {
    // Product detail draws its own back control, which is a tooltipped
    // tappable rather than a BackButton or a plain IconButton.
    final labelled = find.byTooltip('Back');
    if (labelled.evaluate().isNotEmpty) {
      await tester.tap(labelled.first, warnIfMissed: false);
    } else {
      // AuthScaffold's top bar back control.
      final goBack = find.byTooltip('Go back');
      if (goBack.evaluate().isNotEmpty) {
        await tester.tap(goBack.first, warnIfMissed: false);
      } else {
        final icon = find.byType(IconButton);
        if (icon.evaluate().isNotEmpty) {
          await tester.tap(icon.first, warnIfMissed: false);
        }
      }
    }
  }
  await _settle(tester);
}

/// Dismisses the navigation drawer by tapping the scrim.
Future<void> _closeDrawer(WidgetTester tester) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
  navigator.pop();
  await _settle(tester);
}
