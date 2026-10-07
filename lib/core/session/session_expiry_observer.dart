import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';

/// Observes app lifecycle and re-checks the stored token whenever the app
/// resumes, so an expired session ends before the user acts on it.
class SessionExpiryObserver extends StatefulWidget {
  const SessionExpiryObserver({super.key, required this.child});

  final Widget child;

  @override
  State<SessionExpiryObserver> createState() => _SessionExpiryObserverState();
}

class _SessionExpiryObserverState extends State<SessionExpiryObserver>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AuthProvider>().checkSessionOnResume();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
