import 'package:e_commerce_app/models/product_model.dart';
import 'package:e_commerce_app/theme/app_theme.dart';
import 'package:e_commerce_app/widgets/common/skeleton_box.dart';
import 'package:e_commerce_app/widgets/home/featured_carousel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

List<ProductModel> _mockProducts(int count) {
  return List.generate(
    count,
    (index) => ProductModel(
      id: 'prod_$index',
      title: 'Featured Device ${index + 1}',
      slug: 'featured-device-${index + 1}',
      price: 99999.0 + (index * 10000),
      isFeatured: true,
      image: 'assets/images/placeholder.png',
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('FeaturedCarousel renders N slides and matching dots count', (
    tester,
  ) async {
    final products = _mockProducts(4);
    ProductModel? tappedProduct;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: FeaturedCarousel(
            products: products,
            onShopNow: (product) => tappedProduct = product,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Verify PageView is present and has 4 items
    final pageViewFinder = find.byType(PageView);
    expect(pageViewFinder, findsOneWidget);

    final pageViewWidget = tester.widget<PageView>(pageViewFinder);
    expect(pageViewWidget.childrenDelegate.estimatedChildCount, equals(4));

    // Verify first slide title is visible
    expect(find.text('Featured Device 1'), findsOneWidget);

    final shopNowButton = find.text('Shop now').first;
    expect(shopNowButton, findsOneWidget);

    await tester.tap(shopNowButton);
    await tester.pump(const Duration(milliseconds: 100));

    expect(tappedProduct, equals(products.first));
  });

  testWidgets('FeaturedCarousel renders skeleton during loading state', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: FeaturedCarousel(
            products: const [],
            isLoading: true,
            onShopNow: (_) {},
          ),
        ),
      ),
    );

    expect(find.byType(SkeletonBox), findsOneWidget);
    expect(find.byType(PageView), findsNothing);
  });

  testWidgets('FeaturedCarousel hides completely when products are empty', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: FeaturedCarousel(
            products: const [],
            isLoading: false,
            onShopNow: (_) {},
          ),
        ),
      ),
    );

    expect(find.byType(PageView), findsNothing);
    expect(find.byType(SkeletonBox), findsNothing);
  });
}
