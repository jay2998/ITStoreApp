import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/services/storage_service.dart';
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

  // Set status bar icons to dark for luxury white background
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(const ZeeScentsApp());
}

class ZeeScentsApp extends StatelessWidget {
  const ZeeScentsApp({super.key});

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
      child: MaterialApp(
        title: 'IT Store',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        // Letterbox wide screens so content never stretches past a comfortable
        // reading measure (tablets, desktop windows, landscape phones).
        builder: (context, child) => ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: child,
            ),
          ),
        ),
        home: kDebugMode && const bool.fromEnvironment('APP_STYLE_GUIDE')
            ? const AppStyleGuideScreen()
            : const SplashScreen(),
      ),
    );
  }
}
