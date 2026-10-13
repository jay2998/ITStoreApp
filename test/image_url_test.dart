import 'package:e_commerce_app/core/constants/app_assets.dart';
import 'package:e_commerce_app/core/utils/image_url.dart';
import 'package:e_commerce_app/models/cart_model.dart';
import 'package:e_commerce_app/models/cms_model.dart';
import 'package:e_commerce_app/models/product_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveImageUrl', () {
    const apiHost = 'api.itstore.alrehmaneyehospital.com';

    test('upgrades an http URL on the API host to https', () {
      expect(
        resolveImageUrl('http://$apiHost/uploads/amber.jpg'),
        'https://$apiHost/uploads/amber.jpg',
      );
    });

    test('keeps the query string when upgrading to https', () {
      expect(
        resolveImageUrl('http://$apiHost/img.png?w=1200&q=80'),
        'https://$apiHost/img.png?w=1200&q=80',
      );
    });

    test('leaves https URLs untouched', () {
      expect(
        resolveImageUrl('https://$apiHost/img.png'),
        'https://$apiHost/img.png',
      );
      expect(
        resolveImageUrl('https://cdn.example.com/hosted.png'),
        'https://cdn.example.com/hosted.png',
      );
    });

    test('leaves http URLs for other hosts unchanged', () {
      expect(
        resolveImageUrl('http://insecure.example.com/pic.jpg'),
        'http://insecure.example.com/pic.jpg',
      );
    });

    test('prefixes relative paths with the https API origin', () {
      expect(
        resolveImageUrl('/uploads/amber.jpg'),
        'https://$apiHost/uploads/amber.jpg',
      );
      expect(
        resolveImageUrl('uploads/amber.jpg'),
        'https://$apiHost/uploads/amber.jpg',
      );
    });

    test('returns the fallback for null or blank input', () {
      expect(resolveImageUrl(null, fallback: 'fb'), 'fb');
      expect(resolveImageUrl('', fallback: 'fb'), 'fb');
      expect(resolveImageUrl('   ', fallback: 'fb'), 'fb');
      expect(resolveImageUrl(null), '');
    });
  });

  group('model resolvers route through the helper', () {
    const apiHost = 'api.itstore.alrehmaneyehospital.com';

    test('resolveCmsImage upgrades http on the API host', () {
      expect(
        resolveCmsImage('http://$apiHost/banners/hero.jpg'),
        'https://$apiHost/banners/hero.jpg',
      );
    });

    test('resolveCmsImage honours a custom fallback', () {
      expect(resolveCmsImage(null, fallback: 'x'), 'x');
      expect(resolveCmsImage('', fallback: 'x'), 'x');
      expect(
        resolveCmsImage(null, fallback: AppAssets.fallbackHeroImage),
        AppAssets.fallbackHeroImage,
      );
    });

    test('ProductModel.mainImage upgrades http on the API host', () {
      final product = ProductModel.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'P',
        'slug': 'p',
        'price': 100,
        'image': 'http://$apiHost/uploads/p.jpg',
      });
      expect(product.mainImage, 'https://$apiHost/uploads/p.jpg');
      expect(product.allImages.first, 'https://$apiHost/uploads/p.jpg');
    });

    test('CartItemModel.resolvedImage upgrades http on the API host', () {
      final item = CartItemModel.fromJson(<String, dynamic>{
        'id': 1,
        'product_id': 2,
        'title': 'P',
        'price': 100,
        'quantity': 1,
        'image_url': 'http://$apiHost/uploads/c.jpg',
      });
      expect(item.resolvedImage, 'https://$apiHost/uploads/c.jpg');
    });

    test('non-API http hosts are left alone by the model resolvers', () {
      final item = CartItemModel.fromJson(<String, dynamic>{
        'id': 1,
        'product_id': 2,
        'title': 'P',
        'price': 100,
        'quantity': 1,
        'image_url': 'http://plain.example.com/c.jpg',
      });
      expect(item.resolvedImage, 'http://plain.example.com/c.jpg');
    });
  });
}
