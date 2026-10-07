class ApiEndpoints {
  ApiEndpoints._();

  static const String baseUrl =
      'https://api.itstore.alrehmaneyehospital.com/api';

  // Auth
  static const String login = '/auth/login';
  static const String signup = '/auth/signup';
  static const String signupRequestVerification =
      '/auth/signup/request-verification';
  static const String signupVerify = '/auth/signup/verify';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';
  static const String googleExchange = '/auth/google/exchange';
  static const String profile = '/auth/profile';

  // Catalog
  static const String products = '/products';
  static const String categories = '/categories';
  static String productBySlug(String slug) => '/products/$slug';

  // Reviews
  static String productReviews(dynamic productId) =>
      '/reviews/product/$productId';
  static const String reviews = '/reviews';

  // Cart
  static const String cart = '/cart';
  static const String cartItems = '/cart/items';
  static String cartItem(dynamic id) => '/cart/items/$id';

  // Wishlist
  static const String wishlist = '/wishlist';
  static String wishlistProduct(dynamic productId) => '/wishlist/$productId';

  // Promotions
  static const String validatePromo = '/promotions/validate';

  // Orders & Checkout
  static const String checkout = '/orders/checkout';
  static const String orders = '/orders';
  static String orderById(dynamic id) => '/orders/$id';
  static const String paymentAccounts = '/payments/accounts';
  static String jazzCashPay(dynamic orderId) =>
      '/payments/$orderId/jazzcash/pay';
  static String jazzCashStatus(dynamic orderId) =>
      '/payments/$orderId/jazzcash/status';

  // Contact
  static const String contact = '/contact';

  // CMS
  static const String cms = '/cms/pages';
  static const String storeInfo = '/admin/settings/public';
}
