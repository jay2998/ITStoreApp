import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../models/cms_model.dart';

class CmsProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();
  static const String _storageKey = 'zeescents_cms_pages_cache';

  List<CmsPageModel> _pages = [];
  CmsHeroModel _hero = CmsHeroModel();
  ShopHeaderModel _shopHeader = ShopHeaderModel();
  ShopPromoModel _shopPromo = ShopPromoModel();
  AboutStoryModel _aboutStory = AboutStoryModel();
  AboutPartnersModel _aboutPartners = AboutPartnersModel();
  List<TrustStatModel> _aboutStats = [];
  ContactInfoModel _contactInfo = ContactInfoModel();
  List<FaqItemModel> _contactFaqs = [];
  List<CollectionCardModel> _collectionCards = [];
  List<ReviewItemModel> _reviews = [];
  List<FragranceGuideCardModel> _fragranceGuides = [];
  BrandFilmModel _brandFilm = BrandFilmModel();
  StoreInfoModel _storeInfo = StoreInfoModel();

  bool _isLoading = false;
  bool _isReady = false;

  List<CmsPageModel> get pages => _pages;
  CmsHeroModel get hero => _hero;
  ShopHeaderModel get shopHeader => _shopHeader;
  ShopPromoModel get shopPromo => _shopPromo;
  AboutStoryModel get aboutStory => _aboutStory;
  AboutPartnersModel get aboutPartners => _aboutPartners;
  List<TrustStatModel> get aboutStats => _aboutStats;
  ContactInfoModel get contactInfo => _contactInfo;
  List<FaqItemModel> get contactFaqs => _contactFaqs;
  List<CollectionCardModel> get collectionCards => _collectionCards;
  List<ReviewItemModel> get reviews => _reviews;
  List<FragranceGuideCardModel> get fragranceGuides => _fragranceGuides;
  BrandFilmModel get brandFilm => _brandFilm;
  StoreInfoModel get storeInfo => _storeInfo;
  bool get isLoading => _isLoading;
  bool get isReady => _isReady;

  CmsProvider() {
    _initFromCacheAndFetch();
  }

  Future<void> _initFromCacheAndFetch() async {
    await _loadCachedData();
    await loadCmsData();
  }

  Future<void> _loadCachedData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedJson = prefs.getString(_storageKey);
      if (cachedJson != null && cachedJson.isNotEmpty) {
        final decoded = jsonDecode(cachedJson);
        if (decoded is List) {
          _processPages(decoded.map((e) => e as Map<String, dynamic>).toList());
          _isReady = true;
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  Future<void> loadCmsData() async {
    _isLoading = true;
    notifyListeners();

    try {
      final res = await _api.get(ApiEndpoints.cms);
      List<Map<String, dynamic>> rawPages = [];

      if (res.data is List) {
        rawPages = (res.data as List)
            .map((e) => e as Map<String, dynamic>)
            .toList();
      } else if (res.data is Map && res.data['data'] is List) {
        rawPages = (res.data['data'] as List)
            .map((e) => e as Map<String, dynamic>)
            .toList();
      }

      if (rawPages.isNotEmpty) {
        _processPages(rawPages);
        _isReady = true;

        // Persist to local storage for instant offline boot
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_storageKey, jsonEncode(rawPages));
        } catch (_) {}
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error loading CMS data: $e');
      }
    }

    try {
      final res = await _api.get(ApiEndpoints.storeInfo);
      if (res.data != null) {
        final data = res.data['data'] ?? res.data;
        if (data is Map<String, dynamic>) {
          _storeInfo = StoreInfoModel.fromJson(data);
        }
      }
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }

  void _processPages(List<Map<String, dynamic>> rawPages) {
    _pages = rawPages.map((p) => CmsPageModel.fromJson(p)).toList();

    for (final page in _pages) {
      if (page.id == 'home') {
        for (final sec in page.sections) {
          if (sec.id == 'hero') {
            _hero = CmsHeroModel.fromJson(sec.content);
          } else if (sec.id == 'collections') {
            final rawCards = sec.content['cards'];
            if (rawCards is List) {
              _collectionCards = rawCards
                  .map(
                    (c) =>
                        CollectionCardModel.fromJson(c as Map<String, dynamic>),
                  )
                  .toList();
            }
          } else if (sec.id == 'reviews') {
            final rawReviews = sec.content['reviews'];
            if (rawReviews is List) {
              _reviews = rawReviews
                  .map(
                    (r) => ReviewItemModel.fromJson(r as Map<String, dynamic>),
                  )
                  .toList();
            }
          } else if (sec.id == 'fragrance-guide') {
            final rawGuides = sec.content['cards'];
            if (rawGuides is List) {
              _fragranceGuides = rawGuides
                  .map(
                    (g) => FragranceGuideCardModel.fromJson(
                      g as Map<String, dynamic>,
                    ),
                  )
                  .toList();
            }
          } else if (sec.id == 'brand-film') {
            _brandFilm = BrandFilmModel.fromJson(sec.content);
          }
        }
      } else if (page.id == 'shop') {
        for (final sec in page.sections) {
          if (sec.id == 'header') {
            _shopHeader = ShopHeaderModel.fromJson(sec.content);
          } else if (sec.id == 'promos') {
            _shopPromo = ShopPromoModel.fromJson(sec.content);
          }
        }
      } else if (page.id == 'about') {
        for (final sec in page.sections) {
          if (sec.id == 'story') {
            _aboutStory = AboutStoryModel.fromJson(sec.content);
          } else if (sec.id == 'partners') {
            _aboutPartners = AboutPartnersModel.fromJson(sec.content);
          } else if (sec.id == 'stats') {
            final rawStats = sec.content['cards'];
            if (rawStats is List) {
              _aboutStats = rawStats
                  .map(
                    (s) => TrustStatModel.fromJson(s as Map<String, dynamic>),
                  )
                  .toList();
            }
          }
        }
      } else if (page.id == 'contact') {
        for (final sec in page.sections) {
          if (sec.id == 'info') {
            _contactInfo = ContactInfoModel.fromJson(sec.content);
          } else if (sec.id == 'faqs') {
            final rawFaqs = sec.content['faqs'];
            if (rawFaqs is List) {
              _contactFaqs = rawFaqs
                  .map((f) => FaqItemModel.fromJson(f as Map<String, dynamic>))
                  .toList();
            }
          }
        }
      }
    }
  }

  Map<String, dynamic>? getSectionContent(String pageId, String sectionId) {
    try {
      final page = _pages.firstWhere((p) => p.id == pageId);
      final section = page.sections.firstWhere((s) => s.id == sectionId);
      return section.content;
    } catch (_) {
      return null;
    }
  }
}
