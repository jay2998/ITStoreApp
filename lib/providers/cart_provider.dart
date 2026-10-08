import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';

import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../core/session/session_events.dart';
import '../models/cart_model.dart';
import '../models/promo_model.dart';

class CartProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();

  CartModel _cart = CartModel(items: []);
  bool _isLoading = false;
  String? _errorMessage;

  PromoModel? _appliedPromo;
  String? _promoError;
  bool _isCheckingPromo = false;

  // must match the server
  final double _freeShippingThreshold = 3000.0;
  // must match the server
  final double _standardShippingFee = 250.0;

  CartModel get cart => _cart;
  List<CartItemModel> get items => _cart.items;
  int get itemCount => _cart.totalQuantity;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  PromoModel? get appliedPromo => _appliedPromo;
  String? get promoError => _promoError;
  bool get isCheckingPromo => _isCheckingPromo;

  double get subtotal => _cart.subtotal;
  double get discount => _appliedPromo?.discount ?? 0.0;

  double get shippingFee {
    if (subtotal == 0) return 0;
    return subtotal >= _freeShippingThreshold ? 0.0 : _standardShippingFee;
  }

  bool get qualifiesForFreeShipping => subtotal >= _freeShippingThreshold;

  double get amountNeededForFreeShipping {
    if (qualifiesForFreeShipping) return 0;
    return _freeShippingThreshold - subtotal;
  }

  double get freeShippingProgress {
    if (subtotal >= _freeShippingThreshold) return 1.0;
    if (_freeShippingThreshold == 0) return 1.0;
    return (subtotal / _freeShippingThreshold).clamp(0.0, 1.0);
  }

  double get grandTotal =>
      (subtotal - discount + shippingFee).clamp(0.0, double.infinity);

  double get freeShippingThreshold => _freeShippingThreshold;

  CartProvider() {
    SessionEvents.instance.sessionEnded.addListener(_handleSessionEnded);
    fetchCart();
  }

  /// The server keeps serving a dead token's cart as a guest cart
  /// (probe T6c), so after a session ends the local items are dropped and
  /// the guest cart is refetched to match what the server now serves.
  void _handleSessionEnded() {
    clearCartLocal();
    fetchCart();
  }

  @override
  void dispose() {
    SessionEvents.instance.sessionEnded.removeListener(_handleSessionEnded);
    super.dispose();
  }

  Future<void> fetchCart() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.get(ApiEndpoints.cart);
      _cart = CartModel.fromJson(response.data);
      _isLoading = false;
      notifyListeners();
    } catch (_) {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addToCart(
    dynamic productId, {
    int quantity = 1,
    bool skipRefetch = false,
    bool throwOnError = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _api.post(
        ApiEndpoints.cartItems,
        data: {'product_id': productId, 'quantity': quantity},
      );
      if (response.data['success'] == true ||
          response.statusCode == 200 ||
          response.statusCode == 201) {
        if (skipRefetch) {
          // Coordinator path: the caller does one fetchCart at the
          // end instead of after every add.
          _isLoading = false;
          notifyListeners();
          return true;
        }
        await fetchCart();
        return true;
      }
      _errorMessage = 'Could not add product to bag.';
      _isLoading = false;
      notifyListeners();
      return false;
    } on DioException catch (_) {
      _errorMessage = 'Could not add product to bag.';
      _isLoading = false;
      notifyListeners();
      if (throwOnError) {
        rethrow;
      }
      return false;
    } catch (_) {
      _errorMessage = 'Could not add product to bag.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> updateQuantity(dynamic itemId, int newQuantity) async {
    if (newQuantity <= 0) {
      await removeItem(itemId);
      return;
    }

    // Optimistic update
    final index = _cart.items.indexWhere((item) => item.id == itemId);
    if (index != -1) {
      _cart.items[index].quantity = newQuantity;
      notifyListeners();
    }

    try {
      await _api.patch(
        ApiEndpoints.cartItem(itemId),
        data: {'quantity': newQuantity},
      );
      await fetchCart();
    } catch (_) {
      await fetchCart();
    }
  }

  Future<void> removeItem(dynamic itemId) async {
    _cart.items.removeWhere((item) => item.id == itemId);
    notifyListeners();

    try {
      await _api.delete(ApiEndpoints.cartItem(itemId));
      await fetchCart();
    } catch (_) {
      await fetchCart();
    }
  }

  Future<bool> applyPromo(String code) async {
    final cleanCode = code.trim().toUpperCase();
    if (cleanCode.isEmpty) return false;

    _isCheckingPromo = true;
    _promoError = null;
    notifyListeners();

    try {
      final response = await _api.post(
        ApiEndpoints.validatePromo,
        data: {'code': cleanCode, 'order_total': subtotal},
      );

      final data = response.data;
      if (data['valid'] == true || data['success'] == true) {
        _appliedPromo = PromoModel.fromJson(data);
        _isCheckingPromo = false;
        notifyListeners();
        return true;
      } else {
        _appliedPromo = null;
        _promoError = data['message'] ?? 'Promo code is not valid.';
        _isCheckingPromo = false;
        notifyListeners();
        return false;
      }
    } on DioException catch (e) {
      _appliedPromo = null;
      _promoError = e.response?.data?['message'] ?? "That code isn't valid.";
      _isCheckingPromo = false;
      notifyListeners();
      return false;
    } catch (_) {
      _appliedPromo = null;
      _promoError = "Could not validate code.";
      _isCheckingPromo = false;
      notifyListeners();
      return false;
    }
  }

  void removePromo() {
    _appliedPromo = null;
    _promoError = null;
    notifyListeners();
  }

  void clearCartLocal() {
    _cart = CartModel(items: []);
    _appliedPromo = null;
    notifyListeners();
  }
}
