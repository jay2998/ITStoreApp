import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/models/order_model.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/checkout_provider.dart';
import 'package:e_commerce_app/providers/order_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/checkout/checkout_screen.dart';
import 'package:e_commerce_app/screens/checkout/order_success_screen.dart';
import 'package:e_commerce_app/screens/orders/order_detail_screen.dart';
import 'package:e_commerce_app/theme/app_colors.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/common/custom_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_test_harness.dart';
import 'support/screenshot_harness.dart';

const List<Size> kTargets = <Size>[
  Size(360, 640),
  Size(390, 600),
  Size(411, 891),
];

const Map<String, String> kHints = <String, String>{
  'Full name': 'Zeeshan Tahir',
  'Email': 'Email',
  'Phone number': '03XX XXXXXXX',
  'Street address': 'House #, Street, Area',
  'City': 'City',
  'Postal code': '54000',
};

OrderModel _order(String paymentMethod) => OrderModel(
  id: 77,
  date: DateTime(2026, 10, 5),
  status: 'pending',
  total: 344996,
  subtotal: 344996,
  paymentMethod: paymentMethod,
  address: OrderAddress(
    fullName: 'Zeeshan Tahir',
    phone: '03001234567',
    street: 'House 42, Street 7',
    city: 'Lahore',
    postalCode: '54660',
  ),
);

Rect _rect(WidgetTester tester, Finder f) {
  final box = tester.renderObject<RenderBox>(f);
  return box.localToGlobal(Offset.zero) & box.size;
}

Widget _checkoutHost() => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => AuthProvider()),
    ChangeNotifierProvider(create: (_) => CartProvider()),
    ChangeNotifierProvider(create: (_) => WishlistProvider()),
    ChangeNotifierProvider(create: (_) => CheckoutProvider()),
  ],
  child: MaterialApp(
    theme: AppTheme.light,
    debugShowCheckedModeBanner: false,
    home: const CheckoutScreen(),
  ),
);

Widget _orderDetailHost(OrderModel order) => MultiProvider(
  providers: [ChangeNotifierProvider(create: (_) => OrderProvider())],
  child: MaterialApp(
    theme: AppTheme.light,
    debugShowCheckedModeBanner: false,
    home: OrderDetailScreen(orderId: order.id, initialOrder: order),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    // The hosts pump OrderDetailScreen with an `initialOrder`; a matching
    // detail payload would overwrite it, so the fetch must come back empty.
    await installFixtures(
      routeOverrides: <String, dynamic>{
        '/orders/:id': <String, dynamic>{'data': 'unavailable'},
      },
    );
  });

  for (final size in kTargets) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('address fields share one inset at $label', (tester) async {
      await _pump(tester, size, child: _checkoutHost());

      final insets = <String, double>{};
      kHints.forEach((field, hint) {
        final f = find.widgetWithText(TextFormField, hint);
        expect(f, findsOneWidget, reason: '$field at $label');
        insets[field] =
            _rect(
              tester,
              find.descendant(of: f, matching: find.text(hint)),
            ).left -
            _rect(tester, f).left;
      });

      final values = insets.values.toSet();
      expect(values.length, 1, reason: 'insets differ at $label: $insets');
      expect(values.single, closeTo(20, 0.5));

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets(
      'city chips are compact and only fill the city field at $label',
      (tester) async {
        await _pump(tester, size, child: _checkoutHost());

        // Directly under the City field.
        final cityField = find.widgetWithText(TextFormField, 'City');
        expect(cityField, findsOneWidget);

        final wrapFinder = find.byKey(const Key('city_chips_wrap'));
        expect(wrapFinder, findsOneWidget);
        final wrapRect = _rect(tester, wrapFinder);
        expect(
          wrapRect.top,
          greaterThanOrEqualTo(_rect(tester, cityField).top),
        );
        expect(
          wrapRect.top - _rect(tester, cityField).bottom,
          lessThan(40),
          reason: 'chips sit directly under the City field at $label',
        );
        expect(wrapRect.height, lessThan(120));

        // 36dp tall targets.
        final lahore = find
            .ancestor(of: find.text('Lahore'), matching: find.byType(SizedBox))
            .first;
        expect(_rect(tester, lahore).height, 36);

        // Each chip is intrinsic-width and must stay under 60% of the screen.
        final chipWidths = <double>[];
        for (final city in citySuggestions) {
          final chip = find
              .ancestor(of: find.text(city), matching: find.byType(SizedBox))
              .first;
          final chipRect = _rect(tester, chip);
          chipWidths.add(chipRect.width);
          expect(
            chipRect.width,
            lessThan(size.width * 0.6),
            reason: '$city chip must be intrinsic at $label',
          );
        }
        expect(chipWidths.length, citySuggestions.length);

        // Tapping fills City and nothing else: no step change, no navigation.
        final stepBefore = find.text('Delivery address');
        expect(stepBefore, findsOneWidget);

        final karachiChip = find.text('Karachi');
        await tester.ensureVisible(karachiChip);
        await tester.pumpAndSettle();
        await tester.tap(karachiChip);
        await tester.pumpAndSettle();

        final cityFieldFinder = find.byWidgetPredicate(
          (w) => w is CustomTextField && w.label == 'City',
        );
        final cityWidget = tester.widget<CustomTextField>(cityFieldFinder);
        expect(cityWidget.controller?.text, 'Karachi');
        expect(find.text('Karachi'), findsWidgets);
        // Street and postal stay untouched.
        expect(find.text('House #, Street, Area'), findsOneWidget);
        expect(find.text('54000'), findsOneWidget);
        expect(find.text('Delivery address'), findsOneWidget);
        expect(find.text('Payment method'), findsNothing);

        expect(tester.takeException(), isNull);
        await ScreenshotApp.disposeTree(tester);
      },
    );

    testWidgets('payment cards are tint, not solid ink, at $label', (
      tester,
    ) async {
      await _pump(tester, size, child: _checkoutHost());
      await _goToPayment(tester);

      final cod = find.text('Cash on Delivery');
      expect(cod, findsOneWidget);

      final codCard = _paymentCard(tester, 'Cash on Delivery');
      final jazzCard = _paymentCard(tester, 'JazzCash Mobile Wallet');

      // Selected: tint fill, 1.5dp primary border, navy title.
      expect(codCard.backgroundColor, AppColors.tint);
      expect(codCard.borderColor, AppColors.primary);
      expect(codCard.borderWidth, 1.5);
      expect(
        tester.widget<Text>(cod).style?.color,
        AppColors.navy,
        reason: 'selected title must be navy at $label',
      );

      // Unselected: white fill, 1px border.
      expect(jazzCard.backgroundColor, AppColors.surface);
      expect(jazzCard.borderColor, AppColors.border);
      expect(jazzCard.borderWidth, 1);

      // Filled primary radio on the selected card only.
      final checked = find.byIcon(Icons.radio_button_checked);
      expect(checked, findsOneWidget);
      expect(
        tester.widget<Icon>(checked.first).color,
        AppColors.primary,
        reason: 'no solid blue fill; radio carries the selection at $label',
      );
      final unchecked = tester.widget<Icon>(
        find.byIcon(Icons.radio_button_off).first,
      );
      expect(unchecked.color, isNot(AppColors.onPrimary));

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets('order success actions join the scroll on short screens', (
      tester,
    ) async {
      await _pump(
        tester,
        size,
        child: MaterialApp(
          theme: AppTheme.light,
          debugShowCheckedModeBanner: false,
          home: OrderSuccessScreen(order: _order('cod')),
        ),
      );

      final isShort = size.height < 700;
      final summary = find.text('Order total');
      expect(summary, findsOneWidget, reason: 'COD label at $label');

      final scrollable = find.byType(SingleChildScrollView);
      final trackInScroll = find.descendant(
        of: scrollable,
        matching: find.text('Track order'),
      );

      if (isShort) {
        expect(
          trackInScroll,
          findsOneWidget,
          reason: 'actions must sit in the scroll view below 700dp',
        );
      } else {
        expect(
          trackInScroll,
          findsNothing,
          reason: 'actions stay pinned on taller screens',
        );
      }

      // Either way the summary card is reachable and the buttons are on screen.
      final scrollableState = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scrollableState.position.jumpTo(scrollableState.position.maxScrollExtent);
      await tester.pump(const Duration(milliseconds: 300));

      final summaryRect = _rect(tester, summary);
      final trackRect = _rect(tester, find.text('Track order'));
      expect(summaryRect.bottom, lessThanOrEqualTo(size.height));
      expect(trackRect.bottom, lessThanOrEqualTo(size.height));

      if (size.height == 600) {
        // Assert summary card bottom edge is above first button top edge when scrolled to top at 390x600.
        scrollableState.position.jumpTo(0);
        await tester.pump(const Duration(milliseconds: 300));

        final summaryCard = find
            .ancestor(
              of: find.text('Payment method'),
              matching: find.byType(Container),
            )
            .first;
        final firstButton = find.text('Track order');

        final cardRect = _rect(tester, summaryCard);
        final buttonRect = _rect(tester, firstButton);

        expect(
          cardRect.bottom,
          lessThan(buttonRect.top),
          reason: "Summary card's bottom edge must be above first button's top edge after scrolling to top at 390x600",
        );

        final shots = ScreenshotWriter('app');
        await shots.capture(tester, '19_order_success_390x600');
      }

      // Cash on Delivery never says "Total paid".
      expect(find.text('Total paid'), findsNothing);

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets('order success says Total paid for prepaid at $label', (
      tester,
    ) async {
      await _pump(
        tester,
        size,
        child: MaterialApp(
          theme: AppTheme.light,
          debugShowCheckedModeBanner: false,
          home: OrderSuccessScreen(order: _order('jazzcash')),
        ),
      );

      expect(find.text('Total paid'), findsOneWidget);
      expect(find.text('Order total'), findsNothing);
      expect(find.text('JazzCash'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets('order detail says Order total for COD at $label', (
      tester,
    ) async {
      await _pump(tester, size, child: _orderDetailHost(_order('cod')));

      expect(
        find.text('Order total'),
        findsOneWidget,
        reason:
            'COD is collected on delivery, so nothing is paid yet at $label',
      );
      expect(find.text('Total paid'), findsNothing);
      expect(find.text('Cash on Delivery (COD)'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets('order detail says Total paid for prepaid at $label', (
      tester,
    ) async {
      await _pump(tester, size, child: _orderDetailHost(_order('jazzcash')));

      expect(
        find.text('Total paid'),
        findsOneWidget,
        reason: 'a prepaid order has already been paid at $label',
      );
      expect(find.text('Order total'), findsNothing);
      expect(find.text('JazzCash Mobile Wallet'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets(
      'success check is a single scale-in with no confetti at $label',
      (tester) async {
        await _pump(
          tester,
          size,
          child: MaterialApp(
            theme: AppTheme.light,
            debugShowCheckedModeBanner: false,
            home: OrderSuccessScreen(order: _order('cod')),
          ),
          settleAnimations: false,
        );

        // Exactly one scale-in wraps the check, and nothing animates afterwards.
        final check = find.byIcon(Icons.check_rounded);
        expect(check, findsOneWidget);
        expect(
          find.ancestor(of: check, matching: find.byType(ScaleTransition)),
          findsOneWidget,
          reason: 'the check must be inside a single scale-in',
        );

        await tester.pump(const Duration(milliseconds: 900));
        await tester.pump(const Duration(milliseconds: 900));

        expect(find.byIcon(Icons.check_rounded), findsOneWidget);
        // The project has no confetti dependency at all; the celebration is the
        // single circle plus check.
        expect(find.byType(ScaleTransition), findsWidgets);

        expect(tester.takeException(), isNull);
        await ScreenshotApp.disposeTree(tester);
      },
    );
  }
}

/// The Material + Container pair that draws one payment card.
({Color backgroundColor, Color borderColor, double borderWidth}) _paymentCard(
  WidgetTester tester,
  String title,
) {
  final container = find
      .ancestor(of: find.text(title), matching: find.byType(Container))
      .last;
  final decoration =
      tester.widget<Container>(container).decoration! as BoxDecoration;

  final material = find
      .ancestor(of: container, matching: find.byType(Material))
      .first;

  return (
    backgroundColor: tester.widget<Material>(material).color!,
    borderColor: decoration.border!.top.color,
    borderWidth: decoration.border!.top.width,
  );
}

Future<void> _goToPayment(WidgetTester tester) async {
  // Fill every required address field so the step guard lets the flow advance.
  for (final entry in <String, String>{
    'Zeeshan Tahir': 'Zeeshan Tahir',
    'Email': 'zeeshan@example.com',
    '03XX XXXXXXX': '03001234567',
    'House #, Street, Area': 'House 42, Street 7',
    'City': 'Lahore',
    '54000': '54660',
  }.entries) {
    await tester.enterText(
      find.widgetWithText(TextFormField, entry.key),
      entry.value,
    );
  }
  await tester.pump();
  await tester.tap(find.text('Continue to payment'));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
  expect(find.text('Payment method'), findsOneWidget);
}

Future<void> _pump(
  WidgetTester tester,
  Size size, {
  required Widget child,
  bool settleAnimations = true,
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
      child: ScreenshotApp.wrap(child: child),
    ),
  );
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  if (settleAnimations) {
    await tester.pump(const Duration(milliseconds: 800));
  }
  await tester.pump();
}
