String reviewCountLabel(int count) =>
    '$count ${count == 1 ? 'review' : 'reviews'}';

class ReviewModel {
  final dynamic id;
  final dynamic productId;
  final String? userName;
  final double rating;
  final String comment;
  final DateTime createdAt;

  ReviewModel({
    required this.id,
    required this.productId,
    this.userName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  factory ReviewModel.fromJson(Map<String, dynamic> json) {
    return ReviewModel(
      id: json['id'],
      productId: json['product_id'] ?? json['productId'],
      userName:
          json['user_name'] ??
          json['customer_name'] ??
          json['name'] ??
          'Verified Customer',
      rating: double.tryParse(json['rating']?.toString() ?? '5.0') ?? 5.0,
      comment: json['comment'] ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class ReviewSummaryModel {
  final double avgRating;
  final int totalReviews;

  ReviewSummaryModel({required this.avgRating, required this.totalReviews});

  factory ReviewSummaryModel.fromJson(Map<String, dynamic> json) {
    return ReviewSummaryModel(
      avgRating:
          double.tryParse(json['avg_rating']?.toString() ?? '5.0') ?? 5.0,
      totalReviews: int.tryParse(json['total_reviews']?.toString() ?? '0') ?? 0,
    );
  }
}
