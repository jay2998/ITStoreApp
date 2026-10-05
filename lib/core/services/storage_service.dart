import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class StorageService {
  static const String _keyToken = 'zeescents_token';
  static const String _keyGuestCart = 'zeescents_guest_cart';
  static const String _keyUser = 'zeescents_user';

  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  static String? getToken() {
    return _prefs?.getString(_keyToken);
  }

  static Future<void> setToken(String? token) async {
    if (token == null || token.isEmpty) {
      await _prefs?.remove(_keyToken);
    } else {
      await _prefs?.setString(_keyToken, token);
    }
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
    await _prefs?.setString(_keyUser, jsonStr);
  }

  static String? getUserJson() {
    return _prefs?.getString(_keyUser);
  }

  static Future<void> clearSession() async {
    await _prefs?.remove(_keyToken);
    await _prefs?.remove(_keyUser);
  }
}
