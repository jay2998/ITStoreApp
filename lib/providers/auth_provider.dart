import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../core/api/api_error_handler.dart';
import '../core/services/storage_service.dart';
import '../models/user_model.dart';

class AuthProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();

  UserModel? _user;
  bool _isLoading = false;
  String? _errorMessage;

  UserModel? get user => _user;
  bool get isAuthenticated =>
      _user != null && StorageService.getToken() != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  AuthProvider() {
    _loadUserFromStorage();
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
  Future<void> fetchProfile() async {
    if (StorageService.getToken() == null) return;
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
      }
    } catch (_) {}
  }

  // 7. Logout
  Future<void> logout() async {
    _user = null;
    await StorageService.clearSession();
    notifyListeners();
  }
}
