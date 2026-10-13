import '../core/constants/app_assets.dart';
import '../core/utils/image_url.dart';

class CartItemModel {
  final dynamic id;
  final dynamic productId;
  final String title;
  final String? slug;
  final double price;
  final String? image;
  int quantity;
  final int maxStock;
  final bool hasStockKey;
  final int? stockValue;

  CartItemModel({
    required this.id,
    required this.productId,
    required this.title,
    this.slug,
    required this.price,
    this.image,
    required this.quantity,
    this.maxStock = 10,
    required this.hasStockKey,
    this.stockValue,
  });

  String get resolvedImage =>
      resolveImageUrl(image, fallback: AppAssets.fallbackProductImage);

  double get itemTotal => price * quantity;

  factory CartItemModel.fromJson(Map<String, dynamic> json) {
    String? imgUrl =
        json['image_url'] ??
        json['image'] ??
        json['primary_image'] ??
        json['thumbnail'];
    if (imgUrl == null && json['images'] != null) {
      if (json['images'] is List && (json['images'] as List).isNotEmpty) {
        imgUrl = json['images'][0]?.toString();
      } else if (json['images'] is String) {
        imgUrl = json['images'];
      }
    }
    if (imgUrl == null && json['product'] is Map) {
      final p = json['product'] as Map<String, dynamic>;
      imgUrl =
          p['image_url'] ??
          p['image'] ??
          (p['images'] is List && (p['images'] as List).isNotEmpty
              ? p['images'][0]
              : null);
    }

    final hasStockKey =
        json.containsKey('stock_quantity') ||
        (json['product'] is Map &&
            (json['product'] as Map).containsKey('stock_quantity'));
    final stockRaw =
        json['stock_quantity'] ?? json['product']?['stock_quantity'];
    final parsedStock = stockRaw != null
        ? int.tryParse(stockRaw.toString())
        : null;

    return CartItemModel(
      id: json['id'],
      productId: json['product_id'] ?? json['productId'] ?? json['id'],
      title:
          json['title'] ??
          json['name'] ??
          json['product']?['name'] ??
          json['product']?['title'] ??
          '',
      slug: json['slug'] ?? json['product']?['slug'],
      price:
          double.tryParse(
            json['price']?.toString() ??
                json['product']?['price']?.toString() ??
                '0',
          ) ??
          0.0,
      image: imgUrl,
      quantity: int.tryParse(json['quantity']?.toString() ?? '1') ?? 1,
      maxStock: parsedStock ?? 10,
      hasStockKey: hasStockKey,
      stockValue: parsedStock,
    );
  }
}

class CartModel {
  final List<CartItemModel> items;

  CartModel({required this.items});

  double get subtotal => items.fold(0.0, (sum, item) => sum + item.itemTotal);

  int get totalQuantity => items.fold(0, (sum, item) => sum + item.quantity);

  factory CartModel.fromJson(dynamic json) {
    List<CartItemModel> itemsList = [];
    if (json is List) {
      itemsList = json
          .map((e) => CartItemModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } else if (json is Map<String, dynamic>) {
      final list = json['items'] ?? json['data'];
      if (list is List) {
        itemsList = list
            .map((e) => CartItemModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    }
    return CartModel(items: itemsList);
  }
}
