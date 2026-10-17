import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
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
import 'core/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Every font weight the app uses is bundled in assets/fonts (google_fonts
  // resolves them by exact filename), so nothing should ever be fetched over
  // the network at runtime — a surprise fetch would also stall the first
  // frame on a cold connection.
  GoogleFonts.config.allowRuntimeFetching = false;

  // Initialize Storage Service (SharedPreferences & guest UUID)
  await StorageService.init();

  // A token whose exp claim has passed is not a session: clear it
  // silently at startup (no snack-bar - there is no live session to end).
  if (JwtExpiry.isExpired(StorageService.getToken()) == true) {
    await StorageService.clearSession();
  }

  runApp(const ItStoreApp());
}

class ItStoreApp extends StatefulWidget {
  const ItStoreApp({super.key});

  @override
  State<ItStoreApp> createState() => _ItStoreAppState();
}

class _ItStoreAppState extends State<ItStoreApp> {
  /// One-shot guard: the Builder below rebuilds on every theme or dependency
  /// change, and the startup wiring must only run once per app launch.
  bool _didRunStartup = false;

  /// Wires the guest-cart merge coordinator into the auth provider (once the
  /// cart and product providers exist) and retries any pending merge for the
  /// signed-in user (e.g. after an interrupted merge).
  void _runStartup(BuildContext context) {
    if (_didRunStartup) return;
    _didRunStartup = true;

    final auth = context.read<AuthProvider>();
    final cart = context.read<CartProvider>();
    final products = context.read<ProductProvider>();
    auth.cartCoordinator = AuthCartCoordinator(cart: cart, products: products);

    final userJson = StorageService.getUserJson();
    if (userJson == null) return;
    try {
      final user = UserModel.fromJsonString(userJson);
      if (user.id != null) {
        unawaited(
          auth.cartCoordinator!.processPendingAtStartup(user.id),
        );
      }
    } catch (error, stackTrace) {
      // Not fatal — the next launch retries — but never swallow it silently.
      debugPrint('Pending cart merge could not start: $error\n$stackTrace');
    }
  }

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
          _runStartup(context);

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
            builder: (context, child) {
              _applySystemOverlayStyle(context);
              return SessionExpiryObserver(
                child: ColoredBox(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: child,
                    ),
                  ),
                ),
              );
            },
            home: kDebugMode && const bool.fromEnvironment('APP_STYLE_GUIDE')
                ? const AppStyleGuideScreen()
                : const SplashScreen(),
          );
        },
      ),
    );
  }

  /// Status-bar icon colour follows the active theme: dark icons on the light
  /// background, light icons once the dark theme is active. (The call used to
  /// hardcode dark icons globally, which made them invisible on dark mode.)
  /// [SystemChrome.setSystemUIOverlayStyle] is idempotent, so calling it on
  /// every rebuild is safe.
  static void _applySystemOverlayStyle(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
    );
  }
}
