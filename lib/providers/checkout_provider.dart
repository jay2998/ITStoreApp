import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../core/api/api_error_handler.dart';
import '../models/order_model.dart';
import 'cart_provider.dart';

class CheckoutProvider extends ChangeNotifier {
  final ApiClient _api;

  bool _isLoading = false;
  String? _errorMessage;

  String _paymentMethod = 'cod'; // 'cod' or 'jazzcash'
  bool _jazzCashOnline = false;

  // Wallet details for JazzCash
  String _mobileNumber = '';
  String _cnicLast6 = '';

  // Form Fields
  String _fullName = '';
  String _phone = '';
  String _email = '';
  String _street = '';
  String _city = '';
  String _postalCode = '';
  String _country = 'Pakistan';

  // Current session idempotency key and payload hash tracking
  late String _idempotencyKey;
  int? _lastPayloadHash;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get paymentMethod => _paymentMethod;
  bool get jazzCashOnline => _jazzCashOnline;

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
    _initIdempotencyKey();
    checkPaymentAccounts();
  }

  void _initIdempotencyKey() {
    _idempotencyKey = const Uuid().v4();
    _lastPayloadHash = null;
  }

  void resetIdempotencyKey() {
    _initIdempotencyKey();
  }

  void setPaymentMethod(String method) {
    _paymentMethod = method;
    _initIdempotencyKey();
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
    _initIdempotencyKey();
    notifyListeners();
  }

  void setWalletFields({required String mobile, required String cnic}) {
    _mobileNumber = mobile;
    _cnicLast6 = cnic;
    _initIdempotencyKey();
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
      notifyListeners();
      return null;
    }

    _isLoading = true;
    _errorMessage = null;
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

      final payloadHash = jsonEncode(payload).hashCode;
      if (_lastPayloadHash == null || _lastPayloadHash != payloadHash) {
        _idempotencyKey = const Uuid().v4();
        _lastPayloadHash = payloadHash;
      }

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

      // Clear local bag and generate a fresh key after successful order placement
      cartProvider.clearCartLocal();
      _initIdempotencyKey();

      _isLoading = false;
      notifyListeners();
      return finalOrder;
    } catch (e) {
      _errorMessage = ApiErrorHandler.extractMessage(
        e,
        defaultMessage: 'Could not complete order. Please try again.',
      );
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }
}
