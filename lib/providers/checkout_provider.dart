import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../core/api/api_error_handler.dart';
import '../core/services/storage_service.dart';
import '../models/order_model.dart';
import 'cart_provider.dart';

class CheckoutProvider extends ChangeNotifier {
  final ApiClient _api;

  bool _isLoading = false;
  String? _errorMessage;

  String _paymentMethod = 'cod'; // 'cod' or 'jazzcash'
  bool _jazzCashOnline = false;

  String _mobileNumber = '';
  String _cnicLast6 = '';

  String _fullName = '';
  String _phone = '';
  String _email = '';
  String _street = '';
  String _city = '';
  String _postalCode = '';
  String _country = 'Pakistan';

  /// Current idempotency key sent with the checkout request.
  /// It is computed in [placeOrder] based on a payload fingerprint
  /// and persisted across app restarts for retry-safety.
  String _idempotencyKey = const Uuid().v4();

  /// True when the last [placeOrder] attempt failed with a transient
  /// error (timeout, network, 5xx) so the UI can show a retry-friendly
  /// message.
  bool _orderTimeoutError = false;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get paymentMethod => _paymentMethod;
  bool get jazzCashOnline => _jazzCashOnline;
  bool get orderTimeoutError => _orderTimeoutError;

  String get fullName => _fullName;
  String get phone => _phone;
  String get email => _email;
  String get street => _street;
  String get city => _city;
  String get postalCode => _postalCode;
  String get country => _country;
  String get mobileNumber => _mobileNumber;
  String get cnicLast6 => _cnicLast6;

  CheckoutProvider({ApiClient? api}) : _api = api ?? ApiClient() {
    _loadIdempotencyFromStorage();
    checkPaymentAccounts();
  }

  static const int _keyTtlHours = 24;

  /// Loads any persisted idempotency key that is still fresh (< 24 h).
  /// Expired records are cleared so the next [placeOrder] starts clean.
  Future<void> _loadIdempotencyFromStorage() async {
    final record = StorageService.getCheckoutIdempotency();
    if (record == null) return;
    final ts = record['ts'] as int? ?? 0;
    if (DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ts)).inHours >=
        _keyTtlHours) {
      await StorageService.clearCheckoutIdempotency();
      return;
    }
    _idempotencyKey = record['key'] as String;
  }

  Future<void> _persistIdempotency(String key, String fingerprint) {
    return StorageService.saveCheckoutIdempotency(<String, dynamic>{
      'key': key,
      'fingerprint': fingerprint,
      'ts': DateTime.now().millisecondsSinceEpoch,
      'outcome': 'pending',
    });
  }

  String _buildFingerprint(Map<String, dynamic> payload) {
    final data = <String, dynamic>{
      'items': payload['items'],
      'shipping_address': payload['shipping_address'],
      'payment_method': payload['payment_method'],
      'email': payload['email'],
      'promo_code': payload['promo_code'],
    };
    return jsonEncode(data);
  }

  void setPaymentMethod(String method) {
    _paymentMethod = method;
    notifyListeners();
  }

  void setAddressFields({
    required String fullName,
    required String phone,
    required String email,
    required String street,
    required String city,
    required String postalCode,
    String country = 'Pakistan',
  }) {
    _fullName = fullName;
    _phone = phone;
    _email = email;
    _street = street;
    _city = city;
    _postalCode = postalCode;
    _country = country;
    notifyListeners();
  }

  void setWalletFields({required String mobile, required String cnic}) {
    _mobileNumber = mobile;
    _cnicLast6 = cnic;
    notifyListeners();
  }

  Future<void> checkPaymentAccounts() async {
    try {
      final response = await _api.get(ApiEndpoints.paymentAccounts);
      final data = response.data;
      if (data is Map && data['data'] != null) {
        final accounts = data['data'];
        _jazzCashOnline = accounts['jazzcash']?['online'] == true;
      }
      notifyListeners();
    } catch (_) {
      _jazzCashOnline = false;
      notifyListeners();
    }
  }

  Future<OrderModel?> placeOrder({required CartProvider cartProvider}) async {
    if (cartProvider.items.isEmpty) {
      _errorMessage = 'Your shopping bag is empty.';
      _orderTimeoutError = false;
      notifyListeners();
      return null;
    }

    _isLoading = true;
    _errorMessage = null;
    _orderTimeoutError = false;
    notifyListeners();

    try {
      final payload = {
        'email': _email.trim(),
        'customer_email': _email.trim(),
        'payment_method': _paymentMethod,
        'shipping_address': {
          'fullName': _fullName.trim(),
          'phone': _phone.trim(),
          'street': _street.trim(),
          'city': _city.trim(),
          'postalCode': _postalCode.trim(),
          'country': _country,
        },
        'items': cartProvider.items
            .map(
              (item) => {
                'product_id': item.productId,
                'quantity': item.quantity,
                'price': item.price,
              },
            )
            .toList(),
        'promo_code': cartProvider.appliedPromo?.code,
      };

      final fingerprint = _buildFingerprint(payload);

      // Decide whether to reuse or create a new idempotency key.
      final record = StorageService.getCheckoutIdempotency();
      final ts = record?['ts'] as int? ?? 0;
      final outcome = record?['outcome'] as String? ?? 'unknown';
      final withinTtl =
          DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ts)).inHours <
          _keyTtlHours;

      final shouldReuse = record != null &&
          withinTtl &&
          record['fingerprint'] == fingerprint &&
          (outcome == 'pending' || outcome == 'unknown' || outcome == 'transient');

      if (shouldReuse) {
        _idempotencyKey = record['key'] as String;
      } else {
        _idempotencyKey = const Uuid().v4();
      }

      // Persist BEFORE sending so a retry after app kill reuses the key.
      await _persistIdempotency(_idempotencyKey, fingerprint);

      final response = await _api.post(
        ApiEndpoints.checkout,
        data: payload,
        options: Options(headers: {'Idempotency-Key': _idempotencyKey}),
      );

      final data = response.data;
      final rawOrder = data['data'] ?? data['order'] ?? data;
      final order = OrderModel.fromJson(rawOrder as Map<String, dynamic>);

      // If the server didn't include a total, fall back to the client-calculated
      // grand total (captured before the bag is cleared).
      final clientTotal = cartProvider.grandTotal;
      final OrderModel finalOrder = (rawOrder['total'] == null &&
              order.total == 0.0)
          ? OrderModel(
              id: order.id,
              date: order.date,
              status: order.status,
              total: clientTotal,
              subtotal: order.subtotal,
              shippingFee: order.shippingFee,
              discount: order.discount,
              paymentMethod: order.paymentMethod,
              address: order.address,
              items: order.items,
              shipment: order.shipment,
              confirmedAt: order.confirmedAt,
              shippedAt: order.shippedAt,
              deliveredAt: order.deliveredAt,
            )
          : order;

      // Success: clear the persisted record and generate a fresh key.
      await StorageService.clearCheckoutIdempotency();
      _idempotencyKey = const Uuid().v4();
      cartProvider.clearCartLocal();

      _isLoading = false;
      _orderTimeoutError = false;
      notifyListeners();
      return finalOrder;
    } catch (e) {
      final isDio = e is DioException;
      final status = isDio ? e.response?.statusCode : null;

      _errorMessage = ApiErrorHandler.extractMessage(
        e,
        defaultMessage: 'Could not complete order. Please try again.',
      );

      // Transient: timeout, network error, or 5xx — keep the persisted
      // record so a retry reuses the same key.
      if (isDio &&
          (e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.receiveTimeout ||
              e.type == DioExceptionType.sendTimeout ||
              e.type == DioExceptionType.connectionError ||
              (status != null && status >= 500))) {
        await StorageService.saveCheckoutIdempotency(<String, dynamic>{
          'key': _idempotencyKey,
          'fingerprint': StorageService.getCheckoutIdempotency()?['fingerprint'] ?? '',
          'ts': StorageService.getCheckoutIdempotency()?['ts'] ?? DateTime.now().millisecondsSinceEpoch,
          'outcome': 'transient',
        });
        _orderTimeoutError = true;
      } else if (isDio && status != null && status >= 400 && status < 500) {
        // Definitive 4xx validation error — clear and force a new key next time.
        await StorageService.clearCheckoutIdempotency();
        _idempotencyKey = const Uuid().v4();
      }
      // Unknown error: leave the record as-is (outcome stays 'pending').

      _isLoading = false;
      notifyListeners();
      return null;
    }
  }
}
