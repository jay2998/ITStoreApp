import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:e_commerce_app/core/api/api_client.dart';
import 'package:e_commerce_app/core/api/api_endpoints.dart';
import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/core/session/auth_cart_coordinator.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _b64url(Object value) =>
    base64Url.encode(utf8.encode(jsonEncode(value)))
        .replaceAll('=', '');

String _jwt(Map<String, Object?> payload) {
  final header = _b64url({'alg': 'HS256', 'typ': 'JWT'});
  return '$header.${_b64url(payload)}.c2lnbmF0dXJl';
}

/// A token whose exp claim is one hour in the future, so
/// the coordinator's cancellation check treats it as valid.
String _validToken() {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return _jwt({
    'exp': now + 3600,
    'iat': now - 7200,
    'id': 1,
    'role': 'customer',
  });
}

/// A token whose exp claim is one hour in the past.
String _expiredToken() {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return _jwt({
    'exp': now - 3600,
    'iat': now - 7200,
    'id': 1,
    'role': 'customer',
  });
}

/// Polls until [condition] returns true, with a short timeout.
Future<void> _waitUntil(
  bool Function() condition, {
  int timeoutMs = 500,
}) async {
  final deadline = DateTime.now().add(Duration(milliseconds: timeoutMs));
  while (DateTime.now().isBefore(deadline)) {
    if (condition()) return;
    await Future.delayed(const Duration(milliseconds: 1));
  }
  throw TimeoutException('Condition not met after ${timeoutMs}ms');
}

/// Records every outgoing request and answers with a configurable
/// status and body per path.
class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this._statuses, this._bodies);

  final List<RequestOptions> requests = <RequestOptions>[];
  final Map<String, int> _statuses;
  final Map<String, dynamic> _bodies;

  /// When set, the Nth POST to [ApiEndpoints.cartItems] throws a
  /// connection error instead of returning a response.
  int? failOnAddCall;
  int _addCallCount = 0;

  /// When set, every POST to [ApiEndpoints.cartItems] throws a
  /// connection error (transient failure).
  bool failAddAlways = false;

  /// When set, every POST to [ApiEndpoints.cartItems] throws a
  /// DioException whose response has the given status code (e.g. 400
  /// for a permanent failure).
  int? failAddAlwaysStatus;

  /// When set, the adapter waits for this completer before
  /// answering a POST to [ApiEndpoints.cartItems].
  Completer<void>? addGate;

  int get requestCountForCartItems =>
      requests.where((r) => r.path == ApiEndpoints.cartItems).length;

  int _statusFor(String path) {
    final direct = _statuses[path];
    if (direct != null) return direct;
    for (final entry in _statuses.entries) {
      if (path.startsWith(entry.key)) return entry.value;
    }
    return 200;
  }

  dynamic _bodyFor(String path) {
    final direct = _bodies[path];
    if (direct != null) return direct;
    for (final entry in _bodies.entries) {
      if (path.startsWith(entry.key)) return entry.value;
    }
    return <String, dynamic>{'success': true};
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path == ApiEndpoints.cartItems) {
      _addCallCount++;
      if (failAddAlwaysStatus != null) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: options,
            statusCode: failAddAlwaysStatus,
            data: <String, dynamic>{'success': false},
          ),
        );
      }
      if (failAddAlways ||
          (failOnAddCall != null && _addCallCount == failOnAddCall)) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      }
      final gate = addGate;
      if (gate != null && !gate.isCompleted) {
        await gate.future;
      }
    }
    final status = _statusFor(options.path);
    final body = _bodyFor(options.path);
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

    late _RecordingAdapter adapter;
    late ApiClient api;

    setUp(() async {
      SharedPreferences.resetStatic();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await StorageService.init();
      await StorageService.clearSession();

      adapter = _RecordingAdapter(<String, int>{}, <String, dynamic>{});
      api = ApiClient();
      api.dio.httpClientAdapter = adapter;
      // Make Dio throw for non-2xx status codes so the coordinator can
      // classify 4xx as permanent and 5xx as transient via DioException.
      api.dio.options
          .validateStatus = (status) => status != null && status >= 200 && status < 300;
      api.resetSessionExpirySignal();
      api.onSessionExpired = null;
    });

  // ─── Dio request options ───────────────────────────────────────

  group('ApiClient request options', () {
    test('skipAuth=true omits the Authorization header', () async {
      await StorageService.setToken('user-token');
      adapter.requests.clear();

      await api.get(
        ApiEndpoints.cart,
        options: Options(extra: {'skipAuth': true}),
      );

      expect(adapter.requests, hasLength(1));
      expect(
        adapter.requests.single.headers.containsKey('Authorization'),
        isFalse,
        reason: 'skipAuth must suppress the Authorization header',
      );
    });

    test('guestUuid overrides the X-Guest-Cart header', () async {
      await StorageService.setToken('user-token');
      const overrideUuid = 'override-guest-uuid';
      adapter.requests.clear();

      await api.get(
        ApiEndpoints.cart,
        options: Options(extra: {'guestUuid': overrideUuid}),
      );

      expect(adapter.requests, hasLength(1));
      expect(
        adapter.requests.single.headers['X-Guest-Cart'],
        overrideUuid,
        reason: 'guestUuid must override the stored guest UUID',
      );
    });

    test('default request still carries Authorization and stored guest UUID',
        () async {
      await StorageService.setToken('user-token');
      final storedGuest = StorageService.getOrCreateGuestCartToken();
      adapter.requests.clear();

      await api.get(ApiEndpoints.cart);

      expect(adapter.requests, hasLength(1));
      expect(
        adapter.requests.single.headers.containsKey('Authorization'),
        isTrue,
      );
      expect(
        adapter.requests.single.headers['X-Guest-Cart'],
        storedGuest,
      );
    });

    test('merge request does not carry the Authorization header', () async {
      await StorageService.setToken('user-token');
      adapter.requests.clear();

      await api.get(
        ApiEndpoints.cart,
        options: Options(
          extra: {'skipAuth': true, 'guestUuid': 'old-guest-uuid'},
        ),
      );

      expect(adapter.requests, hasLength(1));
      expect(
        adapter.requests.single.headers.containsKey('Authorization'),
        isFalse,
        reason: 'the guest-cart merge read must not carry auth',
      );
      expect(adapter.requests.single.headers['X-Guest-Cart'], 'old-guest-uuid');
    });
  });

  // ─── StorageService pending merge record ───────────────────────

  group('PendingGuestMerge persistence', () {
    test('round-trips through SharedPreferences', () async {
      final merge = PendingGuestMerge(
        userId: 42,
        oldGuestUuid: 'guest-uuid-1',
        remaining: {'7': 2, '9': 1},
      );

      await StorageService.savePendingGuestMerge(merge);
      final loaded = StorageService.getPendingGuestMerge();

      expect(loaded, isNotNull);
      expect(loaded!.userId, 42);
      expect(loaded.oldGuestUuid, 'guest-uuid-1');
      expect(loaded.remaining, {'7': 2, '9': 1});
    });

    test('clearPendingGuestMerge removes the record', () async {
      await StorageService.savePendingGuestMerge(
        PendingGuestMerge(
          userId: 1,
          oldGuestUuid: 'g',
          remaining: {'7': 1},
        ),
      );
      await StorageService.clearPendingGuestMerge();
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    test('rotateGuestCartToken returns a fresh UUID', () async {
      final first = StorageService.getOrCreateGuestCartToken();
      final rotated = StorageService.rotateGuestCartToken();
      expect(rotated, isNot(equals(first)));
      expect(StorageService.getOrCreateGuestCartToken(), rotated);
    });
  });

  // ─── Merge behaviour ───────────────────────────────────────────

  group('AuthCartCoordinator.mergeForUser', () {
    late CartProvider cart;
    late ProductProvider products;
    late AuthCartCoordinator coordinator;

    setUp(() async {
      adapter.requests.clear();
      // The coordinator's cancellation check requires a
      // present, non-expired token.
      await StorageService.setToken(_validToken());
      cart = CartProvider();
      products = ProductProvider();
      coordinator = AuthCartCoordinator(
        api: api,
        cart: cart,
        products: products,
      );
      // Drain the providers' initial fetchCart so it does not
      // pollute the request counts of the merge under test.
      adapter.requests.clear();
    });

    test('empty account + 2 guest items adds both and clears the record',
        () async {
      // Guest cart has 2 items.
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 1,
            'stock_quantity': 10,
          },
          <String, dynamic>{
            'id': 'line-2',
            'product_id': '102',
            'name': 'Widget B',
            'price': 200,
            'quantity': 2,
            'stock_quantity': 10,
          },
        ],
      };
      // Product lookups succeed.
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };
      adapter._bodies['/products/102'] = <String, dynamic>{
        'id': 102,
        'name': 'Widget B',
        'price': 200,
        'stock_quantity': 10,
      };

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'old-guest-uuid',
      );

      expect(result, isNotNull);
      expect(result!.addedCount, 3); // 1 + 2
      expect(result.unavailableCount, 0);
      expect(result.allSucceeded, isTrue);
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    test('overlapping product adds the guest quantity on top', () async {
      // Account cart already has product 101 qty 1.
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 3,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'old-guest-uuid',
      );

      expect(result, isNotNull);
      // The guest quantity (3) is added additively via addToCart.
      expect(result!.addedCount, 3);
      expect(result.allSucceeded, isTrue);
    });

    test('partial failure keeps only the failed item and retry adds it',
        () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 1,
            'stock_quantity': 10,
          },
          <String, dynamic>{
            'id': 'line-2',
            'product_id': '102',
            'name': 'Widget B',
            'price': 200,
            'quantity': 1,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };
      adapter._bodies['/products/102'] = <String, dynamic>{
        'id': 102,
        'name': 'Widget B',
        'price': 200,
        'stock_quantity': 10,
      };

      // First addToCart (101) succeeds, second (102) fails.
      adapter._statuses[ApiEndpoints.cartItems] = 200;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': true,
      };
      adapter.failOnAddCall = 2;

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'old-guest-uuid',
      );

      expect(result, isNotNull);
      expect(result!.allSucceeded, isFalse);
      // Only the failed item (102) remains in the record.
      final record = StorageService.getPendingGuestMerge();
      expect(record, isNotNull);
      expect(record!.remaining!.keys.toSet(), {'102'});

      // Retry: make the add succeed now.
      adapter.failOnAddCall = null;
      final retry = await coordinator.retryForSignedInUser(42);
      expect(retry, isNotNull);
      expect(retry!.allSucceeded, isTrue);
      expect(retry.addedCount, 1); // only the failed item
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    test('no duplicate on retry after a partial success', () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 2,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };
      adapter._statuses[ApiEndpoints.cartItems] = 200;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': true,
      };

      // Count the add calls via the adapter.
      await coordinator.mergeForUser(userId: 42, oldGuestUuid: 'g');
      expect(adapter.requests.where((r) => r.path == ApiEndpoints.cartItems),
          hasLength(1));

      // Simulate a stale record still present (as if the clear failed).
      await StorageService.savePendingGuestMerge(
        PendingGuestMerge(
          userId: 42,
          oldGuestUuid: 'g',
          remaining: {'101': 2},
        ),
      );

      // Retry should add it again (the record still says remaining).
      final retry = await coordinator.retryForSignedInUser(42);
      expect(retry, isNotNull);
      expect(retry!.addedCount, 2);
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    test('different user does not merge and deletes the record', () async {
      await StorageService.savePendingGuestMerge(
        PendingGuestMerge(
          userId: 42,
          oldGuestUuid: 'g',
          remaining: {'101': 1},
        ),
      );

      // Signed-in user is 99, not 42.
      final result = await coordinator.retryForSignedInUser(99);

      expect(result, isNull);
      expect(StorageService.getPendingGuestMerge(), isNull,
          reason: 'another user\'s record must be deleted, never merged');
      expect(adapter.requests.where((r) => r.path == ApiEndpoints.cartItems),
          isEmpty);
    });

    test('empty guest cart makes no add calls', () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{'items': []};

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'old-guest-uuid',
      );

      expect(result, isNull, reason: 'empty guest cart finishes quietly');
      expect(
        adapter.requests.where((r) => r.path == ApiEndpoints.cartItems),
        isEmpty,
      );
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    test('re-entrancy guard prevents a second concurrent merge', () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 1,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };
      adapter._statuses[ApiEndpoints.cartItems] = 200;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': true,
      };

      // Block the first merge's add on a completer.
      final gate = Completer<void>();
      adapter.addGate = gate;

      final first = coordinator.mergeForUser(userId: 42, oldGuestUuid: 'g');
      // Give the first merge a chance to start.
      await Future<void>.delayed(Duration.zero);

      // A second merge while the first is running is a no-op.
      final second = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'g',
      );
      expect(second, isNull, reason: 're-entrancy guard must block');

      gate.complete();
      await first;
      adapter.addGate = null;
    });
    test('drops items whose product is gone or out of stock', () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 1,
            'stock_quantity': 10,
          },
          <String, dynamic>{
            'id': 'line-2',
            'product_id': '102',
            'name': 'Widget B',
            'price': 200,
            'quantity': 1,
            'stock_quantity': 0,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };
      // Product 102 is out of stock.
      adapter._bodies['/products/102'] = <String, dynamic>{
        'id': 102,
        'name': 'Widget B',
        'price': 200,
        'stock_quantity': 0,
      };

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'g',
      );

      expect(result, isNotNull);
      expect(result!.unavailableCount, 1);
      expect(result.addedCount, 1);
      expect(result.allSucceeded, isTrue);
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    // ── New scenario tests ──────────────────────────────────────

    test('crash after save-before-read: record stays with remaining null, '
        'retry re-reads and processes', () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 1,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };
      adapter._statuses[ApiEndpoints.cartItems] = 200;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': true,
      };

      // Simulate a crash mid-merge: the record was saved with
      // remaining == null, then the app died before reading.
      await StorageService.savePendingGuestMerge(
        PendingGuestMerge(
          userId: 42,
          oldGuestUuid: 'crash-uuid',
          remaining: null, // not read yet
        ),
      );

      // Nothing was added yet.
      expect(
        adapter.requests.where((r) => r.path == ApiEndpoints.cartItems),
        isEmpty,
      );

      // Retry reads the old guest cart and processes it.
      final result = await coordinator.retryForSignedInUser(42);
      expect(result, isNotNull);
      expect(result!.addedCount, 1);
      expect(result.allSucceeded, isTrue);
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    test('transient read failure keeps record with remaining null, '
        'retry succeeds', () async {
      // First read attempt: 500 (transient).
      adapter._statuses[ApiEndpoints.cart] = 500;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{'items': []};
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'transient-read-uuid',
      );

      // Transient read failure returns null and keeps the record.
      expect(result, isNull);
      final record = StorageService.getPendingGuestMerge();
      expect(record, isNotNull);
      expect(record!.isRead, isFalse, reason: 'remaining must be null');

      // Retry: now make the read succeed.
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 1,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._statuses[ApiEndpoints.cartItems] = 200;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': true,
      };

      final retryResult = await coordinator.retryForSignedInUser(42);
      expect(retryResult, isNotNull);
      expect(retryResult!.addedCount, 1);
      expect(retryResult.allSucceeded, isTrue);
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    test('logout mid-merge: clearing token stops remaining adds, record kept',
        () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 1,
            'stock_quantity': 10,
          },
          <String, dynamic>{
            'id': 'line-2',
            'product_id': '102',
            'name': 'Widget B',
            'price': 200,
            'quantity': 1,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101, 'name': 'A', 'price': 100, 'stock_quantity': 10,
      };
      adapter._bodies['/products/102'] = <String, dynamic>{
        'id': 102, 'name': 'B', 'price': 200, 'stock_quantity': 10,
      };
      adapter._statuses[ApiEndpoints.cartItems] = 200;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': true,
      };

      // Block the first add so we can clear the token mid-merge.
      final gate = Completer<void>();
      adapter.addGate = gate;

      final mergeFuture = coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'logout-mid-uuid',
      );
      // Wait until the add request reaches the gate.
      await _waitUntil(() => adapter.requestCountForCartItems > 0);

      // Simulate logout: clear the token while the add is blocked.
      await StorageService.clearSession();
      gate.complete();

      final result = await mergeFuture;
      // The first item was added (gated then released); the second
      // item is cancelled by the _mayContinue check.
      expect(result, isNotNull);
      expect(result!.allSucceeded, isFalse);
      expect(result.addedCount, 1, reason: 'first item was added before cancellation');
      // The record is kept for retry (item 102 still pending).
      final record = StorageService.getPendingGuestMerge();
      expect(record, isNotNull);
      expect(record!.userId, 42);
      expect(record.remaining!.keys.toSet(), {'102'});
    });

    test('expired token mid-merge: renewal check stops remaining adds, '
        'record kept', () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 1,
            'stock_quantity': 10,
          },
          <String, dynamic>{
            'id': 'line-2',
            'product_id': '102',
            'name': 'Widget B',
            'price': 200,
            'quantity': 1,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101, 'name': 'A', 'price': 100, 'stock_quantity': 10,
      };
      adapter._bodies['/products/102'] = <String, dynamic>{
        'id': 102, 'name': 'B', 'price': 200, 'stock_quantity': 10,
      };
      adapter._statuses[ApiEndpoints.cartItems] = 200;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': true,
      };

      final gate = Completer<void>();
      adapter.addGate = gate;

      final mergeFuture = coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'expired-mid-uuid',
      );
      // Wait until the add request reaches the gate.
      await _waitUntil(() => adapter.requestCountForCartItems > 0);

      // Simulate token expiry.
      await StorageService.setToken(_expiredToken());
      gate.complete();

      final result = await mergeFuture;
      expect(result, isNotNull);
      expect(result!.allSucceeded, isFalse);
      expect(result.addedCount, 1);
      // Record is kept (the expired-token check stops processing, never drops).
      final record = StorageService.getPendingGuestMerge();
      expect(record, isNotNull,
          reason: 'expired token keeps the record for retry');
      expect(record!.remaining!.keys.toSet(), {'102'});
    });

    test('overlapping item respects stock cap: allowed = stock - inAccount',
        () async {
      // Pre-populate the account cart with item 101 qty 5 by
      // setting the body before the cart's initial fetch.
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'acct-line',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 5,
            'stock_quantity': 10,
          },
        ],
      };
      cart = CartProvider();
      products = ProductProvider();
      coordinator = AuthCartCoordinator(
        api: api,
        cart: cart,
        products: products,
      );
      adapter.requests.clear();

      // Now configure the guest cart (item 101 qty 3, stock 10).
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'guest-line',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 3,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };
      adapter._statuses[ApiEndpoints.cartItems] = 200;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': true,
      };

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'overlap-uuid',
      );

      expect(result, isNotNull);
      // inAccount = 5, stock = 10, allowed = 5, addQty = min(3, 5) = 3.
      expect(result!.addedCount, 3);
      expect(result.allSucceeded, isTrue);
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    test('4xx add response is permanent: item dropped once, never retried',
        () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 2,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };
      // addToCart POST returns 400 (permanent failure). With
      // validateStatus set in setUp, Dio throws a DioException
      // with the 400 response attached.
      adapter._statuses[ApiEndpoints.cartItems] = 400;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': false,
      };

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'permanent-fail-uuid',
      );

      expect(result, isNotNull);
      expect(result!.allSucceeded, isFalse);
      expect(result.unavailableCount, 1);
      expect(result.addedCount, 0);
      // Item is dropped (not retried): record is cleared.
      expect(StorageService.getPendingGuestMerge(), isNull);

      // Retry should NOT re-add the dropped item.
      final retryResult = await coordinator.retryForSignedInUser(42);
      expect(retryResult, isNull);
      expect(
        adapter.requests.where((r) => r.path == ApiEndpoints.cartItems),
        hasLength(1),
        reason: '4xx failure must be retried zero times',
      );
    });

    test('5xx add response is transient: item kept for retry, not dropped',
        () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 1,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };
      // 500 is a server error: transient (retry), NOT permanent (drop).
      adapter._statuses[ApiEndpoints.cartItems] = 500;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': false,
      };

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: '5xx-transient-uuid',
      );

      expect(result, isNotNull);
      // 5xx is transient: allSucceeded is false and the record is kept.
      expect(result!.allSucceeded, isFalse);
      expect(result.unavailableCount, 0);
      expect(result.addedCount, 0);
      // Record persists for retry (item NOT dropped).
      final record = StorageService.getPendingGuestMerge();
      expect(record, isNotNull);
      expect(record!.isRead, isTrue);
      expect(record.remaining!.keys.toSet(), {'101'});
      expect(record.itemAttempts['101'], 1);
    });

    test('product lookup 404: item dropped as unavailable, not retried',
        () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '999',
            'name': 'Gone Product',
            'price': 100,
            'quantity': 1,
            'stock_quantity': 10,
          },
        ],
      };
      // Product 999 returns 404 → _findProduct catches and returns null.
      adapter._statuses['/products/999'] = 404;
      adapter._bodies['/products/999'] = <String, dynamic>{'error': 'Not found'};

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'missing-product-uuid',
      );

      expect(result, isNotNull);
      // Product gone (404) is "unavailable", not a failure — the
      // merge completed, the item was just dropped.
      expect(result!.allSucceeded, isTrue);
      expect(result.unavailableCount, 1);
      expect(result.addedCount, 0);
      // No add was attempted because the product was not found.
      expect(
        adapter.requests.where((r) => r.path == ApiEndpoints.cartItems),
        isEmpty,
      );
      // Record cleared (item dropped permanently).
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    test('transient add failure retried 3 times then dropped', () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 1,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };

      // Every add call fails (transient: connection error).
      adapter.failAddAlways = true;

      // First attempt: transient failure, attempt = 1, kept for retry.
      final result1 = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'transient-add-uuid',
      );
      expect(result1, isNotNull);
      expect(result1!.allSucceeded, isFalse);
      expect(result1.addedCount, 0);
      // Retry 1: attempt = 2, still transient.
      final result2 = await coordinator.retryForSignedInUser(42);
      expect(result2, isNotNull);
      expect(result2!.allSucceeded, isFalse);
      // Retry 2: attempt = 3, >= 3 so dropped.
      final result3 = await coordinator.retryForSignedInUser(42);
      expect(result3, isNotNull);
      expect(result3!.allSucceeded, isFalse);
      expect(result3.addedCount, 0);
      expect(result3.unavailableCount, 1);

      // After 3 transient attempts the item is dropped; record is cleared.
      expect(StorageService.getPendingGuestMerge(), isNull);

      // Exactly 3 add calls (then dropped).
      final addRequests =
          adapter.requests.where((r) => r.path == ApiEndpoints.cartItems);
      expect(addRequests, hasLength(3));

      // Retry after drop: nothing to do.
      adapter.failAddAlways = false;
      final result4 = await coordinator.retryForSignedInUser(42);
      expect(result4, isNull);
    });

    test('exactly one authenticated fetchCart refetch after success', () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 1,
            'stock_quantity': 10,
          },
        ],
      };
      adapter._bodies['/products/101'] = <String, dynamic>{
        'id': 101,
        'name': 'Widget A',
        'price': 100,
        'stock_quantity': 10,
      };
      adapter._statuses[ApiEndpoints.cartItems] = 200;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': true,
      };

      // Wait for the initial fetchCart to complete, then drain.
      await _waitUntil(() => adapter.requests.isNotEmpty);
      adapter.requests.clear();

      // The merge read will GET /cart with skipAuth; the post-success
      // refetch GETs /cart authenticated. Count only the latter.
      final authedBefore = adapter.requests
          .where((r) =>
              r.path == ApiEndpoints.cart &&
              r.extra['skipAuth'] != true)
          .length;

      await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'refetch-uuid',
      );

      final authedAfter = adapter.requests
          .where((r) =>
              r.path == ApiEndpoints.cart &&
              r.extra['skipAuth'] != true)
          .length;
      // Exactly one authenticated GET /cart (the post-merge refetch).
      expect(authedAfter - authedBefore, 1);
    });
  });

  // ─── Logout rotation ───────────────────────────────────────────

  group('logout rotates the guest UUID', () {
    test('rotateGuestCartToken changes the stored UUID', () async {
      final before = StorageService.getOrCreateGuestCartToken();
      StorageService.rotateGuestCartToken();
      final after = StorageService.getOrCreateGuestCartToken();
      expect(after, isNot(equals(before)));
    });
  });

  // ─── AuthProvider: merge trigger on signup and Google ───────────

  group('AuthProvider merge trigger', () {
    late _RecordingAdapter authAdapter;
    late AuthProvider auth;
    late _FakeCoordinator fakeCoordinator;

    setUp(() async {
      SharedPreferences.resetStatic();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await StorageService.init();
      await StorageService.clearSession();
      await StorageService.setToken(_validToken());

      authAdapter = _RecordingAdapter(<String, int>{}, <String, dynamic>{});
      ApiClient().dio.httpClientAdapter = authAdapter;

      fakeCoordinator = _FakeCoordinator();
    });

    test('verifySignup triggers exactly one merge for the new user', () async {
      authAdapter._statuses[ApiEndpoints.signupVerify] = 200;
      authAdapter._bodies[ApiEndpoints.signupVerify] = <String, dynamic>{
        'success': true,
        'token': _validToken(),
        'user': <String, dynamic>{
          'id': 77,
          'first_name': 'Signup',
          'last_name': 'User',
          'email': 'signup@example.com',
          'phone': '03001111111',
          'role': 'customer',
        },
      };

      // The guest cart is non-empty so the merge is not skipped.
      StorageService.getOrCreateGuestCartToken();

      auth = AuthProvider();
      auth.cartCoordinator = fakeCoordinator;

      // Wait a tick for the unawaited merge to be scheduled.
      await auth.verifySignup(email: 'signup@example.com', code: '123456');
      await Future.delayed(const Duration(milliseconds: 50));

      expect(fakeCoordinator.mergeCalls, 1);
      expect(fakeCoordinator.lastUserId, 77);
      expect(fakeCoordinator.lastOldGuestUuid,
          StorageService.getOrCreateGuestCartToken());
    });

    test('exchangeGoogleCode triggers exactly one merge for the new user',
        () async {
      authAdapter._statuses[ApiEndpoints.googleExchange] = 200;
      authAdapter._bodies[ApiEndpoints.googleExchange] = <String, dynamic>{
        'success': true,
        'token': _validToken(),
        'user': <String, dynamic>{
          'id': 88,
          'first_name': 'Google',
          'last_name': 'User',
          'email': 'google@example.com',
          'phone': '03002222222',
          'role': 'customer',
        },
      };

      StorageService.getOrCreateGuestCartToken();

      auth = AuthProvider();
      auth.cartCoordinator = fakeCoordinator;

      await auth.exchangeGoogleCode('google-auth-code');
      await Future.delayed(const Duration(milliseconds: 50));

      expect(fakeCoordinator.mergeCalls, 1);
      expect(fakeCoordinator.lastUserId, 88);
    });
  });
}

/// A minimal fake of [AuthCartCoordinator] that records mergeForUser calls
/// so tests can verify the AuthProvider triggers a merge exactly once.
class _FakeCoordinator extends AuthCartCoordinator {
  _FakeCoordinator() : super(cart: CartProvider(), products: ProductProvider());

  int mergeCalls = 0;
  dynamic lastUserId;
  String? lastOldGuestUuid;
  Completer<GuestMergeResult?>? _mergeCompleter;

  Future<void> completeMerge(GuestMergeResult? result) async {
    _mergeCompleter?.complete(result);
  }

  @override
  Future<GuestMergeResult?> mergeForUser({
    required dynamic userId,
    required String oldGuestUuid,
  }) async {
    mergeCalls++;
    lastUserId = userId;
    lastOldGuestUuid = oldGuestUuid;
    if (_mergeCompleter != null) {
      final result = await _mergeCompleter!.future;
      _mergeCompleter = null;
      return result;
    }
    return GuestMergeResult(
      addedCount: 1,
      unavailableCount: 0,
      allSucceeded: true,
    );
  }
}
