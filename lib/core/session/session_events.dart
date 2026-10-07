import 'package:flutter/foundation.dart';

/// Cross-provider session signals without provider-to-provider references:
/// bumped when the signed-in session ends so listeners can reset their
/// in-memory state (e.g. CartProvider clears its items and refetches the
/// guest cart).
class SessionEvents {
  SessionEvents._();

  static final SessionEvents instance = SessionEvents._();

  final ValueNotifier<int> sessionEnded = ValueNotifier<int>(0);

  void notifySessionEnded() => sessionEnded.value++;
}
