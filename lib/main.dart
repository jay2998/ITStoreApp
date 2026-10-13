import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/services/storage_service.dart';
import 'core/session/auth_cart_coordinator.dart';
import 'core/session/session_expiry_observer.dart';
import 'core/session/session_expiry_ui.dart';
import 'core/utils/jwt_expiry.dart';
import 'models/user_model.dart';
import 'providers/auth_provider.dart';
import 'providers/product_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/wishlist_provider.dart';
import 'providers/checkout_provider.dart';
import 'providers/order_provider.dart';
import 'providers/cms_provider.dart';
import 'screens/splash/splash_screen.dart';
import 'theme/app_style_guide_screen.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Storage Service (SharedPreferences & guest UUID)
  await StorageService.init();

  // A token whose exp claim has passed is not a session: clear it
  // silently at startup (no snack-bar - there is no live session to end).
  if (JwtExpiry.isExpired(StorageService.getToken()) == true) {
    await StorageService.clearSession();
  }

  // Set status bar icons to dark for luxury white background
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(const ItStoreApp());
}

class ItStoreApp extends StatelessWidget {
  const ItStoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ProductProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => WishlistProvider()),
        ChangeNotifierProvider(create: (_) => CheckoutProvider()),
        ChangeNotifierProvider(create: (_) => OrderProvider()),
        ChangeNotifierProvider(create: (_) => CmsProvider()),
      ],
      child: Builder(
        builder: (context) {
          // Wire the guest-cart merge coordinator into the auth
          // provider once the cart and product providers exist.
          final auth = context.read<AuthProvider>();
          final cart = context.read<CartProvider>();
          final products = context.read<ProductProvider>();
          auth.cartCoordinator = AuthCartCoordinator(
            cart: cart,
            products: products,
          );

          // Retry any pending guest-cart merge for the signed-in
          // user at app start (e.g. after an interrupted merge).
          final userJson = StorageService.getUserJson();
          if (userJson != null) {
            try {
              final user = UserModel.fromJsonString(userJson);
              if (user.id != null) {
                unawaited(
                  auth.cartCoordinator!.processPendingAtStartup(user.id),
                );
              }
            } catch (_) {}
          }

          return MaterialApp(
            title: 'IT Store',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.system,
            scaffoldMessengerKey: rootScaffoldMessengerKey,
            navigatorKey: rootNavigatorKey,
            // Letterbox wide screens so content never stretches past a comfortable
            // reading measure (tablets, desktop windows, landscape phones).
            // SessionExpiryObserver re-checks the stored token on every resume.
            builder: (context, child) => SessionExpiryObserver(
              child: ColoredBox(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: child,
                  ),
                ),
              ),
            ),
            home: kDebugMode && const bool.fromEnvironment('APP_STYLE_GUIDE')
                ? const AppStyleGuideScreen()
                : const SplashScreen(),
          );
        },
      ),
    );
  }
}
