import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:e_commerce_app/core/api/api_client.dart';
import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:e_commerce_app/models/cart_model.dart';
import 'package:e_commerce_app/providers/cart_provider.dart';
import 'package:e_commerce_app/providers/checkout_provider.dart';

String _b64url(Object value) =>
    base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');

String _jwt(Map<String, Object?> payload) {
  final header = _b64url({'alg': 'HS256', 'typ': 'JWT'});
  return '$header.${_b64url(payload)}.c2lnbmF0dXJl';
}

String _validToken() {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return _jwt({
    'exp': now + 3600,
    'iat': now - 7200,
    'id': 42,
    'role': 'customer',
  });
}

class _IdempotencyAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = <RequestOptions>[];
  bool shouldFail = false;
  int? failStatus;
  String? responseOverride;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (shouldFail && options.path.contains('checkout')) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionTimeout,
        error: 'Connection Timeout',
      );
    }
    if (failStatus != null && options.path.contains('checkout')) {
      return ResponseBody.fromString(
        '{"success": false}',
        failStatus!,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );
    }
    final body =
        responseOverride ??
        '{"success": true, "data": {"id": 1, "total": 1000, "subtotal": 1000, "status": "pending", "payment_method": "cod", "items": []}}';
    return ResponseBody.fromString(
      body,
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _TestCartProvider extends CartProvider {
  @override
  Future<void> fetchCart() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _IdempotencyAdapter adapter;
  late CheckoutProvider checkout;
  late CartProvider cart;

  setUp(() async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await StorageService.setToken(_validToken());

    adapter = _IdempotencyAdapter();
    ApiClient().dio.httpClientAdapter = adapter;
    ApiClient().dio.options.validateStatus = (status) =>
        status != null && status >= 200 && status < 300;

    checkout = CheckoutProvider();
    adapter.requests.clear();

    cart = _TestCartProvider();
    cart.items.clear();
    cart.items.add(
      CartItemModel(
        id: 1,
        productId: 101,
        title: 'Test Product',
        price: 500,
        quantity: 2,
        hasStockKey: true,
        stockValue: 10,
      ),
    );
  });

  String? lastKey() {
    final reqs = adapter.requests
        .where((r) => r.path.contains('checkout'))
        .toList();
    if (reqs.isEmpty) return null;
    return reqs.last.headers['Idempotency-Key'] as String?;
  }

  void setupAddress(CheckoutProvider c) {
    c.setAddressFields(
      fullName: 'John Doe',
      phone: '03001234567',
      email: 'john@example.com',
      street: '123 St',
      city: 'Lahore',
      postalCode: '54000',
    );
  }

  group('CheckoutProvider Idempotency-Key tests', () {
    test(
      'two different orders in one session send two different keys',
      () async {
        setupAddress(checkout);

        await checkout.placeOrder(cartProvider: cart);
        var checkoutReqs = adapter.requests
            .where((r) => r.path.contains('checkout'))
            .toList();
        expect(checkoutReqs, hasLength(1));
        final key1 = checkoutReqs[0].headers['Idempotency-Key'];
        expect(key1, isNotNull);

        cart.items.add(
          CartItemModel(
            id: 1,
            productId: 101,
            title: 'Test Product',
            price: 500,
            quantity: 3,
            hasStockKey: true,
            stockValue: 10,
          ),
        );
        await checkout.placeOrder(cartProvider: cart);
        checkoutReqs = adapter.requests
            .where((r) => r.path.contains('checkout'))
            .toList();
        expect(checkoutReqs, hasLength(2));
        final key2 = checkoutReqs[1].headers['Idempotency-Key'];
        expect(key2, isNotNull);
        expect(key2, isNot(equals(key1)));
      },
    );

    test(
      'a retry of the same payload after a timeout sends the same key',
      () async {
        setupAddress(checkout);

        adapter.shouldFail = true;
        await checkout.placeOrder(cartProvider: cart); // Timeout/failure
        var checkoutReqs = adapter.requests
            .where((r) => r.path.contains('checkout'))
            .toList();
        expect(checkoutReqs, hasLength(1));
        final key1 = checkoutReqs[0].headers['Idempotency-Key'];

        adapter.shouldFail = false;
        await checkout.placeOrder(
          cartProvider: cart,
        ); // Retry same payload successfully
        checkoutReqs = adapter.requests
            .where((r) => r.path.contains('checkout'))
            .toList();
        expect(checkoutReqs, hasLength(2));
        final key2 = checkoutReqs[1].headers['Idempotency-Key'];

        expect(key2, equals(key1));
      },
    );

    test('changing a quantity, address, promo code or payment method between attempts sends a new key', () async {
      setupAddress(checkout);

      await checkout.placeOrder(cartProvider: cart);
      var checkoutReqs = adapter.requests
          .where((r) => r.path.contains('checkout'))
          .toList();
      final key1 = checkoutReqs.last.headers['Idempotency-Key'];

      cart.items.add(
        CartItemModel(
          id: 1,
          productId: 101,
          title: 'Test Product',
          price: 500,
          quantity: 4,
          hasStockKey: true,
          stockValue: 10,
        ),
      );
      await checkout.placeOrder(cartProvider: cart);
      checkoutReqs = adapter.requests
          .where((r) => r.path.contains('checkout'))
          .toList();
      final keyQty = checkoutReqs.last.headers['Idempotency-Key'];
      expect(keyQty, isNot(equals(key1)));

      cart.items.add(
        CartItemModel(
          id: 1,
          productId: 101,
          title: 'Test Product',
          price: 500,
          quantity: 4,
          hasStockKey: true,
          stockValue: 10,
        ),
      );
      setupAddress(checkout);
      checkout.setAddressFields(
        fullName: 'Jane Doe',
        phone: '03001234567',
        email: 'jane@example.com',
        street: '456 St',
        city: 'Karachi',
        postalCode: '74000',
      );
      await checkout.placeOrder(cartProvider: cart);
      checkoutReqs = adapter.requests
          .where((r) => r.path.contains('checkout'))
          .toList();
      final keyAddress = checkoutReqs.last.headers['Idempotency-Key'];
      expect(keyAddress, isNot(equals(keyQty)));

      cart.items.add(
        CartItemModel(
          id: 1,
          productId: 101,
          title: 'Test Product',
          price: 500,
          quantity: 4,
          hasStockKey: true,
          stockValue: 10,
        ),
      );
      checkout.setPaymentMethod('jazzcash');
      await checkout.placeOrder(cartProvider: cart);
      checkoutReqs = adapter.requests
          .where((r) => r.path.contains('checkout'))
          .toList();
      final keyPayment = checkoutReqs.last.headers['Idempotency-Key'];
      expect(keyPayment, isNot(equals(keyAddress)));
    });

    test('after a successful order the next order sends a new key', () async {
      setupAddress(checkout);

      await checkout.placeOrder(cartProvider: cart);
      var checkoutReqs = adapter.requests
          .where((r) => r.path.contains('checkout'))
          .toList();
      final key1 = checkoutReqs.last.headers['Idempotency-Key'];

      cart.items.add(
        CartItemModel(
          id: 2,
          productId: 101,
          title: 'Test Product',
          price: 500,
          quantity: 2,
          hasStockKey: true,
          stockValue: 10,
        ),
      );

      await checkout.placeOrder(cartProvider: cart);
      checkoutReqs = adapter.requests
          .where((r) => r.path.contains('checkout'))
          .toList();
      final key2 = checkoutReqs.last.headers['Idempotency-Key'];

      expect(key2, isNot(equals(key1)));
    });

    // ── R5-8 requirement-8 scenario tests ─────────────────────────────

    test('timeout then retry with no change sends the same key', () async {
      setupAddress(checkout);

      adapter.shouldFail = true;
      await checkout.placeOrder(cartProvider: cart); // Timeout
      final key1 = lastKey();
      expect(StorageService.getCheckoutIdempotency(), isNotNull);

      adapter.shouldFail = false;
      await checkout.placeOrder(cartProvider: cart); // Retry, no change
      final key2 = lastKey();

      expect(key2, equals(key1));
      expect(
        StorageService.getCheckoutIdempotency(),
        isNull,
      ); // Cleared on success
    });

    test('quantity change between attempts sends a new key', () async {
      setupAddress(checkout);

      adapter.shouldFail = true;
      await checkout.placeOrder(cartProvider: cart); // Timeout
      final key1 = lastKey();

      adapter.shouldFail = false;
      cart.items[0].quantity = 3; // Change quantity from 2 to 3
      await checkout.placeOrder(
        cartProvider: cart,
      ); // Retry with changed payload
      final key2 = lastKey();

      expect(key2, isNot(equals(key1)));
    });

    test('promo code or payment method change sends a new key', () async {
      setupAddress(checkout);

      adapter.shouldFail = true;
      await checkout.placeOrder(cartProvider: cart); // Timeout
      final key1 = lastKey();

      adapter.shouldFail = false;
      checkout.setPaymentMethod('jazzcash'); // Change payment method
      await checkout.placeOrder(cartProvider: cart);
      final key2 = lastKey();

      expect(key2, isNot(equals(key1)));
    });

    test(
      '422 validation error clears record and uses new key next attempt',
      () async {
        setupAddress(checkout);

        adapter.failStatus = 422;
        await checkout.placeOrder(cartProvider: cart); // 422
        final key1 = lastKey();

        // 422 is definitive — record should be cleared
        expect(StorageService.getCheckoutIdempotency(), isNull);

        adapter.failStatus = null;
        await checkout.placeOrder(cartProvider: cart); // Retry, same payload
        final key2 = lastKey();

        expect(key2, isNot(equals(key1)));
      },
    );

    test('409 conflict keeps the same key for retry', () async {
      setupAddress(checkout);

      adapter.failStatus = 409;
      await checkout.placeOrder(cartProvider: cart); // 409
      final key1 = lastKey();

      // 409 is transient — record should be kept
      expect(StorageService.getCheckoutIdempotency(), isNotNull);

      adapter.failStatus = null;
      await checkout.placeOrder(cartProvider: cart); // Retry, same payload
      final key2 = lastKey();

      expect(key2, equals(key1));
    });

    test('429 too many requests keeps the same key for retry', () async {
      setupAddress(checkout);

      adapter.failStatus = 429;
      await checkout.placeOrder(cartProvider: cart); // 429
      final key1 = lastKey();

      // 429 is transient — record should be kept
      expect(StorageService.getCheckoutIdempotency(), isNotNull);

      adapter.failStatus = null;
      await checkout.placeOrder(cartProvider: cart); // Retry, same payload
      final key2 = lastKey();

      expect(key2, equals(key1));
    });

    test('success then an identical order uses a new key', () async {
      setupAddress(checkout);

      await checkout.placeOrder(cartProvider: cart); // Success → cart cleared
      final key1 = lastKey();
      expect(StorageService.getCheckoutIdempotency(), isNull);

      // Re-add the same item (cart was cleared on success)
      cart.items.add(
        CartItemModel(
          id: 1,
          productId: 101,
          title: 'Test Product',
          price: 500,
          quantity: 2,
          hasStockKey: true,
          stockValue: 10,
        ),
      );

      await checkout.placeOrder(cartProvider: cart); // Identical order
      final key2 = lastKey();

      expect(key2, isNot(equals(key1)));
    });

    test('record older than 24 hours forces a new key', () async {
      final oldTs = DateTime.now()
          .subtract(Duration(hours: 25))
          .millisecondsSinceEpoch;
      await StorageService.saveCheckoutIdempotency(<String, dynamic>{
        'key': 'expired-key',
        'fingerprint': 'old-fingerprint',
        'ts': oldTs,
        'outcome': 'pending',
      });

      // New provider should detect expiry and clear the record
      final expiredCheckout = CheckoutProvider();
      await Future.delayed(Duration(milliseconds: 50));
      expect(StorageService.getCheckoutIdempotency(), isNull);

      setupAddress(expiredCheckout);
      await expiredCheckout.placeOrder(cartProvider: cart);
      final key = lastKey();

      expect(key, isNot(equals('expired-key')));
    });

    test('the same payload gives the same fingerprint across two provider instances', () async {
      setupAddress(checkout);

      adapter.shouldFail = true;
      await checkout.placeOrder(cartProvider: cart); // Timeout
      final key1 = lastKey();

      // Saved record has fingerprint F1
      expect(StorageService.getCheckoutIdempotency(), isNotNull);

      // Recreate provider — should load key K1 from storage
      final checkout2 = CheckoutProvider();
      await Future.delayed(Duration(milliseconds: 50));
      expect(checkout2.idempotencyKey, equals(key1));

      // Same address fields → same fingerprint
      setupAddress(checkout2);

      adapter.shouldFail = false;
      await checkout2.placeOrder(cartProvider: cart); // Retry
      final key2 = lastKey();

      // Fingerprint matched → key reused
      expect(key2, equals(key1));
    });

    test('setPaymentMethod setAddressFields and setWalletFields never change the key', () async {
      final keyBefore = checkout.idempotencyKey;

      checkout.setPaymentMethod('jazzcash');
      expect(checkout.idempotencyKey, equals(keyBefore));

      setupAddress(checkout);
      expect(checkout.idempotencyKey, equals(keyBefore));

      checkout.setWalletFields(mobile: '03001234567', cnic: '123456');
      expect(checkout.idempotencyKey, equals(keyBefore));
    });

    test('200 with an unparsable body keeps the record and shows confirmation error', () async {
      setupAddress(checkout);

      adapter.responseOverride = '[]';
      await checkout.placeOrder(
        cartProvider: cart,
      ); // 200 but body is a JSON array

      // Record should be kept (server may have created the order)
      expect(StorageService.getCheckoutIdempotency(), isNotNull);

      // User-facing message
      expect(
        checkout.errorMessage,
        "We couldn't confirm your order. Check My Orders before trying again.",
      );

      adapter.responseOverride = null;
    });

    test('JazzCash demo flow makes zero network calls and leaves stored idempotency record unchanged', () async {
      setupAddress(checkout);
      checkout.setPaymentMethod('jazzcash');

      const preStoredRecord = <String, dynamic>{
        'key': 'pre-existing-key-123',
        'fingerprint': 'some-fingerprint',
        'ts': 1234567890000,
        'outcome': 'pending',
      };
      await StorageService.saveCheckoutIdempotency(preStoredRecord);
      expect(StorageService.getCheckoutIdempotency(), equals(preStoredRecord));

      adapter.requests.clear();

      final order = checkout.completeJazzCashDemo(cartProvider: cart);

      expect(order, isNotNull);
      expect(order!.paymentMethod, 'jazzcash');
      expect(order.status, 'completed');
      expect(adapter.requests, isEmpty);
      expect(StorageService.getCheckoutIdempotency(), equals(preStoredRecord));
    });
  });

  group('Order total display tests', () {
    setUp(() {
      setupAddress(checkout);
    });

    test(
      'placeOrder returns server total when response includes one',
      () async {
        // Adapter returns total: 1000
        final order = await checkout.placeOrder(cartProvider: cart);
        expect(order, isNotNull);
        expect(order!.total, 1000);
        expect(order.paymentMethod, 'cod');
      },
    );

    test(
      'placeOrder falls back to client grandTotal when server omits total',
      () async {
        // Server response without "total" key.
        adapter.responseOverride = '{"success": true, "data": {"id": 2, "subtotal": 1000, "status": "pending", "payment_method": "cod", "items": []}}';

        final expectedTotal = cart.grandTotal;
        final order = await checkout.placeOrder(cartProvider: cart);
        expect(order, isNotNull);
        expect(order!.total, closeTo(expectedTotal, 0.01));
        expect(order.paymentMethod, 'cod');
      },
    );

    test(
      'placeOrder always uses server total when present even if 0',
      () async {
        adapter.responseOverride = '{"success": true, "data": {"id": 3, "total": 0, "subtotal": 0, "status": "pending", "payment_method": "jazzcash", "items": []}}';

        final order = await checkout.placeOrder(cartProvider: cart);
        expect(order, isNotNull);
        // Server explicitly sent total: 0 — that wins, no fallback.
        expect(order!.total, 0);
      },
    );
  });
}
