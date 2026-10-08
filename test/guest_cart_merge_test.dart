import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:e_commerce_app/core/api/api_client.dart';
import 'package:e_commerce_app/core/api/api_endpoints.dart';
import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/core/session/auth_cart_coordinator.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  /// When set, the adapter waits for this completer before
  /// answering a POST to [ApiEndpoints.cartItems].
  Completer<void>? addGate;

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
      if (failOnAddCall != null && _addCallCount == failOnAddCall) {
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
      expect(record!.remaining.keys, {'102'});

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
}
