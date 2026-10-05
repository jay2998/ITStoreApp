import 'package:intl/intl.dart';

class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _formatter = NumberFormat('#,##0', 'en_US');

  static String format(dynamic price) {
    if (price == null) return 'Rs. 0';
    final double numericPrice = double.tryParse(price.toString()) ?? 0.0;
    return 'Rs. ${_formatter.format(numericPrice.round())}';
  }
}
