import 'dart:io';

/// Deterministic fixture data shaped exactly like the live payloads from
/// https://api.itstore.alrehmaneyehospital.com/api, so every screen renders
/// with realistic content and no network access.
class AppFixtures {
  static const String apiBase = 'https://api.itstore.alrehmaneyehospital.com';

  /// Origin of the loopback server that serves the local product photos.
  /// Set once per run by `AppFixtures.configureImages`.
  static String imageOrigin = apiBase;

  /// Local fixture image file names, served by `LocalImageServer`.
  static const List<String> imageFiles = <String>[
    'img1.webp',
    'img2.webp',
    'img3.webp',
    'img4.jpg',
    'img21.jpg',
    'img22.jpg',
    'img23.jpg',
    'img24.jpg',
    'img7.jpg',
    'img8.jpg',
    'img9.jpg',
    'img10.jpg',
  ];

  /// Points every image URL at the live loopback image server.
  static void configureImages(String origin) {
    imageOrigin = origin;
  }

  /// Product photography URLs, in the order the fixtures reference them.
  static List<String> get imageUrls =>
      imageFiles.map((f) => '$imageOrigin/images/$f').toList(growable: false);

  static List<Map<String, dynamic>> _products() {
    final rows = <List<Object?>>[
      // Columns: 0 name, 1 slug, 2 price, 3 original, 4 stock, 5 category,
      // 6 rating, 7 review count, 8 description, 9 featured, 10 new arrival,
      // 11 best seller, 12 colour options.
      <Object?>[
        'Samsung Galaxy S24 Ultra',
        'samsung-galaxy-s24-ultra',
        189999.0,
        214999.0,
        12,
        'Smartphones',
        4.8,
        214,
        'Snapdragon 8 Gen 3, 200MP camera, titanium frame and a 6.8" QHD+ display.',
        true,
        false,
        true,
        <String>['#1B1B1B', '#C0C0C0', '#0A7BC4'],
      ],
      <Object?>[
        'Apple MacBook Air M3 13"',
        'apple-macbook-air-m3-13',
        164999.0,
        179999.0,
        8,
        'Laptops',
        4.9,
        388,
        'M3 chip, 8GB unified memory, 256GB SSD and a 13.6" Liquid Retina display.',
        true,
        true,
        false,
        <String>['#C0C0C0', '#D9C7A7'],
      ],
      <Object?>[
        'Sony WH-1000XM5 Headphones',
        'sony-wh-1000xm5-headphones',
        64999.0,
        null,
        21,
        'Audio',
        4.7,
        512,
        'Industry-leading noise cancellation with 30 hours of battery life.',
        false,
        true,
        false,
        <String>['#1B1B1B', '#C0C0C0'],
      ],
      <Object?>[
        'HP EliteBook 840 G7',
        'hp-elitebook-840-g7',
        64000.0,
        null,
        9,
        'Laptops',
        4.4,
        76,
        'Core i5 10th Gen, 8GB RAM, 256GB SSD, 14.1" display - slightly used.',
        false,
        false,
        false,
        <String>['#C0C0C0', '#1B1B1B'],
      ],
      <Object?>[
        'ASUS ROG Strix G16',
        'asus-rog-strix-g16',
        219999.0,
        249999.0,
        5,
        'Gaming',
        4.6,
        143,
        'RTX 4070, 16" 240Hz QHD+ display and a vapour chamber cooling system.',
        false,
        true,
        false,
        <String>['#1B1B1B', '#C0392B'],
      ],
      <Object?>[
        'Canon EOS R6 Mark II',
        'canon-eos-r6-mark-ii',
        289999.0,
        315999.0,
        4,
        'Cameras',
        4.9,
        61,
        '24.2MP full-frame sensor with 6fps burst and 4K 60p oversampled video.',
        false,
        false,
        true,
        <String>['#1B1B1B', '#C0C0C0'],
      ],
      <Object?>[
        'Bose QuietComfort Ultra',
        'bose-quietcomfort-ultra',
        74999.0,
        null,
        17,
        'Audio',
        4.7,
        289,
        'Immersive audio with CustomTune calibration and 24 hours of battery.',
        false,
        false,
        false,
        <String>['#1B1B1B', '#F5F5F5', '#2E7D32'],
      ],
      <Object?>[
        'Dell UltraSharp U2723QE',
        'dell-ultrasharp-u2723qe',
        89999.0,
        104999.0,
        6,
        'Monitors',
        4.5,
        97,
        '27" 4K IPS Black panel with 90W USB-C power delivery.',
        false,
        false,
        false,
        <String>['#1B1B1B', '#C0C0C0'],
      ],
      <Object?>[
        'Logitech MX Master 3S',
        'logitech-mx-master-3s',
        24999.0,
        29999.0,
        30,
        'Accessories',
        4.8,
        402,
        'Quiet clicks, an 8K DPI sensor and MagSpeed electromagnetic scrolling.',
        false,
        false,
        false,
        <String>['#1B1B1B', '#E8A0BF'],
      ],
      <Object?>[
        'Apple Watch Series 9',
        'apple-watch-series-9',
        89999.0,
        null,
        14,
        'Wearables',
        4.7,
        331,
        'Double tap gesture, 2000 nits display and all-day battery life.',
        false,
        true,
        false,
        <String>['#1B1B1B', '#E8A0BF', '#C9A24B'],
      ],
      <Object?>[
        'Nintendo Switch OLED',
        'nintendo-switch-oled',
        99999.0,
        119999.0,
        11,
        'Gaming',
        4.8,
        623,
        '7" OLED display, 64GB of storage and wide-adjustable stand.',
        false,
        false,
        false,
        <String>['#1B1B1B', '#C0392B', '#0A7BC4'],
      ],
      <Object?>[
        'Google Pixel 8 Pro',
        'google-pixel-8-pro',
        149999.0,
        null,
        0,
        'Smartphones',
        4.6,
        188,
        'Tensor G3 chip, 6.7" LTPO display and a 50MP main camera.',
        false,
        false,
        false,
        <String>['#1B1B1B', '#F5F5F5', '#2E7D32'],
      ],
    ];

    return <Map<String, dynamic>>[
      for (var i = 0; i < rows.length; i++)
        <String, dynamic>{
          'id': i + 1,
          'name': rows[i][0],
          'slug': rows[i][1],
          'price': (rows[i][2] as double).toStringAsFixed(2),
          'original_price': rows[i][3],
          'final_price': rows[i][2],
          'stock_quantity': rows[i][4],
          'status': 'active',
          'category_name': rows[i][5],
          'category_slug': (rows[i][5] as String).toLowerCase(),
          'description': rows[i][8],
          'image_url': imageUrls[i % imageUrls.length],
          'images': <String>[imageUrls[i % imageUrls.length]],
          'avg_rating': rows[i][6],
          'review_count': rows[i][7],
          'is_featured': rows[i][9],
          'is_new_arrival': rows[i][10],
          'is_best_seller': rows[i][11],
          'colors': rows[i][12],
          'is_returnable': 1,
        },
    ];
  }

  static Map<String, dynamic> productsPayload() {
    return <String, dynamic>{
      'success': true,
      'data': _products(),
      'pagination': <String, dynamic>{
        'page': 1,
        'limit': 20,
        'total': 12,
        'totalPages': 1,
      },
    };
  }

  static Map<String, dynamic> _product(String id, String name, String slug) {
    final all = _products();
    final match = all.where((p) => p['id'].toString() == id);
    return match.isEmpty ? all.first : match.first;
  }

  static Map<String, dynamic> categoriesPayload() {
    return <String, dynamic>{
      'success': true,
      'data': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 6,
          'name': 'Laptops',
          'slug': 'laptops',
          'product_count': 2,
          'description':
              'Portable computers for study, work and creative projects.',
        },
        <String, dynamic>{
          'id': 5,
          'name': 'Smartphones',
          'slug': 'smartphones',
          'product_count': 2,
          'description':
              'Phones and mobile accessories for work and everyday life.',
        },
        <String, dynamic>{
          'id': 7,
          'name': 'Gaming',
          'slug': 'gaming',
          'product_count': 2,
          'description':
              'Gaming gear built for play, streaming and performance.',
        },
        <String, dynamic>{
          'id': 8,
          'name': 'Audio',
          'slug': 'audio',
          'product_count': 2,
          'description': 'Headphones, speakers and audio essentials.',
        },
        <String, dynamic>{
          'id': 9,
          'name': 'Cameras',
          'slug': 'cameras',
          'product_count': 1,
          'description': 'Cameras and accessories for capturing every moment.',
        },
        <String, dynamic>{
          'id': 2,
          'name': 'Fresh & Citrus',
          'slug': 'fresh-citrus',
          'product_count': 0,
        },
      ],
    };
  }

  static Map<String, dynamic> storeInfoPayload() {
    return <String, dynamic>{
      'success': true,
      'data': <String, dynamic>{
        'name': 'IT Store',
        'supportEmail': 'support@itstore.pk',
        'phone': '+92 300 1234567',
        'address': 'Pakistan',
        'shipping': <String, dynamic>{
          'flatRate': 200,
          'freeThreshold': 5000,
          'codEnabled': true,
        },
      },
    };
  }

  static Map<String, dynamic> paymentAccountsPayload() {
    return <String, dynamic>{
      'success': true,
      'data': <String, dynamic>{
        'jazzcash': <String, dynamic>{'online': true, 'demo': false},
      },
    };
  }

  /// The live API returns `data` as a bare list of line items, which is the
  /// only shape `CartModel` unwraps, so the fixture matches that.
  static Map<String, dynamic> cartPayload() {
    return <String, dynamic>{
      'success': true,
      'data': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 11,
          'product_id': 1,
          'title': 'Samsung Galaxy S24 Ultra',
          'slug': 'samsung-galaxy-s24-ultra',
          'price': 189999.0,
          'quantity': 1,
          'stock_quantity': 12,
          'image_url': imageUrls[0],
        },
        <String, dynamic>{
          'id': 12,
          'product_id': 3,
          'title': 'Sony WH-1000XM5 Headphones',
          'slug': 'sony-wh-1000xm5-headphones',
          'price': 64999.0,
          'quantity': 2,
          'stock_quantity': 21,
          'image_url': imageUrls[2],
        },
        <String, dynamic>{
          'id': 13,
          'product_id': 9,
          'title': 'Logitech MX Master 3S',
          'slug': 'logitech-mx-master-3s',
          'price': 24999.0,
          'quantity': 1,
          'stock_quantity': 30,
          'image_url': imageUrls[3],
        },
      ],
    };
  }

  static Map<String, dynamic> emptyCartPayload() {
    return <String, dynamic>{'success': true, 'data': <Map<String, dynamic>>[]};
  }

  static Map<String, dynamic> wishlistPayload() {
    return <String, dynamic>{
      'success': true,
      'data': <Map<String, dynamic>>[
        _product('5', 'ASUS ROG Strix G16', 'asus-rog-strix-g16'),
        _product('10', 'Apple Watch Series 9', 'apple-watch-series-9'),
      ],
    };
  }

  static Map<String, dynamic> _order({
    required String id,
    required String status,
    required String date,
    required double total,
    required String paymentMethod,
  }) {
    return <String, dynamic>{
      'id': id,
      'order_id': id,
      'date': date,
      'created_at': date,
      'status': status,
      'subtotal': total - 200,
      'shipping_fee': 200,
      'discount': 0,
      'total': total,
      'payment_method': paymentMethod,
      'address': <String, dynamic>{
        'fullName': 'Zeeshan Tahir',
        'phone': '03001234567',
        'street': 'House 42, Street 7, Gulberg III',
        'city': 'Lahore',
        'postalCode': '54660',
        'country': 'Pakistan',
      },
      'confirmed_at': status == 'pending' ? null : '2026-09-20T10:15:00.000Z',
      'shipped_at': (status == 'shipped' || status == 'delivered')
          ? '2026-09-22T08:30:00.000Z'
          : null,
      'delivered_at': status == 'delivered' ? '2026-09-25T16:05:00.000Z' : null,
      'shipment': <String, dynamic>{
        'courier': 'Leopards',
        'tracking_number': 'LG-88421907',
        'tracking_url': 'https://leopards.example/track/LG-88421907',
      },
      'items': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'product_id': 2,
          'title': 'Apple MacBook Air M3 13"',
          'slug': 'apple-macbook-air-m3-13',
          'price': 164999.0,
          'quantity': 1,
          'image_url': imageUrls[1],
        },
        <String, dynamic>{
          'id': 2,
          'product_id': 9,
          'title': 'Logitech MX Master 3S',
          'slug': 'logitech-mx-master-3s',
          'price': 24999.0,
          'quantity': 1,
          'image_url': imageUrls[3],
        },
      ],
    };
  }

  static List<Map<String, dynamic>> _orders() {
    return <Map<String, dynamic>>[
      _order(
        id: '1042',
        status: 'shipped',
        date: '2026-09-22T08:30:00.000Z',
        total: 190198,
        paymentMethod: 'cod',
      ),
      _order(
        id: '1039',
        status: 'delivered',
        date: '2026-09-11T12:05:00.000Z',
        total: 164999,
        paymentMethod: 'jazzcash',
      ),
      _order(
        id: '1031',
        status: 'pending',
        date: '2026-09-04T09:20:00.000Z',
        total: 219999,
        paymentMethod: 'cod',
      ),
      _order(
        id: '1027',
        status: 'cancelled',
        date: '2026-08-28T15:45:00.000Z',
        total: 89999,
        paymentMethod: 'cod',
      ),
    ];
  }

  static Map<String, dynamic> ordersPayload() {
    return <String, dynamic>{'success': true, 'data': _orders()};
  }

  static Map<String, dynamic> orderDetailPayload() {
    return <String, dynamic>{'success': true, 'data': _orders().first};
  }

  /// Order returned by the checkout endpoint after a successful placement.
  static Map<String, dynamic> placedOrderPayload() {
    return <String, dynamic>{
      'success': true,
      'data': _order(
        id: '1051',
        status: 'pending',
        date: '2026-10-01T09:12:00.000Z',
        total: 220000,
        paymentMethod: 'cod',
      ),
    };
  }

  static Map<String, dynamic> loginPayload() {
    return <String, dynamic>{
      'success': true,
      'token': 'fixture.jwt.token',
      'user': <String, dynamic>{
        'id': 88,
        'first_name': 'Zeeshan',
        'last_name': 'Tahir',
        'email': 'zeeshan@example.com',
        'phone': '03001234567',
        'role': 'customer',
      },
    };
  }

  static Map<String, dynamic> profilePayload() {
    return <String, dynamic>{
      'success': true,
      'user': <String, dynamic>{
        'id': 88,
        'first_name': 'Zeeshan',
        'last_name': 'Tahir',
        'email': 'zeeshan@example.com',
        'phone': '03001234567',
        'role': 'customer',
      },
    };
  }

  static Map<String, dynamic> promoPayload() {
    return <String, dynamic>{
      'success': true,
      'data': <String, dynamic>{
        'code': 'ITSTORE10',
        'type': 'percentage',
        'value': 10,
        'min_order': 1000,
      },
    };
  }

  static Map<String, dynamic> contactPayload() {
    return <String, dynamic>{'success': true, 'message': 'Message sent'};
  }

  /// Every route the app can request, keyed by API path.
  /// Keys match `ApiEndpoints` in lib/core/api/api_endpoints.dart exactly.
  static Map<String, dynamic> routes() {
    return <String, dynamic>{
      '/products': productsPayload(),
      '/products/samsung-galaxy-s24-ultra': <String, dynamic>{
        'success': true,
        'data': _product(
          '1',
          'Samsung Galaxy S24 Ultra',
          'samsung-galaxy-s24-ultra',
        ),
      },
      '/categories': categoriesPayload(),
      '/cart': cartPayload(),
      '/wishlist': wishlistPayload(),
      '/orders': ordersPayload(),
      '/orders/:id': orderDetailPayload(),
      '/orders/checkout': placedOrderPayload(),
      '/promotions/validate': promoPayload(),
      '/payments/accounts': paymentAccountsPayload(),
      '/admin/settings/public': storeInfoPayload(),
      '/contact': contactPayload(),
      '/auth/login': loginPayload(),
      '/auth/signup/request-verification': <String, dynamic>{
        'success': true,
        'message': 'Code sent',
      },
      '/auth/signup/verify': loginPayload(),
      '/auth/forgot-password': <String, dynamic>{
        'success': true,
        'message': 'Reset link sent',
      },
      '/auth/reset-password': <String, dynamic>{
        'success': true,
        'message': 'Password updated',
      },
      '/auth/google/exchange': loginPayload(),
      '/auth/profile': profilePayload(),
      '/auth/me': profilePayload(),
      '/auth/logout': <String, dynamic>{'success': true},
      '/reviews': <String, dynamic>{
        'success': true,
        'data': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'name': 'Ayesha K.',
            'rating': 5,
            'comment': 'Exactly as described, arrived a day early.',
            'created_at': '2026-09-12T10:00:00.000Z',
          },
          <String, dynamic>{
            'id': 2,
            'name': 'Bilal R.',
            'rating': 4,
            'comment': 'Great unit and the warranty process was smooth.',
            'created_at': '2026-09-05T14:30:00.000Z',
          },
        ],
      },
      '/reviews/product/:id': <String, dynamic>{
        'success': true,
        'data': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'name': 'Ayesha K.',
            'rating': 5,
            'comment': 'Exactly as described, arrived a day early.',
            'created_at': '2026-09-12T10:00:00.000Z',
          },
        ],
      },
      '/cms/pages': _cmsPages(),
    };
  }

  static Map<String, dynamic> _cmsPages() {
    return <String, dynamic>{
      'success': true,
      'data': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'home',
          'name': 'Home Page',
          'sections': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'hero',
              'name': 'Hero Banner',
              'content': <String, dynamic>{
                'badge': 'Technology, simplified',
                'heading': 'Upgrade the way you live.',
                'subtext': 'Discover dependable tech, from everyday essentials to your next favourite device.',
                'image': imageUrls[0],
                'textAlign': 'left',
                'primaryLabel': 'Shop all products',
                'primaryLink': '/shops',
                'secondaryLabel': 'About IT Store',
                'secondaryLink': '/about',
              },
            },
            <String, dynamic>{
              'id': 'collections',
              'name': 'Collections',
              'content': <String, dynamic>{
                'badge': 'Our Collections',
                'heading': 'Collections made to be remembered',
                'subtext':
                    'Curated sets for every kind of desk, bag and lifestyle.',
                'ctaLabel': 'Shop all items',
                'cards': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'images': imageUrls[4],
                    'wearType': 'Laptops',
                    'wearBadge': 'New',
                    'title1': 'Portable',
                    'title2': 'powerhouses',
                    'priceFrom': 'Rs. 64,000',
                    'priceTo': 'Rs. 165,000',
                  },
                  <String, dynamic>{
                    'images': imageUrls[5],
                    'wearType': 'Smartphones',
                    'wearBadge': '2026',
                    'title1': 'Flagship',
                    'title2': 'smartphones',
                    'priceFrom': 'Rs. 89,000',
                    'priceTo': 'Rs. 190,000',
                    'reverse': true,
                  },
                  <String, dynamic>{
                    'images': imageUrls[6],
                    'wearType': 'Audio',
                    'wearBadge': 'New',
                    'title1': 'Studio',
                    'title2': 'sound',
                    'priceFrom': 'Rs. 25,000',
                    'priceTo': 'Rs. 75,000',
                  },
                ],
              },
            },
            <String, dynamic>{
              'id': 'brand-film',
              'name': 'Brand Film',
              'content': <String, dynamic>{
                'heading': 'Technology worth keeping',
                'subtext': 'We pick dependable gear and stand behind every recommendation.',
                'video_url': '',
                'primaryLabel': 'More About Us',
                'primaryLink': '/about',
                'secondaryLabel': 'Contact Us',
                'secondaryLink': '/contact',
              },
            },
            <String, dynamic>{
              'id': 'fragrance-guide',
              'name': 'Guide',
              'content': <String, dynamic>{
                'heading': 'How to choose',
                'subtext': 'Start with the way you actually use your kit.',
                'cards': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 1,
                    'title': 'For work',
                    'description': 'Quiet, light and always ready.',
                    'style01': imageUrls[1],
                    'style02': imageUrls[2],
                  },
                  <String, dynamic>{
                    'id': 2,
                    'title': 'For play',
                    'description': 'High refresh and strong GPU.',
                    'style01': imageUrls[4],
                    'style02': imageUrls[5],
                  },
                  <String, dynamic>{
                    'id': 3,
                    'title': 'For travel',
                    'description': 'Small, light and long lasting.',
                    'style01': imageUrls[8],
                    'style02': imageUrls[9],
                  },
                ],
              },
            },
            <String, dynamic>{
              'id': 'best-sellers',
              'name': 'Best Sellers',
              'content': <String, dynamic>{
                'heading': 'Best Sellers',
                'subtext': 'What our customers keep coming back for.',
              },
            },
            <String, dynamic>{
              'id': 'new-arrivals',
              'name': 'New Arrivals',
              'content': <String, dynamic>{
                'heading': 'New Arrivals',
                'subtext': 'Just landed, and already moving fast.',
              },
            },
            <String, dynamic>{
              'id': 'reviews',
              'name': 'Reviews',
              'content': <String, dynamic>{
                'heading': 'Loved by 1k+ customers',
                'subtext': 'Overwhelmingly 5-star verified satisfaction.',
                'reviews': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'name': 'Ayesha K.',
                    'role': 'Verified Customer',
                    'avatar': imageUrls[3],
                    'text': 'The MacBook arrived in perfect condition and the delivery was faster than promised.',
                    'rating': 5.0,
                    'reviewCount': 12,
                  },
                  <String, dynamic>{
                    'name': 'Bilal R.',
                    'role': 'Verified Customer',
                    'avatar': imageUrls[7],
                    'text': 'Support helped me swap the unit over chat within an hour. Genuinely impressed.',
                    'rating': 4.8,
                    'reviewCount': 7,
                  },
                  <String, dynamic>{
                    'name': 'Sana M.',
                    'role': 'Verified Customer',
                    'avatar': imageUrls[8],
                    'text': 'Prices matched everywhere else and the invoice was handled without any fuss.',
                    'rating': 4.9,
                    'reviewCount': 21,
                  },
                ],
              },
            },
          ],
        },
        <String, dynamic>{
          'id': 'shop',
          'name': 'Shop / Catalog',
          'sections': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'header',
              'name': 'Shop Header',
              'content': <String, dynamic>{
                'title': 'All Technology',
                'subtitle': 'Explore phones, laptops, gaming, audio and more.',
                'image': imageUrls[3],
              },
            },
            <String, dynamic>{
              'id': 'promos',
              'name': 'Active Promos',
              'content': <String, dynamic>{
                'banner_text': 'Free shipping on orders over Rs. 5,000!',
              },
            },
          ],
        },
        <String, dynamic>{
          'id': 'about',
          'name': 'About Us',
          'sections': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'intro',
              'name': 'Mission Statement',
              'content': <String, dynamic>{
                'badge': 'About IT Store',
                'heading': 'More than a shop â€” a commitment to dependable tech, honest pricing and support you can count on.',
              },
            },
            <String, dynamic>{
              'id': 'stats',
              'name': 'Why IT Store',
              'content': <String, dynamic>{
                'cards': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 1,
                    'stat': '100%',
                    'label': 'Genuine products',
                    'image': imageUrls[7],
                  },
                  <String, dynamic>{
                    'id': 2,
                    'stat': '24/7',
                    'label': 'Helpful support',
                    'image': imageUrls[8],
                  },
                  <String, dynamic>{
                    'id': 3,
                    'stat': 'Fast',
                    'label': 'Nationwide delivery',
                    'image': imageUrls[9],
                  },
                  <String, dynamic>{
                    'id': 4,
                    'stat': 'Easy',
                    'label': 'Secure checkout',
                    'image': imageUrls[10],
                  },
                ],
              },
            },
            <String, dynamic>{
              'id': 'story',
              'name': 'Our Story',
              'content': <String, dynamic>{
                'badgeLabel': 'Our Story',
                'badgeText': 'Technology made simple',
                'title': 'Technology for the way you live',
                'content': 'We make it easier to find dependable devices, useful accessories and support you can count on.',
                'image': imageUrls[3],
                'imagePosition': 'center center',
              },
            },
            <String, dynamic>{
              'id': 'partners',
              'name': 'Partner / Trust Bar',
              'content': <String, dynamic>{
                'trustText': 'Trusted by 1k+ customers',
                'rating': '4.9/5',
                'ratingColor': '#ff6a00',
                'avatars': '${imageUrls[3]},${imageUrls[7]},${imageUrls[8]}',
              },
            },
          ],
        },
        <String, dynamic>{
          'id': 'contact',
          'name': 'Contact',
          'sections': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'info',
              'name': 'Contact Details',
              'content': <String, dynamic>{
                'email': 'support@itstore.pk',
                'phone': '+92 300 1234567',
                'address': 'Lahore, Pakistan',
                'hours': 'Mon-Fri, 9am to 6pm',
              },
            },
            <String, dynamic>{
              'id': 'form_text',
              'name': 'Contact Form',
              'content': <String, dynamic>{
                'heading': 'Contact IT Store',
                'subtext':
                    'Send us a note and we will reply within one business day.',
              },
            },
            <String, dynamic>{
              'id': 'faqs',
              'name': 'FAQs',
              'content': <String, dynamic>{
                'heading': 'IT Store FAQs',
                'faqs': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 1,
                    'question': 'How long does delivery take?',
                    'answer': 'Two to four working days for major cities, and five to seven elsewhere.',
                  },
                  <String, dynamic>{
                    'id': 2,
                    'question': 'Do you offer cash on delivery?',
                    'answer':
                        'Yes, cash on delivery is available on every order.',
                  },
                  <String, dynamic>{
                    'id': 3,
                    'question': 'Can I return a device?',
                    'answer': 'Devices can be returned within 7 days of delivery in original condition.',
                  },
                ],
              },
            },
          ],
        },
        <String, dynamic>{
          'id': 'global_footer',
          'name': 'Global Footer',
          'sections': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'brand',
              'name': 'Brand',
              'content': <String, dynamic>{
                'heading': 'IT Store',
                'subtext': 'Dependable technology, fairly priced.',
              },
            },
            <String, dynamic>{
              'id': 'socials',
              'name': 'Social Links',
              'content': <String, dynamic>{
                'links': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'label': 'Instagram',
                    'url': 'https://instagram.com/itstore',
                  },
                  <String, dynamic>{
                    'label': 'Facebook',
                    'url': 'https://facebook.com/itstore',
                  },
                ],
              },
            },
            <String, dynamic>{
              'id': 'copyright',
              'name': 'Copyright',
              'content': <String, dynamic>{
                'text': 'Â© 2026 IT Store. All rights reserved.',
              },
            },
            <String, dynamic>{
              'id': 'trust_bar',
              'name': 'Trust Bar',
              'content': <String, dynamic>{
                'items': <String>[
                  'Secure checkout',
                  'Cash on delivery',
                  '7-day returns',
                ],
              },
            },
            <String, dynamic>{
              'id': 'newsletter',
              'name': 'Newsletter',
              'content': <String, dynamic>{
                'heading': 'Stay in the loop',
                'subtext': 'Get first look at new arrivals and deals.',
              },
            },
            <String, dynamic>{
              'id': 'whatsapp_cta',
              'name': 'WhatsApp CTA',
              'content': <String, dynamic>{
                'label': 'Chat on WhatsApp',
                'number': '+923001234567',
              },
            },
          ],
        },
      ],
    };
  }

  /// Reads the recorded live payloads for reference/comparison.
  static String liveFixture(String name) {
    final file = File('tool/fixtures/$name.json');
    return file.existsSync() ? file.readAsStringSync() : '{}';
  }
}
