import '../core/constants/app_assets.dart';
import '../core/utils/image_url.dart';

class ProductModel {
  final dynamic id;
  final String title;
  final String slug;
  final String? description;
  final double price;
  final double? originalPrice;
  final String? image;
  final List<String> images;
  final int stockQuantity;
  final String? categoryName;
  final double rating;
  final int reviewCount;
  final String? topNotes;
  final String? heartNotes;
  final String? baseNotes;
  final bool isFeatured;
  final bool isNewArrival;
  final bool isBestSeller;

  /// Colour options as hex strings (`#RRGGBB` or `#RGB`), used for the card
  /// swatches. Empty when the catalogue has no colour data.
  final List<String> colors;

  ProductModel({
    required this.id,
    required this.title,
    required this.slug,
    this.description,
    required this.price,
    this.originalPrice,
    this.image,
    this.images = const [],
    this.stockQuantity = 10,
    this.categoryName,
    this.rating = 5.0,
    this.reviewCount = 0,
    this.topNotes,
    this.heartNotes,
    this.baseNotes,
    this.isFeatured = false,
    this.isNewArrival = false,
    this.isBestSeller = false,
    this.colors = const [],
  });

  bool get isSoldOut => stockQuantity <= 0;

  bool get hasDiscount => originalPrice != null && originalPrice! > price;

  int get discountPercentage {
    if (!hasDiscount || originalPrice == 0) return 0;
    return (((originalPrice! - price) / originalPrice!) * 100).round();
  }

  String get mainImage {
    if (image != null && image!.isNotEmpty) {
      return resolveImageUrl(image);
    }
    if (images.isNotEmpty) {
      return resolveImageUrl(images.first);
    }
    return AppAssets.fallbackProductImage;
  }

  List<String> get allImages {
    final list = <String>[];
    if (image != null && image!.isNotEmpty) list.add(mainImage);
    for (final img in images) {
      final resolved = resolveImageUrl(img);
      if (!list.contains(resolved)) {
        list.add(resolved);
      }
    }
    if (list.isEmpty) list.add(AppAssets.fallbackProductImage);
    return list;
  }

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    List<String> parsedImages = [];
    if (json['images'] != null) {
      if (json['images'] is List) {
        parsedImages = (json['images'] as List)
            .map((e) => e.toString())
            .toList();
      } else if (json['images'] is String) {
        parsedImages = [json['images'].toString()];
      }
    }

    final List<String> parsedColors = <String>[];
    final dynamic rawColors =
        json['colors'] ??
        json['colour_options'] ??
        json['color_options'] ??
        json['color'];
    if (rawColors is List) {
      for (final entry in rawColors) {
        final value = entry.toString().trim();
        if (value.isNotEmpty) parsedColors.add(value);
      }
    } else if (rawColors is String && rawColors.trim().isNotEmpty) {
      for (final entry in rawColors.split(',')) {
        final value = entry.trim();
        if (value.isNotEmpty) parsedColors.add(value);
      }
    }

    final double priceVal =
        double.tryParse(json['price']?.toString() ?? '0') ?? 0.0;
    final double? origVal = json['original_price'] != null
        ? double.tryParse(json['original_price'].toString())
        : (json['compare_at_price'] != null
              ? double.tryParse(json['compare_at_price'].toString())
              : null);

    return ProductModel(
      id: json['id'],
      title: json['name'] ?? json['title'] ?? '',
      slug: json['slug'] ?? (json['id']?.toString() ?? ''),
      description: json['description'],
      price: priceVal,
      originalPrice: origVal,
      image: json['image'] ?? json['thumbnail'] ?? json['primary_image'],
      images: parsedImages,
      stockQuantity:
          int.tryParse(json['stock_quantity']?.toString() ?? '10') ?? 10,
      categoryName: json['category_name'] ?? json['category'],
      rating:
          double.tryParse(
            json['avg_rating']?.toString() ??
                json['rating']?.toString() ??
                '5.0',
          ) ??
          5.0,
      reviewCount:
          int.tryParse(
            json['review_count']?.toString() ??
                json['total_reviews']?.toString() ??
                '0',
          ) ??
          0,
      topNotes: json['top_notes'],
      heartNotes: json['heart_notes'] ?? json['middle_notes'],
      baseNotes: json['base_notes'],
      isFeatured: json['is_featured'] == true || json['is_featured'] == 1,
      isNewArrival:
          json['is_new_arrival'] == true ||
          json['is_new'] == true ||
          json['is_new_arrival'] == 1,
      isBestSeller:
          json['is_best_seller'] == true || json['is_best_seller'] == 1,
      colors: parsedColors,
    );
  }
}
