import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../models/product_model.dart';
import '../models/category_model.dart';

enum SortOption {
  featured('featured', 'Featured'),
  priceAsc('price-asc', 'Price: low to high'),
  priceDesc('price-desc', 'Price: high to low'),
  nameAsc('name', 'Name: A to Z');

  final String key;
  final String label;
  const SortOption(this.key, this.label);
}

class ProductProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();

  List<ProductModel> _products = [];
  List<CategoryModel> _categories = [];
  bool _isLoading = false;
  String? _errorMessage;

  String _searchQuery = '';
  String _selectedCategory = 'All Products';
  SortOption _selectedSort = SortOption.featured;

  bool _isFiltering = false;
  bool get isFiltering => _isFiltering;

  List<ProductModel> get allProducts => _products;
  List<CategoryModel> get categories => _categories;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  String get searchQuery => _searchQuery;
  String get selectedCategory => _selectedCategory;
  SortOption get selectedSort => _selectedSort;

  /// Category slugs that exist in the feed but are leftovers from the previous
  /// fragrance-era catalogue, so they must never surface as IT Store filters.
  static const Set<String> _leftoverCategorySlugs = <String>{'fresh-citrus'};

  /// Filterable categories taken from the catalogue feed, in feed order.
  ///
  /// This mirrors the store's own category list (Laptops, Smartphones, Audio,
  /// Cameras, …) rather than deriving chips from whatever happens to be in
  /// stock, so the row stays stable as the catalogue grows. Stale leftovers
  /// (for example the fragrance category from the previous catalogue) are
  /// dropped.
  List<String> get catalogueCategories {
    final names = <String>[];
    final seen = <String>{};
    for (final category in _categories) {
      final slug = (category.slug ?? '').trim().toLowerCase();
      final name = category.name.trim();
      if (name.isEmpty || _leftoverCategorySlugs.contains(slug)) continue;
      if (seen.add(name.toLowerCase())) names.add(name);
    }
    return names;
  }

  List<ProductModel> get filteredProducts {
    final query = _searchQuery.trim().toLowerCase();
    final selected = _selectedCategory.trim().toLowerCase();
    final isAll =
        selected.isEmpty || selected == 'all' || selected == 'all products';

    List<ProductModel> list = _products.where((p) {
      final pCatName = (p.categoryName ?? '').trim().toLowerCase();
      final matchesCat = isAll || pCatName == selected;
      final matchesQuery =
          query.isEmpty ||
          p.title.toLowerCase().contains(query) ||
          (p.description != null &&
              p.description!.toLowerCase().contains(query));
      return matchesCat && matchesQuery;
    }).toList();

    switch (_selectedSort) {
      case SortOption.priceAsc:
        list.sort((a, b) => a.price.compareTo(b.price));
        break;
      case SortOption.priceDesc:
        list.sort((a, b) => b.price.compareTo(a.price));
        break;
      case SortOption.nameAsc:
        list.sort((a, b) => a.title.compareTo(b.title));
        break;
      case SortOption.featured:
        break;
    }
    return list;
  }

  List<ProductModel> get bestSellers => _products
      .where((p) => p.isBestSeller || p.rating >= 4.8)
      .take(6)
      .toList();

  List<ProductModel> get newArrivals =>
      _products.where((p) => p.isNewArrival).take(6).toList();

  ProductProvider() {
    loadProducts();
    loadCategories();
  }

  int _currentPage = 1;
  final int _pageSize = 8;
  final bool _hasMore = true;
  bool _isLoadingMore = false;

  int get currentPage => _currentPage;
  bool get hasMore => _hasMore;
  bool get isLoadingMore => _isLoadingMore;

  List<ProductModel> get paginatedProducts {
    final list = filteredProducts;
    final end = (_currentPage * _pageSize).clamp(0, list.length);
    return list.take(end).toList();
  }

  bool get canLoadMore => (_currentPage * _pageSize) < filteredProducts.length;

  Future<void> loadMore() async {
    if (_isLoadingMore || !canLoadMore) return;
    _isLoadingMore = true;
    notifyListeners();

    // Simulate smooth page batch loading
    await Future.delayed(const Duration(milliseconds: 300));
    _currentPage++;
    _isLoadingMore = false;
    notifyListeners();
  }

  Future<void> loadProducts() async {
    _isLoading = true;
    _errorMessage = null;
    _currentPage = 1;
    notifyListeners();

    try {
      final response = await _api.get(ApiEndpoints.products);
      final data = response.data;
      List rawList = [];
      if (data is List) {
        rawList = data;
      } else if (data is Map && data['data'] is List) {
        rawList = data['data'];
      } else if (data is Map && data['products'] is List) {
        rawList = data['products'];
      }

      _products = rawList
          .map((e) => ProductModel.fromJson(e as Map<String, dynamic>))
          .toList();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to load products.';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadCategories() async {
    try {
      final response = await _api.get(ApiEndpoints.categories);
      final data = response.data;
      List rawList = [];
      if (data is List) {
        rawList = data;
      } else if (data is Map && data['data'] is List) {
        rawList = data['data'];
      }
      _categories = rawList
          .map((e) => CategoryModel.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _currentPage = 1;
    _isFiltering = true;
    notifyListeners();
    Future.delayed(const Duration(milliseconds: 300), () {
      _isFiltering = false;
      notifyListeners();
    });
  }

  void setSelectedCategory(String category) {
    _selectedCategory = category;
    _currentPage = 1;
    _isFiltering = true;
    notifyListeners();
    Future.delayed(const Duration(milliseconds: 350), () {
      _isFiltering = false;
      notifyListeners();
    });
  }

  void setSelectedSort(SortOption sort) {
    _selectedSort = sort;
    _currentPage = 1;
    _isFiltering = true;
    notifyListeners();
    Future.delayed(const Duration(milliseconds: 250), () {
      _isFiltering = false;
      notifyListeners();
    });
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCategory = 'All Products';
    _selectedSort = SortOption.featured;
    _currentPage = 1;
    _isFiltering = true;
    notifyListeners();
    Future.delayed(const Duration(milliseconds: 300), () {
      _isFiltering = false;
      notifyListeners();
    });
  }

  Future<ProductModel?> fetchProductBySlug(String slug) async {
    try {
      final response = await _api.get(ApiEndpoints.productBySlug(slug));
      final data = response.data;
      final raw = data['data'] ?? data['product'] ?? data;
      if (raw is Map<String, dynamic>) {
        return ProductModel.fromJson(raw);
      }
    } catch (_) {}
    return null;
  }
}
