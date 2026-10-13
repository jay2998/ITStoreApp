import 'dart:convert';

import 'package:e_commerce_app/core/utils/jwt_expiry.dart';
import 'package:flutter_test/flutter_test.dart';

String _b64url(Object value) =>
    base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');

String _jwt(Map<String, Object?> payload) {
  final header = _b64url({'alg': 'HS256', 'typ': 'JWT'});
  return '$header.${_b64url(payload)}.c2lnbmF0dXJl';
}

int _now() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

void main() {
  group('JwtExpiry.isExpired', () {
    test('token whose exp is in the past is expired', () {
      final token = _jwt({'exp': _now() - 3600, 'iat': _now() - 7200});
      expect(JwtExpiry.isExpired(token), isTrue);
    });

    test('token whose exp is in the future is valid', () {
      final token = _jwt({'exp': _now() + 3600, 'iat': _now() - 7200});
      expect(JwtExpiry.isExpired(token), isFalse);
    });

    test('token inside the skew window is treated as expired', () {
      final token = _jwt({'exp': _now() + 30, 'iat': _now() - 7200});
      expect(JwtExpiry.isExpired(token), isTrue);
    });

    test('token with no exp claim is unknown, not expired', () {
      final token = _jwt({'iat': _now() - 7200});
      expect(JwtExpiry.isExpired(token), isNull);
    });

    test('undecodable token is unknown, not expired', () {
      expect(JwtExpiry.isExpired('not-a-jwt'), isNull);
      expect(JwtExpiry.isExpired('a.b'), isNull);
      expect(JwtExpiry.isExpired('a.!!!not-base64!!!.c'), isNull);
    });

    test('null and empty tokens are unknown', () {
      expect(JwtExpiry.isExpired(null), isNull);
      expect(JwtExpiry.isExpired(''), isNull);
    });

    test('non-numeric exp is unknown', () {
      final token = _jwt({'exp': 'soon'});
      expect(JwtExpiry.isExpired(token), isNull);
    });

    test('custom skew widens the expiry window', () {
      final token = _jwt({'exp': _now() + 120, 'iat': _now() - 7200});
      expect(JwtExpiry.isExpired(token, skew: Duration.zero), isFalse);
      expect(
        JwtExpiry.isExpired(token, skew: const Duration(minutes: 5)),
        isTrue,
      );
    });
  });
}
