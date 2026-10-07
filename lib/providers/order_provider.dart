import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../models/order_model.dart';

class OrderProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();

  List<OrderModel> _orders = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<OrderModel> get orders => _orders;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  OrderProvider() {
    fetchOrders();
  }

  Future<void> fetchOrders() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _api.get(ApiEndpoints.orders);
      final data = response.data;
      List rawList = [];
      if (data is List) {
        rawList = data;
      } else if (data is Map && data['data'] is List) {
        rawList = data['data'];
      } else if (data is Map && data['orders'] is List) {
        rawList = data['orders'];
      }

      _orders = rawList
          .map((e) => OrderModel.fromJson(e as Map<String, dynamic>))
          .toList();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Unable to load orders history.';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<OrderModel?> fetchOrderDetail(dynamic orderId) async {
    try {
      final response = await _api.get(ApiEndpoints.orderById(orderId));
      final data = response.data;
      final raw = data['data'] ?? data['order'] ?? data;
      if (raw is Map<String, dynamic>) {
        return OrderModel.fromJson(raw);
      }
    } catch (_) {}
    return null;
  }
}
