import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:e_commerce_app/core/api/api_client.dart';
import 'package:e_commerce_app/core/api/api_endpoints.dart';
import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this._statuses, this._responses);

  final List<RequestOptions> requests = <RequestOptions>[];
  final Map<String, int> _statuses;
  final Map<String, Map<String, dynamic>> _responses;

  int _statusFor(String path) {
    final direct = _statuses[path];
    if (direct != null) return direct;
    for (final entry in _statuses.entries) {
      if (path.startsWith(entry.key)) return entry.value;
    }
    return 200;
  }

  Map<String, dynamic> _responseFor(String path) {
    final direct = _responses[path];
    if (direct != null) return direct;
    for (final entry in _responses.entries) {
      if (path.startsWith(entry.key)) return entry.value;
    }
    return <String, dynamic>{'success': true, 'user': <String, dynamic>{}};
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final status = _statusFor(options.path);
    final body = _responseFor(options.path);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
  });

  group('AuthProvider.fetchProfile', () {
    test('returns true and updates user on 200 with user data', () async {
      final adapter = _RecordingAdapter(
        <String, int>{ApiEndpoints.profile: 200},
        <String, Map<String, dynamic>>{
          ApiEndpoints.profile: <String, dynamic>{
            'success': true,
            'user': <String, dynamic>{
              'id': 42,
              'first_name': 'QA',
              'last_name': 'Tester',
              'email': 'qa@example.com',
              'phone': '03001234567',
              'role': 'customer',
            },
          },
        },
      );
      ApiClient().dio.httpClientAdapter = adapter;
      await StorageService.setToken('test-token');

      final auth = AuthProvider();
      final result = await auth.fetchProfile();

      expect(
        result,
        isTrue,
        reason: 'fetchProfile should return true on success',
      );
      expect(auth.user, isNotNull, reason: 'user should be set');
      expect(auth.user!.id, 42);
      expect(auth.user!.firstName, 'QA');
      expect(auth.user!.email, 'qa@example.com');

      final saved = StorageService.getUserJson();
      expect(saved, isNotNull);
      final decoded = jsonDecode(saved!) as Map<String, dynamic>;
      expect(decoded['first_name'], 'QA');
    });

    test('returns false and keeps cached user on 404', () async {
      final cachedUser = <String, dynamic>{
        'id': 1,
        'first_name': 'Cached',
        'last_name': 'User',
        'email': 'cached@example.com',
        'phone': '03001111111',
        'role': 'customer',
      };
      await StorageService.setToken('test-token');
      await StorageService.saveUserJson(jsonEncode(cachedUser));

      final adapter = _RecordingAdapter(
        <String, int>{ApiEndpoints.profile: 404},
        <String, Map<String, dynamic>>{
          ApiEndpoints.profile: <String, dynamic>{'message': 'Not found'},
        },
      );
      ApiClient().dio.httpClientAdapter = adapter;

      final auth = AuthProvider();
      // Pre-load cached user via storage (as the app does on startup).
      expect(auth.user, isNotNull, reason: 'cached user should be loaded');
      expect(auth.user!.firstName, 'Cached');

      final result = await auth.fetchProfile();

      expect(
        result,
        isFalse,
        reason: 'fetchProfile should return false on 404',
      );
      expect(auth.user, isNotNull, reason: 'cached user must be preserved');
      expect(auth.user!.firstName, 'Cached');
      expect(auth.user!.email, 'cached@example.com');

      final saved = StorageService.getUserJson();
      final decoded = jsonDecode(saved!) as Map<String, dynamic>;
      expect(decoded['first_name'], 'Cached');
    });

    test('returns false when server returns 500', () async {
      await StorageService.setToken('test-token');

      final adapter = _RecordingAdapter(
        <String, int>{ApiEndpoints.profile: 500},
        <String, Map<String, dynamic>>{
          ApiEndpoints.profile: <String, dynamic>{'message': 'Server error'},
        },
      );
      ApiClient().dio.httpClientAdapter = adapter;

      final auth = AuthProvider();
      final result = await auth.fetchProfile();

      expect(
        result,
        isFalse,
        reason: 'fetchProfile should return false on 500',
      );
      expect(auth.user, isNull, reason: 'user should remain null on failure');
    });

    test('returns false when there is no token', () async {
      await StorageService.clearSession();

      final adapter = _RecordingAdapter(
        <String, int>{},
        <String, Map<String, dynamic>>{},
      );
      ApiClient().dio.httpClientAdapter = adapter;

      final auth = AuthProvider();
      final result = await auth.fetchProfile();

      expect(
        result,
        isFalse,
        reason: 'fetchProfile should return false with no token',
      );
      expect(adapter.requests, isEmpty, reason: 'no request should be sent');
    });

    test(
      'updates user with /auth/me payload shape without losing stored token',
      () async {
        const originalToken = 'my-secret-jwt-token';
        await StorageService.setToken(originalToken);

        final adapter = _RecordingAdapter(
          <String, int>{ApiEndpoints.profile: 200},
          <String, Map<String, dynamic>>{
            ApiEndpoints.profile: <String, dynamic>{
              'success': true,
              'user': <String, dynamic>{
                'id': 10,
                'first_name': 'Ali',
                'last_name': 'Khan',
                'email': 'ali@example.com',
                'phone': '03009999999',
              },
            },
          },
        );
        ApiClient().dio.httpClientAdapter = adapter;

        final auth = AuthProvider();
        final result = await auth.fetchProfile();

        expect(result, isTrue);
        expect(auth.user?.firstName, 'Ali');
        expect(auth.user?.phone, '03009999999');
        expect(
          StorageService.getToken(),
          originalToken,
          reason: 'stored token must be preserved',
        );
      },
    );

    test('failed fetchProfile on 5xx or network error keeps cached user and shows no error banner', () async {
      const originalToken = 'valid-token';
      final cachedUser = <String, dynamic>{
        'id': 10,
        'first_name': 'CachedName',
        'last_name': 'CachedLastName',
        'email': 'cached@example.com',
        'phone': '03008888888',
      };
      await StorageService.setToken(originalToken);
      await StorageService.saveUserJson(jsonEncode(cachedUser));

      final adapter = _RecordingAdapter(
        <String, int>{ApiEndpoints.profile: 500},
        <String, Map<String, dynamic>>{
          ApiEndpoints.profile: <String, dynamic>{
            'success': false,
            'message': 'Internal Server Error',
          },
        },
      );
      ApiClient().dio.httpClientAdapter = adapter;

      final auth = AuthProvider();
      expect(auth.user?.firstName, 'CachedName');

      final result = await auth.fetchProfile();

      expect(result, isFalse);
      expect(
        auth.user?.firstName,
        'CachedName',
        reason: 'cached user must not be wiped',
      );
      expect(
        auth.errorMessage,
        isNull,
        reason: 'fetchProfile failures should not set an error banner',
      );
      expect(StorageService.getToken(), originalToken);
    });
  });
}
