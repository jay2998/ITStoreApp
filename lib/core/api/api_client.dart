import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_endpoints.dart';
import '../services/storage_service.dart';
import '../utils/jwt_expiry.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  late final Dio dio;

  /// Invoked when the signed-in session must end: the stored token has
  /// passed its `exp` claim, or the server answered 401 to a request that
  /// carried it. Auth routes are excluded (a 401 from /auth/login just
  /// means wrong credentials).
  void Function()? onSessionExpired;

  DateTime? _lastExpirySignal;

  /// Auth routes never signal session expiry: their 401s mean bad
  /// credentials, not an expired session.
  static const List<String> _authRoutes = <String>[
    ApiEndpoints.login,
    ApiEndpoints.signup,
    ApiEndpoints.signupRequestVerification,
    ApiEndpoints.signupVerify,
    ApiEndpoints.forgotPassword,
    ApiEndpoints.resetPassword,
    ApiEndpoints.googleExchange,
  ];

  ApiClient._internal() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiEndpoints.baseUrl,
        connectTimeout: const Duration(seconds: 25),
        receiveTimeout: const Duration(seconds: 25),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            // Auto-inject X-Guest-Cart header
            final guestToken = StorageService.getOrCreateGuestCartToken();
            options.headers['X-Guest-Cart'] = guestToken;

            // Auto-inject Bearer Token if authenticated - but never send a
            // token whose exp claim has passed: the server silently ignores
            // an invalid token on /cart (probe T6c), so an expired session
            // must be ended here instead of masking as a guest cart.
            final userToken = StorageService.getToken();
            final skipAuth = options.extra['skipAuth'] == true;
            if (userToken != null && userToken.isNotEmpty && !skipAuth) {
              if (JwtExpiry.isExpired(userToken) == true) {
                if (!_isAuthRoute(options.path)) {
                  _signalSessionExpired();
                }
              } else {
                options.headers['Authorization'] = 'Bearer $userToken';
              }
            }

            // Override the guest-cart UUID for this request only, so a
            // caller can read a specific guest cart (e.g. the pre-login
            // guest cart during a merge) without disturbing the stored one.
            final guestUuid = options.extra['guestUuid'] as String?;
            if (guestUuid != null && guestUuid.isNotEmpty) {
              options.headers['X-Guest-Cart'] = guestUuid;
            }

            return handler.next(options);
          },
        onError: (DioException e, handler) {
          // T7 confirmed 401 on /orders (list and detail) with an expired
          // bearer - a 401 on any non-auth request that carried our token
          // ends the session. (Auth routes return 401 for bad credentials.)
          final status = e.response?.statusCode;
          if (status == 401 &&
              e.requestOptions.headers.containsKey('Authorization') &&
              !_isAuthRoute(e.requestOptions.path)) {
            _signalSessionExpired();
          }
          return handler.next(e);
        },
      ),
    );
  }

  bool _isAuthRoute(String path) {
    final route = path.split('?').first;
    return _authRoutes.any((r) => route == r || route.endsWith(r));
  }

  /// Debounced so simultaneous 401s (parallel orders + wishlist requests)
  /// trigger exactly one session-expired flow.
  void _signalSessionExpired() {
    final now = DateTime.now();
    final last = _lastExpirySignal;
    if (last != null && now.difference(last) < const Duration(seconds: 3)) {
      return;
    }
    _lastExpirySignal = now;
    onSessionExpired?.call();
  }

  @visibleForTesting
  void resetSessionExpirySignal() => _lastExpirySignal = null;

  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.get(
      path,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.post(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<Response> patch(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.patch(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<Response> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.delete(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }
}
