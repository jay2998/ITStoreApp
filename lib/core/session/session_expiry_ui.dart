import 'package:flutter/material.dart';

import '../../screens/auth/login_screen.dart';

/// Root UI handles so context-free layers (interceptors, providers) can
/// surface the session-expired snackbar and open the login screen.
final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

/// Shows the floating "session expired" snackbar; the "Sign in" action
/// pushes the existing login screen without any other navigation, so an
/// in-progress checkout form keeps its entered data.
void showSessionExpiredSnack() {
  final messenger = rootScaffoldMessengerKey.currentState;
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    const SnackBar(
      behavior: SnackBarBehavior.floating,
      content: Text('Your session expired. Sign in to continue.'),
      duration: Duration(seconds: 6),
      action: SnackBarAction(
        label: 'Sign in',
        onPressed: _openLoginScreen,
      ),
    ),
  );
}

void _openLoginScreen() {
  rootNavigatorKey.currentState?.push(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
  );
}
