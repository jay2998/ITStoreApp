import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:e_commerce_app/core/api/api_client.dart';
import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/core/session/session_expiry_observer.dart';
import 'package:e_commerce_app/core/session/session_expiry_ui.dart';
import 'package:e_commerce_app/core/utils/jwt_expiry.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records every outgoing request and answers with a configurable status
/// (default 200), so interceptor behaviour can be asserted per test.
class _RecordingAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = <RequestOptions>[];
  final Map<String, int> statuses = <String, int>{};

  int _statusFor(String path) {
    final direct = statuses[path];
    if (direct != null) return direct;
    for (final entry in statuses.entries) {
      if (path.startsWith(entry.key)) return entry.value;
    }
    return 200;
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final status = _statusFor(options.path);
    return ResponseBody.fromString(
      jsonEncode(<String, dynamic>{
        'success': status < 400,
        'data': <dynamic>[],
        'items': <dynamic>[],
        'orders': <dynamic>[],
        'message': 'fixture',
      }),
      status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

late _RecordingAdapter _adapter;

String _b64url(Object value) =>
    base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');

String _jwt(Map<String, Object?> payload) {
  final header = _b64url({'alg': 'HS256', 'typ': 'JWT'});
  return '$header.${_b64url(payload)}.c2lnbmF0dXJl';
}

String _expiredToken() {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return _jwt({
    'exp': now - 3600,
    'iat': now - 7200,
    'id': 1,
    'role': 'customer',
  });
}

String _validToken() {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return _jwt({
    'exp': now + 3600,
    'iat': now - 7200,
    'id': 1,
    'role': 'customer',
  });
}

String _noExpToken() {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return _jwt({'iat': now - 7200, 'id': 1, 'role': 'customer'});
}

Future<void> _ignore(Future<dynamic> future) async {
  try {
    await future;
  } catch (_) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    _adapter = _RecordingAdapter();
    ApiClient().dio.httpClientAdapter = _adapter;
    ApiClient().resetSessionExpirySignal();
    ApiClient().onSessionExpired = null;
  });

  group('expired token on the request', () {
    test('is not attached and signals session expiry once', () async {
      var calls = 0;
      ApiClient().onSessionExpired = () => calls++;
      await StorageService.setToken(_expiredToken());

      await _ignore(ApiClient().get('/orders'));

      expect(_adapter.requests, hasLength(1));
      expect(
        _adapter.requests.single.headers.containsKey('Authorization'),
        isFalse,
      );
      expect(calls, 1);
    });

    test('with no exp claim is attached and signals nothing', () async {
      var calls = 0;
      ApiClient().onSessionExpired = () => calls++;
      await StorageService.setToken(_noExpToken());

      await _ignore(ApiClient().get('/orders'));

      expect(
        _adapter.requests.single.headers.containsKey('Authorization'),
        isTrue,
      );
      expect(calls, 0);
    });

    test('that is undecodable is attached and signals nothing', () async {
      expect(JwtExpiry.isExpired('not-a-jwt'), isNull);
      var calls = 0;
      ApiClient().onSessionExpired = () => calls++;
      await StorageService.setToken('not-a-jwt');

      await _ignore(ApiClient().get('/orders'));

      expect(
        _adapter.requests.single.headers.containsKey('Authorization'),
        isTrue,
      );
      expect(calls, 0);
    });
  });

  group('401 handling', () {
    test('on /orders with a token calls the handler once', () async {
      var calls = 0;
      ApiClient().onSessionExpired = () => calls++;
      await StorageService.setToken(_validToken());
      _adapter.statuses['/orders'] = 401;

      await expectLater(
        ApiClient().get('/orders'),
        throwsA(isA<DioException>()),
      );

      expect(calls, 1);
      expect(
        _adapter.requests.single.headers.containsKey('Authorization'),
        isTrue,
      );
    });

    test('on /auth/login does not call the handler', () async {
      var calls = 0;
      ApiClient().onSessionExpired = () => calls++;
      await StorageService.setToken(_validToken());
      _adapter.statuses['/auth/login'] = 401;

      await expectLater(
        ApiClient().post(
          '/auth/login',
          data: {'email': 'qa@example.test', 'password': 'wrong'},
        ),
        throwsA(isA<DioException>()),
      );

      expect(calls, 0);
    });

    test('on two simultaneous requests calls the handler once', () async {
      var calls = 0;
      ApiClient().onSessionExpired = () => calls++;
      await StorageService.setToken(_validToken());
      _adapter.statuses['/orders'] = 401;
      _adapter.statuses['/wishlist'] = 401;

      await Future.wait<void>(<Future<void>>[
        _ignore(ApiClient().get('/orders')),
        _ignore(ApiClient().get('/wishlist')),
      ]);

      expect(calls, 1);
      expect(_adapter.requests, hasLength(2));
    });
  });

  testWidgets('app resume with an expired token signs the user out', (
    tester,
  ) async {
    await StorageService.setToken(_expiredToken());
    await StorageService.saveUserJson(
      '{"id":1,"first_name":"QA","last_name":"Tester",'
      '"email":"qa@example.test","phone":null}',
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
        ],
        child: MaterialApp(
          scaffoldMessengerKey: rootScaffoldMessengerKey,
          navigatorKey: rootNavigatorKey,
          builder: (context, child) =>
              SessionExpiryObserver(child: child ?? const SizedBox.shrink()),
          home: const Scaffold(body: Text('home')),
        ),
      ),
    );

    final auth = tester.element(find.byType(Scaffold)).read<AuthProvider>();
    expect(auth.isAuthenticated, isTrue);

    // ignore: invalid_use_of_protected_member - drives the lifecycle the
    // same way SystemChannels.lifecycle does, to test the resume check.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    // ignore: invalid_use_of_protected_member
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();

    expect(auth.isAuthenticated, isFalse);
    expect(StorageService.getToken(), isNull);
    expect(
      find.text('Your session expired. Sign in to continue.'),
      findsOneWidget,
    );

    // Drain the snackbar auto-dismiss timer so no timer leaks past the test.
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
  });
}
