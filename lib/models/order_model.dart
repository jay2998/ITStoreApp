import 'cart_model.dart';

class OrderAddress {
  final String fullName;
  final String phone;
  final String street;
  final String city;
  final String postalCode;
  final String country;

  OrderAddress({
    required this.fullName,
    required this.phone,
    required this.street,
    required this.city,
    required this.postalCode,
    this.country = 'Pakistan',
  });

  factory OrderAddress.fromJson(Map<String, dynamic> json) {
    return OrderAddress(
      fullName: json['fullName'] ?? json['full_name'] ?? json['name'] ?? '',
      phone: json['phone'] ?? '',
      street: json['street'] ?? json['address'] ?? '',
      city: json['city'] ?? '',
      postalCode: json['postalCode'] ?? json['postal_code'] ?? '',
      country: json['country'] ?? 'Pakistan',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fullName': fullName,
      'phone': phone,
      'street': street,
      'city': city,
      'postalCode': postalCode,
      'country': country,
    };
  }
}

class ShipmentModel {
  final String? courier;
  final String? trackingNumber;
  final String? trackingUrl;

  ShipmentModel({this.courier, this.trackingNumber, this.trackingUrl});

  factory ShipmentModel.fromJson(Map<String, dynamic> json) {
    return ShipmentModel(
      courier: json['courier'],
      trackingNumber: json['tracking_number'] ?? json['trackingNumber'],
      trackingUrl: json['tracking_url'] ?? json['trackingUrl'],
    );
  }
}

class OrderModel {
  final dynamic id;
  final DateTime date;
  final String status;
  final double total;
  final double subtotal;
  final double shippingFee;
  final double discount;
  final String paymentMethod;
  final OrderAddress? address;
  final List<CartItemModel> items;
  final ShipmentModel? shipment;
  final DateTime? confirmedAt;
  final DateTime? shippedAt;
  final DateTime? deliveredAt;

  OrderModel({
    required this.id,
    required this.date,
    required this.status,
    required this.total,
    required this.subtotal,
    this.shippingFee = 0.0,
    this.discount = 0.0,
    required this.paymentMethod,
    this.address,
    this.items = const [],
    this.shipment,
    this.confirmedAt,
    this.shippedAt,
    this.deliveredAt,
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    DateTime parsedDate = DateTime.now();
    if (json['date'] != null || json['created_at'] != null) {
      parsedDate =
          DateTime.tryParse(json['date'] ?? json['created_at']) ??
          DateTime.now();
    }

    List<CartItemModel> orderItems = [];
    if (json['items'] is List) {
      orderItems = (json['items'] as List)
          .map((i) => CartItemModel.fromJson(i as Map<String, dynamic>))
          .toList();
    }

    OrderAddress? parsedAddress;
    if (json['address'] is Map<String, dynamic>) {
      parsedAddress = OrderAddress.fromJson(json['address']);
    } else if (json['shipping_address'] is Map<String, dynamic>) {
      parsedAddress = OrderAddress.fromJson(json['shipping_address']);
    }

    ShipmentModel? parsedShipment;
    if (json['shipment'] is Map<String, dynamic>) {
      parsedShipment = ShipmentModel.fromJson(json['shipment']);
    }

    return OrderModel(
      id: json['id'] ?? json['order_id'] ?? json['orderId'],
      date: parsedDate,
      status: (json['status'] ?? 'pending').toString().toLowerCase(),
      total: double.tryParse(json['total']?.toString() ?? '0') ?? 0.0,
      subtotal:
          double.tryParse(
            json['subtotal']?.toString() ?? json['total']?.toString() ?? '0',
          ) ??
          0.0,
      shippingFee:
          double.tryParse(json['shipping_fee']?.toString() ?? '0') ?? 0.0,
      discount: double.tryParse(json['discount']?.toString() ?? '0') ?? 0.0,
      paymentMethod: json['payment_method'] ?? json['paymentMethod'] ?? 'cod',
      address: parsedAddress,
      items: orderItems,
      shipment: parsedShipment,
      confirmedAt: json['confirmed_at'] != null
          ? DateTime.tryParse(json['confirmed_at'])
          : null,
      shippedAt: json['shipped_at'] != null
          ? DateTime.tryParse(json['shipped_at'])
          : null,
      deliveredAt: json['delivered_at'] != null
          ? DateTime.tryParse(json['delivered_at'])
          : null,
    );
  }
}
