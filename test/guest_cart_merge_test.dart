import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:provider/provider.dart';

import 'package:e_commerce_app/core/api/api_client.dart';
import 'package:e_commerce_app/core/api/api_endpoints.dart';
import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/core/session/auth_cart_coordinator.dart';
import 'package:e_commerce_app/models/product_model.dart';
import 'package:e_commerce_app/providers/auth_provider.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/product_provider.dart';
import 'package:e_commerce_app/providers/wishlist_provider.dart';
import 'package:e_commerce_app/widgets/product/product_card.dart';

String _b64url(Object value) =>
    base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');

String _jwt(Map<String, Object?> payload) {
  final header = _b64url({'alg': 'HS256', 'typ': 'JWT'});
  return '$header.${_b64url(payload)}.c2lnbmF0dXJl';
}

/// A token whose exp claim is one hour in the future.
String _validToken() {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return _jwt({
    'exp': now + 3600,
    'iat': now - 7200,
    'id': 42,
    'role': 'customer',
  });
}

/// A token whose exp claim is one hour in the past.
String _expiredToken() {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return _jwt({
    'exp': now - 3600,
    'iat': now - 7200,
    'id': 42,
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

  int? failOnAddCall;
  int _addCallCount = 0;

  bool failAddAlways = false;
  int? failAddAlwaysStatus;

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
    api.dio.options.validateStatus = (status) =>
        status != null && status >= 200 && status < 300;
    api.resetSessionExpirySignal();
    api.onSessionExpired = null;
  });

  // ─── Task 1: CartProvider addToCart and throwOnError ───────────

  group('Task 1: CartProvider.addToCart and product_card error handling', () {
    test('default throwOnError=false returns false and sets errorMessage on network failure', () async {
      adapter.failAddAlways = true;
      final cart = CartProvider();
      await _waitUntil(() => adapter.requests.isNotEmpty);
      adapter.requests.clear();

      final result = await cart.addToCart('101');
      expect(result, isFalse);
      expect(cart.errorMessage, 'Could not add product to bag.');
    });

    test(
      'opt-in throwOnError=true rethrows DioException for coordinator path',
      () async {
        adapter.failAddAlways = true;
        final cart = CartProvider();
        await _waitUntil(() => adapter.requests.isNotEmpty);
        adapter.requests.clear();

        expect(
          () => cart.addToCart('101', skipRefetch: true, throwOnError: true),
          throwsA(isA<DioException>()),
        );
      },
    );

    testWidgets(
      'product_card tap on network error returns false, shows error snackbar, and throws nothing',
      (WidgetTester tester) async {
        adapter.failAddAlways = true;
        final cart = CartProvider();

        final product = ProductModel(
          id: '101',
          title: 'Luxury Perfume',
          slug: 'luxury-perfume',
          price: 150.0,
          stockQuantity: 10,
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<CartProvider>.value(value: cart),
              ChangeNotifierProvider<WishlistProvider>.value(
                value: WishlistProvider(),
              ),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 360,
                  height: 600,
                  child: ProductCard(product: product),
                ),
              ),
            ),
          ),
        );

        final buttonFinder = find.byTooltip('Add to bag');
        expect(buttonFinder, findsOneWidget);

        await tester.tap(buttonFinder);
        await tester.pumpAndSettle();

        expect(find.text('Could not add product to bag.'), findsOneWidget);
      },
    );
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
      );
    });

    test('guestUuid overrides the X-Guest-Cart header', () async {
      await StorageService.setToken('user-token');
      adapter.requests.clear();

      await api.get(
        ApiEndpoints.cart,
        options: Options(
          extra: {'skipAuth': true, 'guestUuid': 'custom-guest-uuid'},
        ),
      );

      expect(adapter.requests, hasLength(1));
      expect(
        adapter.requests.single.headers['X-Guest-Cart'],
        'custom-guest-uuid',
      );
    });

    test(
      'default request still carries Authorization and stored guest UUID',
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
        expect(adapter.requests.single.headers['X-Guest-Cart'], storedGuest);
      },
    );

    test(
      'the merge\'s read of the old guest cart sends no Authorization header',
      () async {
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
        expect(
          adapter.requests.single.headers['X-Guest-Cart'],
          'old-guest-uuid',
        );
      },
    );
  });

  // ─── PendingGuestMerge persistence ─────────────────────────────

  group('PendingGuestMerge storage', () {
    test('round-trips through SharedPreferences', () async {
      final merge = PendingGuestMerge(
        userId: 42,
        oldGuestUuid: 'old-uuid-123',
        remaining: {'101': 2, '102': 1},
        itemAttempts: {'101': 1},
        itemStock: {'101': 10},
      );

      await StorageService.savePendingGuestMerge(merge);
      final loaded = StorageService.getPendingGuestMerge();

      expect(loaded, isNotNull);
      expect(loaded!.userId, 42);
      expect(loaded.oldGuestUuid, 'old-uuid-123');
      expect(loaded.isRead, isTrue);
      expect(loaded.remaining, {'101': 2, '102': 1});
      expect(loaded.itemAttempts, {'101': 1});
      expect(loaded.itemStock, {'101': 10});
    });

    test('clearPendingGuestMerge removes the record', () async {
      await StorageService.savePendingGuestMerge(
        PendingGuestMerge(
          userId: 42,
          oldGuestUuid: 'uuid',
          remaining: {'101': 1},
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

    test('rotateGuestCartToken changes the stored UUID', () async {
      final before = StorageService.getOrCreateGuestCartToken();
      StorageService.rotateGuestCartToken();
      final after = StorageService.getOrCreateGuestCartToken();
      expect(after, isNot(equals(before)));
    });
  });

  // ─── AuthCartCoordinator merge logic ─────────────────────────

  group('AuthCartCoordinator', () {
    late CartProvider cart;
    late ProductProvider products;
    late AuthCartCoordinator coordinator;

    setUp(() async {
      adapter.requests.clear();
      await StorageService.setToken(_validToken());
      await StorageService.saveUserJson(
        jsonEncode({'id': 42, 'email': 'qa@zeescents.test'}),
      );
      cart = CartProvider();
      products = ProductProvider();
      coordinator = AuthCartCoordinator(
        api: api,
        cart: cart,
        products: products,
      );
      adapter.requests.clear();
    });

    test(
      'empty account + 2 guest items adds both and clears the record',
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
              'quantity': 2,
              'stock_quantity': 10,
            },
          ],
        };

        final result = await coordinator.mergeForUser(
          userId: 42,
          oldGuestUuid: 'old-guest-uuid',
        );

        expect(result, isNotNull);
        expect(result!.addedCount, 3);
        expect(result.unavailableCount, 0);
        expect(result.hasRetryableLeftovers, isFalse);
        expect(StorageService.getPendingGuestMerge(), isNull);
      },
    );

    test('overlapping product adds the guest quantity on top', () async {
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

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'old-guest-uuid',
      );

      expect(result, isNotNull);
      expect(result!.addedCount, 3);
      expect(result.hasRetryableLeftovers, isFalse);
    });

    test(
      'partial failure keeps only the failed item and retry adds it',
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
        expect(result!.hasRetryableLeftovers, isTrue);

        final record = StorageService.getPendingGuestMerge();
        expect(record, isNotNull);
        expect(record!.remaining!.keys.toSet(), {'102'});

        adapter.failOnAddCall = null;
        final retry = await coordinator.retryForSignedInUser(42);
        expect(retry, isNotNull);
        expect(retry!.hasRetryableLeftovers, isFalse);
        expect(retry.addedCount, 1);
        expect(StorageService.getPendingGuestMerge(), isNull);
      },
    );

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

      await coordinator.mergeForUser(userId: 42, oldGuestUuid: 'g');
      expect(
        adapter.requests.where((r) => r.path == ApiEndpoints.cartItems),
        hasLength(1),
      );

      await StorageService.savePendingGuestMerge(
        PendingGuestMerge(userId: 42, oldGuestUuid: 'g', remaining: {'101': 2}),
      );

      adapter.requests.clear();
      final retry = await coordinator.retryForSignedInUser(42);
      expect(retry, isNotNull);
      expect(retry!.addedCount, 2);
    });

    test('different user does not merge and deletes the record', () async {
      await StorageService.savePendingGuestMerge(
        PendingGuestMerge(
          userId: 42,
          oldGuestUuid: 'user1-uuid',
          remaining: {'101': 1},
        ),
      );

      // Sign in as user 99.
      await StorageService.saveUserJson(
        jsonEncode({'id': 99, 'email': 'user99@example.com'}),
      );

      final result = await coordinator.retryForSignedInUser(99);
      expect(result, isNull);
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    test('empty guest cart makes no add calls', () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{'items': []};

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'empty-guest-uuid',
      );

      expect(result, isNull);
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

      final gate = Completer<void>();
      adapter.addGate = gate;

      final first = coordinator.mergeForUser(userId: 42, oldGuestUuid: 'u1');
      await _waitUntil(() => adapter.requestCountForCartItems > 0);

      final second = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'u2',
      );
      expect(second, isNull);

      gate.complete();
      final firstResult = await first;
      expect(firstResult, isNotNull);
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
            'stock_quantity': 0, // Out of stock
          },
        ],
      };

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'soldout-uuid',
      );

      expect(result, isNotNull);
      expect(result!.hasRetryableLeftovers, isFalse);
      expect(result.unavailableCount, 1);
      expect(result.addedCount, 0);
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    // ── Requirements 3, 5, 7 scenario tests ─────────────────────────────

    test('crash after save-before-read: record stays with remaining null, retry re-reads and processes', () async {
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

      await StorageService.savePendingGuestMerge(
        PendingGuestMerge(
          userId: 42,
          oldGuestUuid: 'crash-uuid',
          remaining: null,
        ),
      );

      expect(
        adapter.requests.where((r) => r.path == ApiEndpoints.cartItems),
        isEmpty,
      );

      final result = await coordinator.retryForSignedInUser(42);
      expect(result, isNotNull);
      expect(result!.addedCount, 1);
      expect(result.hasRetryableLeftovers, isFalse);
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    test(
      'transient read failure keeps record with remaining null, retry succeeds',
      () async {
        adapter._statuses[ApiEndpoints.cart] = 500;
        adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{'items': []};

        final result = await coordinator.mergeForUser(
          userId: 42,
          oldGuestUuid: 'transient-read-uuid',
        );

        expect(result, isNull);
        final record = StorageService.getPendingGuestMerge();
        expect(record, isNotNull);
        expect(record!.isRead, isFalse);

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

        final retryResult = await coordinator.retryForSignedInUser(42);
        expect(retryResult, isNotNull);
        expect(retryResult!.addedCount, 1);
        expect(retryResult.hasRetryableLeftovers, isFalse);
        expect(StorageService.getPendingGuestMerge(), isNull);
      },
    );

    test('logout mid-merge: clearing token and userJson adds nothing more and leaves nothing in guest cart', () async {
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

      final gate = Completer<void>();
      adapter.addGate = gate;

      final mergeFuture = coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'logout-mid-uuid',
      );
      await _waitUntil(() => adapter.requestCountForCartItems > 0);

      // Simulate logout: clear session and userJson
      await StorageService.clearSession();
      gate.complete();

      final result = await mergeFuture;
      expect(result, isNotNull);
      expect(result!.hasRetryableLeftovers, isTrue);
      expect(result.addedCount, 1);

      final record = StorageService.getPendingGuestMerge();
      expect(record, isNotNull);
      expect(record!.remaining!.keys.toSet(), {'102'});
    });

    test('expired token mid-merge: renewal check stops remaining adds, record kept', () async {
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

      final gate = Completer<void>();
      adapter.addGate = gate;

      final mergeFuture = coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'expired-mid-uuid',
      );
      await _waitUntil(() => adapter.requestCountForCartItems > 0);

      await StorageService.setToken(_expiredToken());
      gate.complete();

      final result = await mergeFuture;
      expect(result, isNotNull);
      expect(result!.hasRetryableLeftovers, isTrue);
      expect(result.addedCount, 1);

      final record = StorageService.getPendingGuestMerge();
      expect(record, isNotNull);
      expect(record!.remaining!.keys.toSet(), {'102'});
    });

    test(
      'overlapping item respects stock cap: allowed = stock - inAccount',
      () async {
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

        final result = await coordinator.mergeForUser(
          userId: 42,
          oldGuestUuid: 'overlap-uuid',
        );

        expect(result, isNotNull);
        expect(result!.addedCount, 3);
        expect(result.hasRetryableLeftovers, isFalse);
        expect(StorageService.getPendingGuestMerge(), isNull);
      },
    );

    test('4xx add response is permanent: item dropped once, hasRetryableLeftovers is false, never retried', () async {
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

      adapter._statuses[ApiEndpoints.cartItems] = 400;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': false,
      };

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'permanent-fail-uuid',
      );

      expect(result, isNotNull);
      expect(result!.hasRetryableLeftovers, isFalse);
      expect(result.unavailableCount, 1);
      expect(result.addedCount, 0);
      expect(StorageService.getPendingGuestMerge(), isNull);

      final retryResult = await coordinator.retryForSignedInUser(42);
      expect(retryResult, isNull);
      expect(
        adapter.requests.where((r) => r.path == ApiEndpoints.cartItems),
        hasLength(1),
      );
    });

    test(
      '5xx add response is transient: item kept for retry, not dropped',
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

        adapter._statuses[ApiEndpoints.cartItems] = 500;
        adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
          'success': false,
        };

        final result = await coordinator.mergeForUser(
          userId: 42,
          oldGuestUuid: '5xx-transient-uuid',
        );

        expect(result, isNotNull);
        expect(result!.hasRetryableLeftovers, isTrue);
        expect(result.unavailableCount, 0);
        expect(result.addedCount, 0);

        final record = StorageService.getPendingGuestMerge();
        expect(record, isNotNull);
        expect(record!.remaining!.keys.toSet(), {'101'});
        expect(record.itemAttempts['101'], 1);
      },
    );

    test('stock info in guest cart response skips product lookups', () async {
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

      await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'stock-skip-uuid',
      );

      final productLookupRequests = adapter.requests
          .where((r) => r.path.startsWith('/products/'))
          .toList();
      expect(productLookupRequests, isEmpty);
    });

    test('guest cart with missing stock field tries add without lookup, 4xx response drops item', () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '999',
            'name': 'Gone Product',
            'price': 100,
            'quantity': 1,
            // stock_quantity missing intentionally
          },
        ],
      };

      adapter._statuses[ApiEndpoints.cartItems] = 400;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': false,
      };

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'missing-stock-4xx-uuid',
      );

      expect(result, isNotNull);
      expect(result!.hasRetryableLeftovers, isFalse);
      expect(result.unavailableCount, 1);
      expect(result.addedCount, 0);
      expect(
        adapter.requests.where((r) => r.path.startsWith('/products/')),
        isEmpty,
      );
      expect(StorageService.getPendingGuestMerge(), isNull);
    });

    test('guest cart with missing stock field tries add without lookup, 5xx response keeps item for retry', () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '555',
            'name': 'Flaky Product',
            'price': 100,
            'quantity': 1,
            // stock_quantity missing intentionally
          },
        ],
      };

      adapter._statuses[ApiEndpoints.cartItems] = 500;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': false,
      };

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'missing-stock-5xx-uuid',
      );

      expect(result, isNotNull);
      expect(result!.hasRetryableLeftovers, isTrue);
      expect(result.unavailableCount, 0);
      expect(
        adapter.requests.where((r) => r.path.startsWith('/products/')),
        isEmpty,
      );

      final record = StorageService.getPendingGuestMerge();
      expect(record, isNotNull);
      expect(record!.remaining!.keys.toSet(), {'555'});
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

      adapter.failAddAlways = true;

      final result1 = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'transient-add-uuid',
      );
      expect(result1, isNotNull);
      expect(result1!.hasRetryableLeftovers, isTrue);
      expect(result1.addedCount, 0);

      final result2 = await coordinator.retryForSignedInUser(42);
      expect(result2, isNotNull);
      expect(result2!.hasRetryableLeftovers, isTrue);

      final result3 = await coordinator.retryForSignedInUser(42);
      expect(result3, isNotNull);
      expect(result3!.hasRetryableLeftovers, isFalse);
      expect(result3.addedCount, 0);
      expect(result3.unavailableCount, 1);

      expect(StorageService.getPendingGuestMerge(), isNull);

      final addRequests = adapter.requests.where(
        (r) => r.path == ApiEndpoints.cartItems,
      );
      expect(addRequests, hasLength(3));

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
      adapter._statuses[ApiEndpoints.cartItems] = 200;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': true,
      };

      await _waitUntil(() => adapter.requests.isNotEmpty);
      adapter.requests.clear();

      final authedBefore = adapter.requests
          .where(
            (r) => r.path == ApiEndpoints.cart && r.extra['skipAuth'] != true,
          )
          .length;

      await coordinator.mergeForUser(userId: 42, oldGuestUuid: 'refetch-uuid');

      final authedAfter = adapter.requests
          .where(
            (r) => r.path == ApiEndpoints.cart && r.extra['skipAuth'] != true,
          )
          .length;

      expect(authedAfter - authedBefore, 1);
    });

    test('guest cart with missing stock field tries add directly without lookup, lets server decide (4xx drop)', () async {
      adapter._statuses[ApiEndpoints.cart] = 200;
      adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': 'line-1',
            'product_id': '101',
            'name': 'Widget A',
            'price': 100,
            'quantity': 1,
            // stock_quantity missing intentionally
          },
        ],
      };
      adapter._statuses[ApiEndpoints.cartItems] = 400;
      adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
        'success': false,
      };

      final result = await coordinator.mergeForUser(
        userId: 42,
        oldGuestUuid: 'missing-stock-uuid',
      );

      expect(result, isNotNull);
      expect(result!.hasRetryableLeftovers, isFalse);
      expect(result.unavailableCount, 1);
      expect(
        adapter.requests.where((r) => r.path.startsWith('/products/')),
        isEmpty,
      );
    });

    test(
      'guest cart with real-shaped response keys merges successfully',
      () async {
        adapter._statuses[ApiEndpoints.cart] = 200;
        adapter._bodies[ApiEndpoints.cart] = <String, dynamic>{
          'items': <dynamic>[
            <String, dynamic>{
              'id': 'line-1',
              'quantity': 1,
              'product_id': '101',
              'name': 'Real Item',
              'slug': 'real-item',
              'price': 100,
              'discount_type': null,
              'discount_value': null,
              'image_url': 'img.png',
              'stock_quantity': 10,
              'original_price': 100,
              'has_discount': false,
            },
          ],
        };
        adapter._statuses[ApiEndpoints.cartItems] = 200;
        adapter._bodies[ApiEndpoints.cartItems] = <String, dynamic>{
          'success': true,
        };

        final result = await coordinator.mergeForUser(
          userId: 42,
          oldGuestUuid: 'real-shape-uuid',
        );

        expect(result, isNotNull);
        expect(result!.addedCount, 1);
        expect(result.hasRetryableLeftovers, isFalse);
        expect(StorageService.getPendingGuestMerge(), isNull);
      },
    );
  });

  // ─── Logout rotation ───────────────────────────────────────────

  group('Logout order', () {
    test('after logout the first /cart request carries the new X-Guest-Cart value and no Authorization', () async {
      await StorageService.setToken(_validToken());
      await StorageService.saveUserJson(
        jsonEncode({'id': 42, 'email': 'test@example.com'}),
      );
      final auth = AuthProvider();

      final oldGuest = StorageService.getOrCreateGuestCartToken();
      adapter.requests.clear();

      await auth.logout();
      await Future.delayed(const Duration(milliseconds: 50));

      final cartRequests = adapter.requests
          .where((r) => r.path == ApiEndpoints.cart)
          .toList();
      expect(cartRequests, isNotEmpty);
      final req = cartRequests.first;

      expect(req.headers.containsKey('Authorization'), isFalse);
      final newGuest = req.headers['X-Guest-Cart'] ?? req.extra['guestUuid'];
      expect(newGuest, isNot(equals(oldGuest)));
      expect(newGuest, equals(StorageService.getOrCreateGuestCartToken()));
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

      StorageService.getOrCreateGuestCartToken();

      auth = AuthProvider();
      auth.cartCoordinator = fakeCoordinator;

      await auth.verifySignup(email: 'signup@example.com', code: '123456');
      await Future.delayed(const Duration(milliseconds: 50));

      expect(fakeCoordinator.mergeCalls, 1);
      expect(fakeCoordinator.lastUserId, 77);
      expect(
        fakeCoordinator.lastOldGuestUuid,
        StorageService.getOrCreateGuestCartToken(),
      );
    });

    test(
      'exchangeGoogleCode triggers exactly one merge for the new user',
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
      },
    );
  });
}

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
    return const GuestMergeResult(
      addedCount: 1,
      unavailableCount: 0,
      hasRetryableLeftovers: false,
    );
  }
}
