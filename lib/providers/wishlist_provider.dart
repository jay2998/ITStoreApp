import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../models/product_model.dart';
import 'cart_provider.dart';

class WishlistProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();

  final Set<String> _wishlistSlugs = {};
  final Map<String, ProductModel> _wishlistProducts = {};
  bool _isLoading = false;

  Set<String> get wishlistSlugs => _wishlistSlugs;
  List<ProductModel> get wishlistItems => _wishlistProducts.values.toList();
  int get itemCount => _wishlistSlugs.length;
  bool get isLoading => _isLoading;

  WishlistProvider() {
    fetchWishlist();
  }

  bool isWishlisted(String slug) {
    return _wishlistSlugs.contains(slug);
  }

  Future<void> fetchWishlist() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.get(ApiEndpoints.wishlist);
      final data = response.data;
      List rawItems = [];
      if (data is List) {
        rawItems = data;
      } else if (data is Map && data['data'] is List) {
        rawItems = data['data'];
      }

      _wishlistSlugs.clear();
      _wishlistProducts.clear();

      for (var item in rawItems) {
        if (item is Map<String, dynamic>) {
          final product = ProductModel.fromJson(item['product'] ?? item);
          _wishlistSlugs.add(product.slug);
          _wishlistProducts[product.slug] = product;
        } else if (item is String) {
          _wishlistSlugs.add(item);
        }
      }
      _isLoading = false;
      notifyListeners();
    } catch (_) {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> toggleWishlist(ProductModel product) async {
    final slug = product.slug;
    if (_wishlistSlugs.contains(slug)) {
      _wishlistSlugs.remove(slug);
      _wishlistProducts.remove(slug);
      notifyListeners();

      try {
        await _api.delete(ApiEndpoints.wishlistProduct(product.id));
      } catch (_) {}
    } else {
      _wishlistSlugs.add(slug);
      _wishlistProducts[slug] = product;
      notifyListeners();

      try {
        await _api.post(
          ApiEndpoints.wishlist,
          data: {'product_id': product.id},
        );
      } catch (_) {}
    }
  }

  Future<bool> moveToBag(
    ProductModel product,
    CartProvider cartProvider,
  ) async {
    final success = await cartProvider.addToCart(product.id, quantity: 1);
    if (success) {
      _wishlistSlugs.remove(product.slug);
      _wishlistProducts.remove(product.slug);
      notifyListeners();

      try {
        await _api.delete(ApiEndpoints.wishlistProduct(product.id));
      } catch (_) {}
      return true;
    }
    return false;
  }
}
