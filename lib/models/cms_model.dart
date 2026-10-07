import '../core/constants/app_assets.dart';

/// Helper to resolve CMS image URLs consistently across the app.
String resolveCmsImage(
  String? url, {
  String fallback = AppAssets.fallbackHeroImage,
}) {
  if (url == null || url.trim().isEmpty) return fallback;
  final trimmed = url.trim();
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return trimmed;
  }
  final cleanPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
  return 'https://api.itstore.alrehmaneyehospital.com$cleanPath';
}

/// Generic CMS Section representation
class CmsSectionModel {
  final String id;
  final String name;
  final Map<String, dynamic> content;
  final int sortOrder;

  CmsSectionModel({
    required this.id,
    required this.name,
    required this.content,
    this.sortOrder = 0,
  });

  factory CmsSectionModel.fromJson(Map<String, dynamic> json) {
    dynamic rawContent = json['content'];
    Map<String, dynamic> parsedContent = {};
    if (rawContent is Map<String, dynamic>) {
      parsedContent = rawContent;
    }

    return CmsSectionModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      content: parsedContent,
      sortOrder: int.tryParse(json['sort_order']?.toString() ?? '0') ?? 0,
    );
  }
}

/// Generic CMS Page representation
class CmsPageModel {
  final String id;
  final String name;
  final List<CmsSectionModel> sections;

  CmsPageModel({required this.id, required this.name, required this.sections});

  factory CmsPageModel.fromJson(Map<String, dynamic> json) {
    final rawSections = json['sections'];
    List<CmsSectionModel> sectionList = [];
    if (rawSections is List) {
      sectionList = rawSections
          .map((s) => CmsSectionModel.fromJson(s as Map<String, dynamic>))
          .toList();
    }

    return CmsPageModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      sections: sectionList,
    );
  }

  CmsSectionModel? getSection(String sectionId) {
    try {
      return sections.firstWhere((s) => s.id == sectionId);
    } catch (_) {
      return null;
    }
  }
}

/// Home Page Hero Banner
class CmsHeroModel {
  final bool isVisible;
  final String? badgeLabel;
  final String? badgeText;
  final String heading;
  final String subtext;
  final String primaryLabel;
  final String primaryLink;
  final String? secondaryLabel;
  final String? secondaryLink;
  final String? image;
  final int overlay;
  final String textAlign;

  CmsHeroModel({
    this.isVisible = true,
    this.badgeLabel = 'Technology, simplified',
    this.badgeText = 'NEW SEASON 2026',
    this.heading = 'Upgrade the way you live.',
    this.subtext = 'Discover dependable tech, from everyday essentials to your next favourite device.',
    this.primaryLabel = 'Shop all products',
    this.primaryLink = '/shops',
    this.secondaryLabel = 'Explore IT Store',
    this.secondaryLink = '/about',
    this.image,
    this.overlay = 52,
    this.textAlign = 'left',
  });

  String get resolvedImage =>
      resolveCmsImage(image, fallback: AppAssets.fallbackHeroImage);

  factory CmsHeroModel.fromJson(Map<String, dynamic> json) {
    String? badgeStr = json['badge'] is String ? json['badge'] : null;
    String? bLabel = json['badge'] is Map
        ? json['badge']['label']
        : json['badgeLabel'];
    String? bText = json['badge'] is Map
        ? json['badge']['text']
        : json['badgeText'];

    if (badgeStr != null && badgeStr.contains('·')) {
      final parts = badgeStr.split('·');
      bLabel = parts.first.trim();
      bText = parts.sublist(1).join('·').trim();
    } else if (badgeStr != null) {
      bLabel = badgeStr;
    }

    return CmsHeroModel(
      isVisible: json['isVisible'] ?? true,
      badgeLabel: bLabel ?? 'Technology, simplified',
      badgeText: bText ?? 'NEW SEASON 2026',
      heading: json['heading'] ?? 'Upgrade the way you live.',
      subtext: json['subtext'] ?? 'Discover dependable tech, from everyday essentials to your next favourite device.',
      primaryLabel: json['primaryLabel'] ?? 'Shop all products',
      primaryLink: json['primaryLink'] ?? '/shops',
      secondaryLabel: json['secondaryLabel'] ?? 'Explore IT Store',
      secondaryLink: json['secondaryLink'] ?? '/about',
      image: json['image'] ?? json['banner_image'] ?? json['hero_image'],
      overlay: int.tryParse(json['overlay']?.toString() ?? '52') ?? 52,
      textAlign: json['textAlign'] ?? 'left',
    );
  }
}

/// Collection Card Model
class CollectionCardModel {
  final String image;
  final String wearType;
  final String wearBadge;
  final String title1;
  final String title2;
  final String priceFrom;
  final String priceTo;
  final bool reverse;

  CollectionCardModel({
    required this.image,
    required this.wearType,
    required this.wearBadge,
    required this.title1,
    required this.title2,
    required this.priceFrom,
    required this.priceTo,
    this.reverse = false,
  });

  String get resolvedImage => resolveCmsImage(image);

  factory CollectionCardModel.fromJson(Map<String, dynamic> json) {
    return CollectionCardModel(
      image: json['images'] ?? json['image'] ?? '',
      wearType: json['wearType'] ?? 'Signature',
      wearBadge: json['wearBadge'] ?? '2026',
      title1: json['title1'] ?? '',
      title2: json['title2'] ?? '',
      priceFrom: json['priceFrom'] ?? 'Rs. 3,500',
      priceTo: json['priceTo'] ?? 'Rs. 8,500',
      reverse: json['reverse'] == true,
    );
  }
}

/// Brand Film / Video Section Model
class BrandFilmModel {
  final String heading;
  final String subtext;
  final String videoUrl;
  final String primaryLabel;
  final String primaryLink;
  final String? secondaryLabel;
  final String? secondaryLink;

  BrandFilmModel({
    this.heading = 'Technology for every moment',
    this.subtext = 'We source reliable, long-lasting tech from trusted brands and carefully chosen suppliers.',
    this.videoUrl = '',
    this.primaryLabel = 'More About Us',
    this.primaryLink = '/about',
    this.secondaryLabel = 'Contact Us',
    this.secondaryLink = '/contact',
  });

  factory BrandFilmModel.fromJson(Map<String, dynamic> json) {
    return BrandFilmModel(
      heading: json['heading'] ?? 'Technology for every moment',
      subtext: json['subtext'] ?? 'We source reliable, long-lasting tech from trusted brands and carefully chosen suppliers.',
      videoUrl: json['video_url'] ?? '',
      primaryLabel: json['primaryLabel'] ?? 'More About Us',
      primaryLink: json['primaryLink'] ?? '/about',
      secondaryLabel: json['secondaryLabel'],
      secondaryLink: json['secondaryLink'],
    );
  }
}

/// Customer Review Item Model
class ReviewItemModel {
  final String name;
  final String role;
  final String avatar;
  final String text;
  final double rating;
  final int reviewCount;

  ReviewItemModel({
    required this.name,
    required this.role,
    required this.avatar,
    required this.text,
    required this.rating,
    this.reviewCount = 1,
  });

  String get resolvedAvatar => resolveCmsImage(avatar, fallback: '');

  factory ReviewItemModel.fromJson(Map<String, dynamic> json) {
    return ReviewItemModel(
      name: json['name'] ?? 'Verified Customer',
      role: json['role'] ?? 'Tech Enthusiast',
      avatar: json['avatar'] ?? '',
      text: json['text'] ?? '',
      rating: double.tryParse(json['rating']?.toString() ?? '5.0') ?? 5.0,
      reviewCount: int.tryParse(json['reviewCount']?.toString() ?? '1') ?? 1,
    );
  }
}

/// Fragrance Guide Card Model
class FragranceGuideCardModel {
  final int id;
  final String title;
  final String description;
  final String style01;
  final String style02;

  FragranceGuideCardModel({
    required this.id,
    required this.title,
    required this.description,
    required this.style01,
    required this.style02,
  });

  String get resolvedStyle01 => resolveCmsImage(style01);
  String get resolvedStyle02 => resolveCmsImage(style02);

  factory FragranceGuideCardModel.fromJson(Map<String, dynamic> json) {
    return FragranceGuideCardModel(
      id: int.tryParse(json['id']?.toString() ?? '1') ?? 1,
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      style01: json['style01'] ?? '',
      style02: json['style02'] ?? '',
    );
  }
}

/// Shop Page Header Banner & Promo Model
class ShopHeaderModel {
  final String title;
  final String subtitle;
  final String? image;

  ShopHeaderModel({
    this.title = 'Explore Catalog',
    this.subtitle = 'Find all tech essentials, devices and gadgets.',
    this.image,
  });

  String get resolvedImage => resolveCmsImage(
    image,
    fallback: 'https://images.unsplash.com/photo-1496181133206-80ce9b88a853?auto=format&fit=crop&w=1200&q=85',
  );

  factory ShopHeaderModel.fromJson(Map<String, dynamic> json) {
    return ShopHeaderModel(
      title: json['title'] ?? 'Explore Catalog',
      subtitle:
          json['subtitle'] ?? 'Find all tech essentials, devices and gadgets.',
      image: json['image'] ?? json['banner_image'],
    );
  }
}

class ShopPromoModel {
  final String? bannerText;

  ShopPromoModel({this.bannerText});

  factory ShopPromoModel.fromJson(Map<String, dynamic> json) {
    return ShopPromoModel(
      bannerText: json['banner_text'] ?? json['text'] ?? json['promo'],
    );
  }
}

/// About Page Models
class AboutStoryModel {
  final String badgeLabel;
  final String badgeText;
  final String title;
  final String content;
  final String? image;

  AboutStoryModel({
    this.badgeLabel = 'Our Story',
    this.badgeText = 'Crafting Experiences',
    this.title = 'Crafting Reliable Technology',
    this.content = 'We believe great technology is built with thoughtful design, quality components, and attention to every detail.',
    this.image,
  });

  String get resolvedImage => resolveCmsImage(
    image,
    fallback: 'https://images.unsplash.com/photo-1592945403244-b3fbafd7f539?auto=format&fit=crop&w=1200&q=85',
  );

  factory AboutStoryModel.fromJson(Map<String, dynamic> json) {
    return AboutStoryModel(
      badgeLabel: json['badgeLabel'] ?? 'Our Story',
      badgeText: json['badgeText'] ?? 'Crafting Experiences',
      title: json['title'] ?? 'Crafting Reliable Technology',
      content: json['content'] ?? 'We believe great technology is built with thoughtful design, quality components, and attention to every detail.',
      image: json['image'],
    );
  }
}

class TrustStatModel {
  final int id;
  final String image;
  final String stat;
  final String label;

  TrustStatModel({
    required this.id,
    required this.image,
    required this.stat,
    required this.label,
  });

  String get resolvedImage => resolveCmsImage(image);

  factory TrustStatModel.fromJson(Map<String, dynamic> json) {
    return TrustStatModel(
      id: int.tryParse(json['id']?.toString() ?? '1') ?? 1,
      image: json['image'] ?? '',
      stat: json['stat'] ?? '',
      label: json['label'] ?? '',
    );
  }
}

class AboutPartnersModel {
  final String trustText;
  final String rating;
  final String ratingColor;
  final List<String> avatars;
  final List<String> logos;

  AboutPartnersModel({
    this.trustText = 'Trusted by 1k+ customers',
    this.rating = '4.9/5',
    this.ratingColor = '#ff6a00',
    this.avatars = const [],
    this.logos = const [],
  });

  factory AboutPartnersModel.fromJson(Map<String, dynamic> json) {
    List<String> parseList(dynamic val) {
      if (val is List) return val.map((e) => e.toString()).toList();
      if (val is String) {
        return val
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
      }
      return [];
    }

    return AboutPartnersModel(
      trustText: json['trustText'] ?? 'Trusted by 1k+ customers',
      rating: json['rating'] ?? '4.9/5',
      ratingColor: json['ratingColor'] ?? '#ff6a00',
      avatars: parseList(json['avatars']),
      logos: parseList(json['logos']),
    );
  }
}

/// Contact Page Models
class ContactInfoModel {
  final String email;
  final String phone;
  final String address;
  final String hours;

  ContactInfoModel({
    this.email = 'support@itstore.com',
    this.phone = '+92 300 1234567',
    this.address = 'Lahore, Pakistan',
    this.hours = 'Mon–Fri, 9am to 6pm',
  });

  factory ContactInfoModel.fromJson(Map<String, dynamic> json) {
    return ContactInfoModel(
      email: json['email'] ?? 'support@itstore.com',
      phone: json['phone'] ?? '+92 300 1234567',
      address: json['address'] ?? 'Lahore, Pakistan',
      hours: json['hours'] ?? 'Mon–Fri, 9am to 6pm',
    );
  }
}

class FaqItemModel {
  final int id;
  final String question;
  final String answer;

  FaqItemModel({
    required this.id,
    required this.question,
    required this.answer,
  });

  factory FaqItemModel.fromJson(Map<String, dynamic> json) {
    return FaqItemModel(
      id: int.tryParse(json['id']?.toString() ?? '1') ?? 1,
      question: json['question'] ?? '',
      answer: json['answer'] ?? '',
    );
  }
}

/// Store Info Model
class StoreInfoModel {
  final String name;
  final String phone;
  final String email;
  final String address;
  final double freeShippingThreshold;
  final double standardShippingFee;

  StoreInfoModel({
    this.name = 'IT Store',
    this.phone = '+92 300 000 0000',
    this.email = 'hello@itstore.com',
    this.address = 'Lahore, Pakistan',
    this.freeShippingThreshold = 3000.0,
    this.standardShippingFee = 250.0,
  });

  factory StoreInfoModel.fromJson(Map<String, dynamic> json) {
    return StoreInfoModel(
      name: json['name'] ?? 'IT Store',
      phone: json['phone'] ?? json['contact_phone'] ?? '+92 300 000 0000',
      email: json['supportEmail'] ?? json['email'] ?? 'hello@itstore.com',
      address: json['address'] ?? 'Lahore, Pakistan',
      freeShippingThreshold:
          double.tryParse(
            json['free_shipping_threshold']?.toString() ?? '3000',
          ) ??
          3000.0,
      standardShippingFee:
          double.tryParse(json['standard_shipping_fee']?.toString() ?? '250') ??
          250.0,
    );
  }
}
