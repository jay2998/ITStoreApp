import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'secure_session_store.dart';

/// Local session storage.
///
/// The JWT token and user profile live in encrypted [SecureSessionStore]
/// entries; only the non-sensitive guest-cart UUID stays in plain
/// SharedPreferences. The plaintext copies written by older builds are moved
/// over once by [_migrateLegacySession].
class StorageService {
  static const String _keyToken = 'zeescents_token';
  static const String _keyGuestCart = 'zeescents_guest_cart';
  static const String _keyUser = 'zeescents_user';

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

  static Future<void> saveUserJson(String jsonStr) async {
    _userJson =
        await _writeConfirmed(_keyUser, jsonStr) == jsonStr ? jsonStr : null;
  }

  static String? getUserJson() => _userJson;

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
