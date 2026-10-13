import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../core/api/api_error_handler.dart';
import '../core/services/storage_service.dart';
import '../core/session/auth_cart_coordinator.dart';
import '../core/session/session_events.dart';
import '../core/session/session_expiry_ui.dart';
import '../core/utils/jwt_expiry.dart';
import '../models/user_model.dart';

class AuthProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();

  UserModel? _user;
  bool _isLoading = false;
  String? _errorMessage;

  /// Optional coordinator that merges the pre-login guest cart into
  /// the signed-in user's account. Injected by the app shell so this
  /// provider never depends on CartProvider/ProductProvider directly.
  AuthCartCoordinator? cartCoordinator;

  UserModel? get user => _user;
  bool get isAuthenticated =>
      _user != null && StorageService.getToken() != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  AuthProvider() {
    _loadUserFromStorage();
    _api.onSessionExpired = handleSessionExpired;
  }

  DateTime? _lastSessionExpiryAt;

  /// Ends the signed-in session after the token expired (or the server
  /// answered 401 with it): clear stored credentials, drop the in-memory
  /// user, reset providers via [SessionEvents], and tell the user with a
  /// floating snackbar whose "Sign in" action opens the login screen.
  /// No navigation otherwise, so in-progress checkout form data survives.
  Future<void> handleSessionExpired() async {
    final now = DateTime.now();
    final last = _lastSessionExpiryAt;
    if (last != null && now.difference(last) < const Duration(seconds: 5)) {
      return;
    }
    _lastSessionExpiryAt = now;

    await StorageService.clearSession();
    _user = null;
    _isLoading = false;
    _errorMessage = null;
    SessionEvents.instance.notifySessionEnded();
    notifyListeners();
    showSessionExpiredSnack();
  }

  /// Called when the app resumes: if the stored token has passed its exp
  /// claim, end the session before the user acts on a stale screen.
  void checkSessionOnResume() {
    if (JwtExpiry.isExpired(StorageService.getToken()) == true) {
      handleSessionExpired();
    }
  }

  void _loadUserFromStorage() {
    final savedJson = StorageService.getUserJson();
    if (savedJson != null) {
      try {
        _user = UserModel.fromJsonString(savedJson);
        notifyListeners();
      } catch (_) {}
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // 1. Email/Password Login
  Future<bool> login({required String email, required String password}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _api.post(
        ApiEndpoints.login,
        data: {'email': email.trim(), 'password': password},
      );

      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }

      if (data is Map && (data['success'] == true || data['token'] != null)) {
        final token = data['token'];
        await StorageService.setToken(token?.toString());

        if (data['user'] != null && data['user'] is Map<String, dynamic>) {
          _user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
          await StorageService.saveUserJson(_user!.toJsonString());
        }

        _isLoading = false;
        notifyListeners();
        _startGuestCartMerge();
        return true;
      } else {
        _errorMessage =
            (data is Map ? data['message'] : null) ??
            'Login failed. Please check your credentials.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = ApiErrorHandler.extractMessage(
        e,
        defaultMessage: 'Login failed. Please try again.',
      );
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // 2. Request Signup Verification (Step 1 -> OTP email)
  Future<bool> requestSignupVerification({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _api.post(
        ApiEndpoints.signupRequestVerification,
        data: {
          'firstName': firstName.trim(),
          'first_name': firstName.trim(),
          'lastName': lastName.trim(),
          'last_name': lastName.trim(),
          'email': email.trim(),
          'password': password,
        },
      );

      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }

      _isLoading = false;
      notifyListeners();
      return (data is Map &&
          (data['success'] == true ||
              response.statusCode == 200 ||
              response.statusCode == 202));
    } catch (e) {
      _errorMessage = ApiErrorHandler.extractMessage(
        e,
        defaultMessage: 'Failed to send verification code.',
      );
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // 3. Verify Signup OTP (Step 2 -> Account creation & auto-login)
  Future<bool> verifySignup({
    required String email,
    required String code,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _api.post(
        ApiEndpoints.signupVerify,
        data: {'email': email.trim(), 'code': code.trim()},
      );

      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }

      if (data is Map && (data['success'] == true || data['token'] != null)) {
        final token = data['token'];
        await StorageService.setToken(token?.toString());

        if (data['user'] != null && data['user'] is Map<String, dynamic>) {
          _user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
          await StorageService.saveUserJson(_user!.toJsonString());
        }

        _isLoading = false;
        notifyListeners();
        _startGuestCartMerge();
        return true;
      } else {
        _errorMessage =
            (data is Map ? data['message'] : null) ??
            'Verification failed. Please check the OTP code.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = ApiErrorHandler.extractMessage(
        e,
        defaultMessage: 'Invalid or expired verification code.',
      );
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // 4. Forgot Password
  Future<bool> forgotPassword(String email) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _api.post(
        ApiEndpoints.forgotPassword,
        data: {'email': email.trim()},
      );

      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }

      _isLoading = false;
      notifyListeners();
      return (data is Map && data['success'] == true) ||
          response.statusCode == 200;
    } catch (e) {
      _errorMessage = ApiErrorHandler.extractMessage(
        e,
        defaultMessage: 'Failed to send reset link.',
      );
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // 5. Google OAuth Exchange Code
  Future<bool> exchangeGoogleCode(String code) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _api.post(
        ApiEndpoints.googleExchange,
        data: {'code': code.trim()},
      );

      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }

      if (data is Map && (data['success'] == true || data['token'] != null)) {
        final token = data['token'];
        await StorageService.setToken(token?.toString());

        if (data['user'] != null && data['user'] is Map<String, dynamic>) {
          _user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
          await StorageService.saveUserJson(_user!.toJsonString());
        }

        _isLoading = false;
        notifyListeners();
        _startGuestCartMerge();
        return true;
      }
      _isLoading = false;
      return false;
    } catch (e) {
      _errorMessage = ApiErrorHandler.extractMessage(
        e,
        defaultMessage: 'Google authentication failed.',
      );
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // 6. Fetch / Refresh Profile
  Future<bool> fetchProfile() async {
    if (StorageService.getToken() == null) return false;
    try {
      final response = await _api.get(ApiEndpoints.profile);
      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }
      final userData = data is Map
          ? (data['user'] ?? data['data'] ?? data)
          : null;
      if (userData is Map<String, dynamic>) {
        _user = UserModel.fromJson(userData);
        await StorageService.saveUserJson(_user!.toJsonString());
        notifyListeners();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  // 7. Logout
  Future<void> logout() async {
    final loggingOutUserId = _user?.id;
    _user = null;
    await StorageService.clearSession();
    // Rotate the guest UUID so the next guest starts empty
    // and never sees the previous user's items.
    StorageService.rotateGuestCartToken();
    // Clear the cart state in memory (and refetch the now
    // empty guest cart) via the session-ended signal.
    SessionEvents.instance.notifySessionEnded();
    // Keep pending merge records for the same user only;
    // delete any record tagged to a different user.
    final pending = StorageService.getPendingGuestMerge();
    if (pending != null && pending.userId != loggingOutUserId) {
      await StorageService.clearPendingGuestMerge();
    }
    notifyListeners();
  }

  /// Captures the current guest UUID, then fires the guest-cart
  /// merge for the freshly signed-in user. Never blocks the
  /// caller: the merge runs in the background and surfaces its
  /// own snackbar when it finishes. The fire-and-forget future
  /// catches every error internally and never logs tokens or
  /// guest UUIDs.
  void _startGuestCartMerge() {
    final coordinator = cartCoordinator;
    final user = _user;
    if (coordinator == null || user == null) return;

    // Capture the guest UUID before the coordinator rotates it.
    final oldUuid = StorageService.getOrCreateGuestCartToken();
    // Skip when the guest cart is empty (nothing to merge).
    if (oldUuid.isEmpty) return;

    // Fire-and-forget: never block navigation or the auth flow.
    // The coordinator catches every error inside the merge; this
    // outer catch is a final guard so the unawaited future can
    // never throw an unhandled error.
    unawaited(
      Future(() async {
        try {
          await coordinator.mergeForUser(
            userId: user.id,
            oldGuestUuid: oldUuid,
          );
        } catch (e) {
          if (kDebugMode) {
            debugPrint('${e.runtimeType}');
          }
        }
      }),
    );
  }
}
