class PromoModel {
  final bool isValid;
  final String code;
  final double discount;
  final String? discountType;
  final double? discountValue;
  final String? message;

  PromoModel({
    required this.isValid,
    required this.code,
    required this.discount,
    this.discountType,
    this.discountValue,
    this.message,
  });

  factory PromoModel.fromJson(Map<String, dynamic> json) {
    return PromoModel(
      isValid: json['valid'] == true || json['success'] == true,
      code: json['promo_code'] ?? json['code'] ?? '',
      discount: double.tryParse(json['discount']?.toString() ?? '0') ?? 0.0,
      discountType: json['discount_type'],
      discountValue: double.tryParse(json['discount_value']?.toString() ?? '0'),
      message: json['message'],
    );
  }
}
