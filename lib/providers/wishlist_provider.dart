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
  String? _errorMessage;

  Set<String> get wishlistSlugs => _wishlistSlugs;
  List<ProductModel> get wishlistItems => _wishlistProducts.values.toList();
  int get itemCount => _wishlistSlugs.length;
  bool get isLoading => _isLoading;

  /// Set when the last [fetchWishlist] failed and cleared by the next attempt
  /// or a success. Screens read it to tell "empty list" apart from "the list
  /// never arrived" — swallowing the error showed an empty-wishlist message
  /// over what was really a network failure.
  String? get errorMessage => _errorMessage;

  WishlistProvider() {
    fetchWishlist();
  }

  bool isWishlisted(String slug) {
    return _wishlistSlugs.contains(slug);
  }

  Future<void> fetchWishlist() async {
    _isLoading = true;
    _errorMessage = null;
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
      _errorMessage = null;
      _isLoading = false;
      notifyListeners();
    } catch (_) {
      _errorMessage = 'Unable to load your wishlist.';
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
