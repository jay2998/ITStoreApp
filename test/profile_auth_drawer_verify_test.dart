import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/cms_provider.dart';
import 'package:e_commerce_app/providers/order_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/screens/auth/forgot_password_screen.dart';
import 'package:e_commerce_app/screens/auth/login_screen.dart';
import 'package:e_commerce_app/screens/info/contact_screen.dart';
import 'package:e_commerce_app/screens/orders/orders_screen.dart';
import 'package:e_commerce_app/screens/profile/profile_screen.dart';
import 'package:e_commerce_app/theme/app_colors.dart';
import 'package:e_commerce_app/theme/app_spacing.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/common/app_top_bar.dart';
import 'package:e_commerce_app/widgets/common/skeleton_box.dart';
import 'package:e_commerce_app/widgets/navigation/app_drawer.dart';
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

/// Fixture categories, in the order the drawer lists them.
const List<String> kCategories = <String>[
  'Laptops',
  'Smartphones',
  'Gaming',
  'Audio',
  'Cameras',
];

Future<void> _settle(WidgetTester tester, {int rounds = 14}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Rect _rect(WidgetTester tester, Finder f) {
  final box = tester.renderObject<RenderBox>(f);
  return box.localToGlobal(Offset.zero) & box.size;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    // StorageService caches its SharedPreferences instance, so a token written
    // by one test would otherwise leak into the next.
    await StorageService.clearSession();
    await installFixtures();
  });

  /// Signs in by seeding the same storage the provider restores from.
  Future<void> signIn() async {
    await StorageService.setToken('test-token');
    await StorageService.saveUserJson(
      '{"id":1,"first_name":"Zeeshan","last_name":"Tahir",'
      '"email":"zeeshan@example.com","phone":"03001234567"}',
    );
  }

  for (final size in kTargets) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    Future<void> pump(WidgetTester tester, Widget child) async {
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
          child: child,
        ),
      );
      await _settle(tester);
    }

    Widget providers(Widget child, {AuthProvider? auth}) => MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth ?? AuthProvider(),
        ),
        ChangeNotifierProvider(create: (_) => ProductProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => WishlistProvider()),
        ChangeNotifierProvider(create: (_) => CmsProvider()),
        ChangeNotifierProvider(create: (_) => OrderProvider()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: child,
      ),
    );

    // ─── Item 1 + 3: profile settings group ────────────────────────────

    testWidgets('profile settings group at $label', (tester) async {
      await pump(tester, providers(const ProfileScreen()));

      // Renamed section label (rendered uppercase by the badge style).
      expect(find.text('HELP & INFORMATION'), findsOneWidget);
      expect(find.text('IT STORE'), findsNothing);

      // Dividers inset 16 on both sides, never reaching a card edge.
      final dividers = find.descendant(
        of: find.byType(ProfileScreen),
        matching: find.byType(Divider),
      );
      expect(dividers, findsNWidgets(2));
      for (final e in dividers.evaluate()) {
        final d = tester.widget<Divider>(find.byWidget(e.widget));
        expect(d.indent, AppSpacing.base, reason: 'divider left inset');
        expect(d.endIndent, AppSpacing.base, reason: 'divider right inset');
      }

      // Every row's chevron: same icon, same size, same slot.
      final chevrons = find.byIcon(Icons.chevron_right_rounded);
      expect(chevrons, findsNWidgets(3));
      final rects = chevrons.evaluate().map((e) {
        final box = e.findRenderObject()! as RenderBox;
        return box.localToGlobal(Offset.zero) & box.size;
      }).toList();
      expect(rects.map((r) => r.width).toSet().length, 1);
      expect(rects.map((r) => r.height).toSet().length, 1);
      for (final r in rects) {
        expect(r.width, 20);
        expect(r.height, 20);
      }
      // Same right edge and same height on every row.
      expect(rects.map((r) => r.right).toSet().length, 1);
      expect(rects.map((r) => r.top).toSet().length, 3);

      // Decorative chevron is hidden from screen readers; the row is labelled.
      for (final title in <String>[
        'About IT Store',
        'Contact us',
        'Help & FAQ',
      ]) {
        expect(find.bySemanticsLabel(title), findsWidgets, reason: title);
        final excluded = find.ancestor(
          of: find.byIcon(Icons.chevron_right_rounded),
          matching: find.byType(ExcludeSemantics),
        );
        expect(excluded, findsNWidgets(3));
      }

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    // ─── Item 2: token without a loaded profile ─────────────────────────

    testWidgets('profile shows a skeleton while the profile loads at $label', (
      tester,
    ) async {
      await StorageService.setToken('test-token');
      await pump(tester, providers(const ProfileScreen()));

      // Token present but no user loaded: never the guest "Sign in" card.
      expect(find.byType(SkeletonBox), findsWidgets);
      expect(find.text('Sign in to IT Store'), findsNothing);
      expect(find.text('Register'), findsNothing);

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    testWidgets('profile shows the guest card with no token at $label', (
      tester,
    ) async {
      await pump(tester, providers(const ProfileScreen()));

      expect(find.text('Sign in to IT Store'), findsOneWidget);
      expect(find.byType(SkeletonBox), findsNothing);

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    // ─── Item 4: auth heading and spacing ───────────────────────────────

    for (final entry in <(String, Widget, String, String)>[
      ('Login', const LoginScreen(), 'Welcome', 'back'),
      ('Reset password', const ForgotPasswordScreen(), 'Reset', 'password'),
    ]) {
      testWidgets('${entry.$1} heading and spacing at $label', (tester) async {
        await pump(tester, providers(entry.$2));

        // Two-weight heading: light lead line, bold trail line.
        final lead = tester.widget<Text>(find.text(entry.$3));
        final trail = tester.widget<Text>(find.text(entry.$4));
        expect(lead.style?.fontWeight, FontWeight.w400);
        expect(trail.style?.fontWeight, FontWeight.w700);

        // Two stacked lines, both left aligned.
        final backRow = _rect(tester, find.byTooltip('Go back'));
        final leadRect = _rect(tester, find.text(entry.$3));
        final trailRect = _rect(tester, find.text(entry.$4));

        // 24dp between the back button row and the heading.
        expect(leadRect.top - backRow.bottom, closeTo(AppSpacing.xl, 1.0));
        expect(trailRect.left, closeTo(leadRect.left, 0.5));

        // One alignment: heading, subtitle and the first field share a left edge.
        final subtitle = find.text(
          entry.$1 == 'Login'
              ? 'Sign in to track orders and manage your saved items.'
              : 'Enter your email and we will send you a reset link.',
        );
        expect(subtitle, findsOneWidget);
        expect(_rect(tester, subtitle).left, closeTo(leadRect.left, 0.5));

        expect(tester.takeException(), isNull);
        await ScreenshotApp.disposeTree(tester);
      });
    }

    testWidgets('reset password matches login structure at $label', (
      tester,
    ) async {
      await pump(tester, providers(const ForgotPasswordScreen()));

      // The decorative icon is gone, so the screen shares Login's single
      // left-aligned column with the same 24dp under the back button.
      expect(
        find.byType(Icon),
        isNot(find.byIcon(Icons.mark_email_unread_outlined)),
      );
      final backRow = _rect(tester, find.byTooltip('Go back'));
      final leadRect = _rect(tester, find.text('Reset'));
      expect(leadRect.top - backRow.bottom, closeTo(AppSpacing.xl, 1.0));

      final field = find.widgetWithText(TextFormField, 'name@example.com');
      expect(
        _rect(tester, field).left,
        closeTo(leadRect.left, 1.0),
        reason: 'form aligns with the heading at $label',
      );

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    // ─── Item 5: drawer ─────────────────────────────────────────────────

    testWidgets('drawer lists categories above the pinned button at $label', (
      tester,
    ) async {
      await pump(
        tester,
        providers(
          Scaffold(
            drawer: AppDrawer(onNavigateTab: (_) {}),
            appBar: AppTopBar(showDrawerButton: true),
            body: const SizedBox.shrink(),
          ),
        ),
      );

      await tester.tap(find.bySemanticsLabel('Open menu'));
      await _settle(tester, rounds: 12);
      await tester.pump(const Duration(milliseconds: 400));

      // Categories live in an Expanded list above the pinned Sign in button.
      final list = find.descendant(
        of: find.byType(AppDrawer),
        matching: find.byType(ListView),
      );
      expect(list, findsOneWidget);
      final listRect = _rect(tester, list);
      final signInRect = _rect(tester, find.text('Sign in'));
      expect(listRect.bottom, lessThanOrEqualTo(signInRect.top));

      var visible = 0;
      for (final name in kCategories) {
        final f = find.text(name);
        if (f.evaluate().isEmpty) continue;
        final r = _rect(tester, f.first);
        if (r.top >= listRect.top && r.bottom <= listRect.bottom) visible++;
      }
      expect(
        visible,
        greaterThanOrEqualTo(4),
        reason: 'only $visible categories visible at $label',
      );

      // No duplicate control titles inside the drawer.
      final seen = <String, int>{};
      for (final e
          in find
              .descendant(
                of: find.byType(AppDrawer),
                matching: find.byType(Text),
              )
              .evaluate()) {
        final d = (e.widget as Text).data;
        if (d == null || d.length < 3) continue;
        seen[d] = (seen[d] ?? 0) + 1;
      }
      expect(
        seen.entries.where((e) => e.value > 1).map((e) => e.key).toList(),
        isEmpty,
        reason: 'duplicate drawer controls at $label',
      );

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    // ─── Item 6: order status pills ─────────────────────────────────────

    testWidgets('order status pills differ by icon and fill at $label', (
      tester,
    ) async {
      await signIn();
      final signedIn = AuthProvider();
      await pump(tester, providers(const OrdersScreen(), auth: signedIn));
      await _settle(tester, rounds: 20);

      // Anchored on the order card each status belongs to, because the list is
      // virtualised on short screens and "Delivered"/"Cancelled" are also
      // filter chip labels.
      const expectedByOrder = <(String, String, IconData, Color, Color)>[
        (
          'Order #1031',
          'Pending',
          Icons.schedule_rounded,
          AppColors.tint,
          AppColors.primary,
        ),
        (
          'Order #1042',
          'Shipped',
          Icons.local_shipping_outlined,
          AppColors.tint,
          AppColors.primary,
        ),
        (
          'Order #1039',
          'Delivered',
          Icons.check_circle_rounded,
          AppColors.primary,
          AppColors.onPrimary,
        ),
        (
          'Order #1027',
          'Cancelled',
          Icons.cancel_rounded,
          AppColors.errorBg,
          AppColors.error,
        ),
      ];

      final scrollView = find.byType(CustomScrollView);
      for (final expected in expectedByOrder) {
        for (
          var i = 0;
          i < 8 && find.text(expected.$1).evaluate().isEmpty;
          i++
        ) {
          await tester.drag(scrollView, const Offset(0, -200));
          await tester.pump(const Duration(milliseconds: 80));
        }
        expect(
          find.text(expected.$1),
          findsOneWidget,
          reason: '${expected.$2} card at $label',
        );
        await tester.pump(const Duration(milliseconds: 120));

        final card = find
            .ancestor(
              of: find.text(expected.$1),
              matching: find.byType(Material),
            )
            .first;
        final icon = find.descendant(
          of: card,
          matching: find.byIcon(expected.$3),
        );
        expect(icon, findsOneWidget, reason: '${expected.$2} icon');

        final pill = find
            .ancestor(of: icon.first, matching: find.byType(Container))
            .first;
        final decoration =
            tester.widget<Container>(pill).decoration! as BoxDecoration;
        expect(decoration.color, expected.$4, reason: '${expected.$2} ground');
        expect(
          decoration.borderRadius,
          BorderRadius.circular(999),
          reason: '${expected.$2} pill shape',
        );

        final pillText = find.descendant(
          of: pill,
          matching: find.text(expected.$2),
        );
        expect(pillText, findsOneWidget, reason: expected.$2);
        expect(
          tester.widget<Text>(pillText.first).style?.color,
          expected.$5,
          reason: '${expected.$2} ink',
        );
      }

      expect(tester.takeException(), isNull);
      await ScreenshotApp.disposeTree(tester);
    });

    // ─── Item 7: contact mounted guard ──────────────────────────────────

    testWidgets('contact submit survives being disposed mid flight at $label', (
      tester,
    ) async {
      await pump(tester, providers(const ContactScreen()));
      await _settle(tester, rounds: 20);

      for (final entry in <(String, String)>[
        ('Zeeshan Tahir', 'Zeeshan Tahir'),
        ('name@example.com', 'name@example.com'),
        ('Order or product question', 'Order question'),
        ('How can we help?', 'Need help with an order'),
      ]) {
        await tester.enterText(
          find.widgetWithText(TextFormField, entry.$1),
          entry.$2,
        );
      }
      await tester.pump();

      await tester.tap(find.text('Send message'));
      await tester.pump();

      // Tear the screen down before the request resolves.
      await tester.pumpWidget(const SizedBox.shrink());
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(
        tester.takeException(),
        isNull,
        reason: 'setState ran after dispose at $label',
      );
      await ScreenshotApp.disposeTree(tester);
    });
  }
}
