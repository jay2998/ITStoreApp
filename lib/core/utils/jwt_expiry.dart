import 'dart:convert';

/// Client-side JWT expiry checks.
///
/// The server silently ignores an invalid bearer token on `/cart` (probe
/// T6c) and the app has no way to refresh a token (no refresh endpoint), so
/// session validity is checked from the token's own `exp` claim: expired
/// tokens are stripped before sending and the stored session is cleared.
///
/// No signature verification happens here — only the payload's `exp` claim
/// is read. A token whose payload cannot be decoded or carries no numeric
/// `exp` is *unknown*, and callers treat unknown as "not expired".
class JwtExpiry {
  const JwtExpiry._();

  /// Returns `true` when [token] is provably expired (or within [skew] of
  /// its `exp`), `false` when provably still valid, and `null` when the
  /// claim cannot be determined (null/empty token, undecodable payload,
  /// missing or non-numeric `exp`).
  ///
  /// The default 60-second [skew] expires a token slightly early so a
  /// request in flight does not start with a valid token and arrive expired.
  static bool? isExpired(
    String? token, {
    Duration skew = const Duration(seconds: 60),
  }) {
    if (token == null || token.isEmpty) return null;
    final exp = _expSeconds(token);
    if (exp == null) return null;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return now + skew.inSeconds >= exp;
  }

  static int? _expSeconds(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;

      var payload = parts[1];
      final remainder = payload.length % 4;
      if (remainder != 0) {
        payload += '=' * (4 - remainder);
      }
      final normalized = payload.replaceAll('-', '+').replaceAll('_', '/');
      final decoded = jsonDecode(
        utf8.decode(base64.decode(normalized)),
      );
      if (decoded is! Map<String, dynamic>) return null;

      final exp = decoded['exp'];
      if (exp is int) return exp;
      if (exp is num) return exp.toInt();
      return null;
    } catch (_) {
      return null;
    }
  }
}
