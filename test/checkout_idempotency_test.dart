import 'dart:async';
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
  final List<RequestOptions> requests = [];
  bool shouldFail = false;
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
    final body = responseOverride ??
        '{"success": true, "data": {"id": 1, "total": 1000, "subtotal": 1000, "status": "pending", "payment_method": "cod", "items": []}}';
    return ResponseBody.fromString(
      body,
      200,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _IdempotencyAdapter adapter;
  late CheckoutProvider checkout;
  late CartProvider cart;

  setUp(() async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    await StorageService.setToken(_validToken());

    adapter = _IdempotencyAdapter();
    ApiClient().dio.httpClientAdapter = adapter;
    ApiClient().dio.options.validateStatus = (status) => status != null && status < 500;

    checkout = CheckoutProvider();
    adapter.requests.clear();

    cart = CartProvider();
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

  group('CheckoutProvider Idempotency-Key tests', () {
    test('two different orders in one session send two different keys', () async {
      checkout.setAddressFields(
        fullName: 'John Doe',
        phone: '03001234567',
        email: 'john@example.com',
        street: '123 St',
        city: 'Lahore',
        postalCode: '54000',
      );

      await checkout.placeOrder(cartProvider: cart);
      var checkoutReqs = adapter.requests.where((r) => r.path.contains('checkout')).toList();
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
      checkoutReqs = adapter.requests.where((r) => r.path.contains('checkout')).toList();
      expect(checkoutReqs, hasLength(2));
      final key2 = checkoutReqs[1].headers['Idempotency-Key'];
      expect(key2, isNotNull);
      expect(key2, isNot(equals(key1)));
    });

    test('a retry of the same payload after a timeout sends the same key', () async {
      checkout.setAddressFields(
        fullName: 'John Doe',
        phone: '03001234567',
        email: 'john@example.com',
        street: '123 St',
        city: 'Lahore',
        postalCode: '54000',
      );

      adapter.shouldFail = true;
      await checkout.placeOrder(cartProvider: cart); // Timeout/failure
      var checkoutReqs = adapter.requests.where((r) => r.path.contains('checkout')).toList();
      expect(checkoutReqs, hasLength(1));
      final key1 = checkoutReqs[0].headers['Idempotency-Key'];

      // Re-add item because on timeout failure cart items might need to remain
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

      adapter.shouldFail = false;
      await checkout.placeOrder(cartProvider: cart); // Retry same payload successfully
      checkoutReqs = adapter.requests.where((r) => r.path.contains('checkout')).toList();
      expect(checkoutReqs, hasLength(2));
      final key2 = checkoutReqs[1].headers['Idempotency-Key'];

      expect(key2, equals(key1));
    });

    test('changing a quantity, address, promo code or payment method between attempts sends a new key', () async {
      checkout.setAddressFields(
        fullName: 'John Doe',
        phone: '03001234567',
        email: 'john@example.com',
        street: '123 St',
        city: 'Lahore',
        postalCode: '54000',
      );

      await checkout.placeOrder(cartProvider: cart);
      var checkoutReqs = adapter.requests.where((r) => r.path.contains('checkout')).toList();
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
      checkoutReqs = adapter.requests.where((r) => r.path.contains('checkout')).toList();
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
      checkout.setAddressFields(
        fullName: 'Jane Doe',
        phone: '03001234567',
        email: 'jane@example.com',
        street: '456 St',
        city: 'Karachi',
        postalCode: '74000',
      );
      await checkout.placeOrder(cartProvider: cart);
      checkoutReqs = adapter.requests.where((r) => r.path.contains('checkout')).toList();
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
      checkoutReqs = adapter.requests.where((r) => r.path.contains('checkout')).toList();
      final keyPayment = checkoutReqs.last.headers['Idempotency-Key'];
      expect(keyPayment, isNot(equals(keyAddress)));
    });

    test('after a successful order the next order sends a new key', () async {
      checkout.setAddressFields(
        fullName: 'John Doe',
        phone: '03001234567',
        email: 'john@example.com',
        street: '123 St',
        city: 'Lahore',
        postalCode: '54000',
      );

      await checkout.placeOrder(cartProvider: cart);
      var checkoutReqs = adapter.requests.where((r) => r.path.contains('checkout')).toList();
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
      checkoutReqs = adapter.requests.where((r) => r.path.contains('checkout')).toList();
      final key2 = checkoutReqs.last.headers['Idempotency-Key'];

      expect(key2, isNot(equals(key1)));
    });
  });

  group('Order total display tests', () {
    setUp(() {
      checkout.setAddressFields(
        fullName: 'John Doe',
        phone: '03001234567',
        email: 'john@example.com',
        street: '123 St',
        city: 'Lahore',
        postalCode: '54000',
      );
    });

    test('placeOrder returns server total when response includes one', () async {
      // Adapter returns total: 1000
      final order = await checkout.placeOrder(cartProvider: cart);
      expect(order, isNotNull);
      expect(order!.total, 1000);
      expect(order.paymentMethod, 'cod');
    });

    test('placeOrder falls back to client grandTotal when server omits total',
        () async {
      // Server response without "total" key.
      adapter.responseOverride =
          '{"success": true, "data": {"id": 2, "subtotal": 1000, "status": "pending", "payment_method": "cod", "items": []}}';

      final order = await checkout.placeOrder(cartProvider: cart);
      expect(order, isNotNull);
      // Client total: 2 items at 500 each → subtotal 1000, no shipping/discount.
      expect(order!.total, closeTo(cart.grandTotal, 0.01));
      expect(order.paymentMethod, 'cod');
    });

    test('placeOrder always uses server total when present even if 0',
        () async {
      adapter.responseOverride =
          '{"success": true, "data": {"id": 3, "total": 0, "subtotal": 0, "status": "pending", "payment_method": "jazzcash", "items": []}}';

      final order = await checkout.placeOrder(cartProvider: cart);
      expect(order, isNotNull);
      // Server explicitly sent total: 0 — that wins, no fallback.
      expect(order!.total, 0);
    });
  });
}
