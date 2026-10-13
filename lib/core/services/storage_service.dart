import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'secure_session_store.dart';

/// A pending guest-cart merge: the guest cart that belonged to
/// [oldGuestUuid] still needs to be added to user [userId]'s account.
///
/// [remaining] maps productId -> quantity. It is `null` until the
/// old guest cart has been read (crash-safe: the record is saved
/// BEFORE the guest UUID is rotated, with `remaining == null`
/// meaning "not read yet"). After each successful add the item is
/// removed from [remaining] and persisted, so a retry never adds
/// an item twice. [attempts] counts transient failures per item
/// (see [itemAttempts]); after 3 transient failures the item is
/// dropped. Only non-sensitive data is stored: no tokens, no
/// personal data, no guest UUIDs in logs.
class PendingGuestMerge {
  final dynamic userId;
  final String oldGuestUuid;

  /// `null` means the old guest cart has not been read yet.
  final Map<String, int>? remaining;

  /// Per-product transient-failure counters.
  final Map<String, int> itemAttempts;

  /// Per-product stock limits captured from the guest cart response (null means stock key missing/null).
  final Map<String, int?> itemStock;

  PendingGuestMerge({
    required this.userId,
    required this.oldGuestUuid,
    required this.remaining,
    this.itemAttempts = const {},
    this.itemStock = const {},
  });

  bool get isRead => remaining != null;
  bool get isEmpty => remaining == null || remaining!.isEmpty;

  PendingGuestMerge copyWith({
    dynamic userId,
    String? oldGuestUuid,
    Map<String, int>? Function()? remaining,
    Map<String, int>? itemAttempts,
    Map<String, int?>? itemStock,
  }) {
    return PendingGuestMerge(
      userId: userId ?? this.userId,
      oldGuestUuid: oldGuestUuid ?? this.oldGuestUuid,
      remaining: remaining != null ? remaining() : this.remaining,
      itemAttempts: itemAttempts ?? this.itemAttempts,
      itemStock: itemStock ?? this.itemStock,
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'oldGuestUuid': oldGuestUuid,
        'remaining': remaining,
        'itemAttempts': itemAttempts,
        'itemStock': itemStock,
      };

  factory PendingGuestMerge.fromJson(Map<String, dynamic> json) {
    final remainingRaw = json['remaining'];
    Map<String, int>? remaining;
    if (remainingRaw is Map) {
      remaining = <String, int>{};
      remainingRaw.forEach((key, value) {
        final qty = int.tryParse(value?.toString() ?? '') ?? 0;
        if (key != null && qty > 0) {
          remaining![key.toString()] = qty;
        }
      });
    }
    final attemptsRaw = json['itemAttempts'];
    final itemAttempts = <String, int>{};
    if (attemptsRaw is Map) {
      attemptsRaw.forEach((key, value) {
        final n = int.tryParse(value?.toString() ?? '') ?? 0;
        if (key != null && n > 0) {
          itemAttempts[key.toString()] = n;
        }
      });
    }
    final stockRaw = json['itemStock'];
    final itemStock = <String, int?>{};
    if (stockRaw is Map) {
      stockRaw.forEach((key, value) {
        if (key != null) {
          if (value == null) {
            itemStock[key.toString()] = null;
          } else {
            final n = int.tryParse(value.toString());
            if (n != null && n >= 0) {
              itemStock[key.toString()] = n;
            }
          }
        }
      });
    }
    return PendingGuestMerge(
      userId: json['userId'],
      oldGuestUuid: json['oldGuestUuid']?.toString() ?? '',
      remaining: remaining,
      itemAttempts: itemAttempts,
      itemStock: itemStock,
    );
  }
}

/// Local session storage.
///
/// The JWT token and user profile live in encrypted [SecureSessionStore]
/// entries; only the non-sensitive guest-cart UUID and pending-merge
/// record stay in plain SharedPreferences. The plaintext copies written
/// by older builds are moved over once by [_migrateLegacySession].
class StorageService {
  static const String _keyToken = 'zeescents_token';
  static const String _keyGuestCart = 'zeescents_guest_cart';
  static const String _keyUser = 'zeescents_user';
  static const String _keyPendingMerge = 'zeescents_pending_guest_merge';

  static SharedPreferences? _prefs;
  static SecureStore _secure = const SecureSessionStore();

  // In-memory mirrors of the secure values so the request interceptor can
  // read them synchronously; refreshed in [init] and by every setter.
  static String? _token;
  static String? _userJson;

  static Future<void> init({SecureStore? secureStore}) async {
    _secure = secureStore ?? _defaultStore();
    _prefs = await SharedPreferences.getInstance();
    await _migrateLegacySession();
    _token = await _read(_keyToken);
    _userJson = await _read(_keyUser);
  }

  static SecureStore _defaultStore() => Platform.environment.containsKey(
        'FLUTTER_TEST',
      )
      ? InMemorySecureStore()
      : const SecureSessionStore();

  static String? getToken() => _token;

  static Future<void> setToken(String? token) async {
    if (token == null || token.isEmpty) {
      _token = null;
      await _deleteQuietly(_keyToken);
      return;
    }
    _token = await _writeConfirmed(_keyToken, token) == token ? token : null;
  }

  static String getOrCreateGuestCartToken() {
    String? token = _prefs?.getString(_keyGuestCart);
    if (token == null || token.isEmpty) {
      token = const Uuid().v4();
      _prefs?.setString(_keyGuestCart, token);
    }
    return token;
  }

  /// Replaces the stored guest-cart UUID with a fresh one and returns it.
  /// Used after a merge so the next guest starts with an empty cart.
  static String rotateGuestCartToken() {
    final fresh = const Uuid().v4();
    _prefs?.setString(_keyGuestCart, fresh);
    return fresh;
  }

  static Future<void> saveUserJson(String jsonStr) async {
    _userJson =
        await _writeConfirmed(_keyUser, jsonStr) == jsonStr ? jsonStr : null;
  }

  static String? getUserJson() => _userJson;

  static Future<void> savePendingGuestMerge(PendingGuestMerge merge) async {
    await _prefs?.setString(
      _keyPendingMerge,
      jsonEncode(merge.toJson()),
    );
  }

  static PendingGuestMerge? getPendingGuestMerge() {
    final raw = _prefs?.getString(_keyPendingMerge);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return PendingGuestMerge.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  static Future<void> clearPendingGuestMerge() async {
    await _prefs?.remove(_keyPendingMerge);
  }

  // -- checkout idempotency record ---------------------------------------

  static const String _keyCheckoutIdempotency = 'zeescents_checkout_idempotency';

  /// Persisted snapshot of the last checkout attempt so that a retry
  /// (after app kill, network timeout, 5xx, etc.) reuses the same
  /// Idempotency-Key header when the payload fingerprint is unchanged.
  ///
  /// Stores only: {key, fingerprint, ts, outcome}
  /// Never stores wallet fields, addresses, tokens or personal data.
  static Future<void> saveCheckoutIdempotency(Map<String, dynamic> record) async {
    await _prefs?.setString(_keyCheckoutIdempotency, jsonEncode(record));
  }

  static Map<String, dynamic>? getCheckoutIdempotency() {
    final raw = _prefs?.getString(_keyCheckoutIdempotency);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  static Future<void> clearCheckoutIdempotency() async {
    await _prefs?.remove(_keyCheckoutIdempotency);
  }

  static Future<void> clearSession() async {
    _token = null;
    _userJson = null;
    await _deleteQuietly(_keyToken);
    await _deleteQuietly(_keyUser);
    // Pre-migration plaintext leftovers, if any.
    await _prefs?.remove(_keyToken);
    await _prefs?.remove(_keyUser);
    // The guest-cart UUID is deliberately untouched (R5-5 revisits it).
  }

  // -------------------------------------------------------------- secure IO

  static Future<String?> _read(String key) async {
    try {
      return await _secure.read(key);
    } catch (_) {
      // Keystore reset / restored device: drop the broken entry and report
      // signed-out instead of crashing.
      await _deleteQuietly(key);
      return null;
    }
  }

  static Future<String?> _writeConfirmed(String key, String value) async {
    try {
      await _secure.write(key, value);
      return await _secure.read(key); // read back before the caller trusts it
    } catch (_) {
      await _deleteQuietly(key);
      return null;
    }
  }

  static Future<void> _deleteQuietly(String key) async {
    try {
      await _secure.delete(key);
    } catch (_) {
      // Best effort: a store that cannot delete also cannot be read.
    }
  }

  /// One-time move of the plaintext token/user left behind by older builds
  /// into [SecureSessionStore]. Idempotent and kill-safe: each run either
  /// finishes the plaintext delete or leaves the legacy value untouched, so
  /// being interrupted between write and delete only defers the cleanup to
  /// the next launch - never the session.
  static Future<void> _migrateLegacySession() async {
    await _migrateKey(_keyToken);
    await _migrateKey(_keyUser);
  }

  static Future<void> _migrateKey(String key) async {
    final prefs = _prefs;
    if (prefs == null) return;
    final legacy = prefs.getString(key);
    if (legacy == null || legacy.isEmpty) return;

    if (await _read(key) != null) {
      // A secure copy already exists (an earlier run got as far as the
      // write): the plaintext value is a stale duplicate - drop it.
      await prefs.remove(key);
      return;
    }

    final confirmed = await _writeConfirmed(key, legacy);
    if (confirmed == legacy) {
      await prefs.remove(key); // plaintext removed only after confirmation
    }
    // Not confirmed (keystore failure): keep the legacy copy for the next
    // launch; the session reports signed-out this run.
  }
}
