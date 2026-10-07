import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Minimal seam over the secure-storage plugin so tests can substitute a fake.
abstract class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Encrypted-at-rest home for the session token and the user profile.
///
/// - Android: KeyStore-wrapped AES-GCM via [AndroidOptions] (the plugin's
///   replacement for the old `encryptedSharedPreferences` flag - plain
///   SharedPreferences is no longer involved at all).
/// - iOS/macOS: keychain with [KeychainAccessibility.first_unlock_this_device],
///   so the session survives a background relaunch but never migrates to a
///   different device.
class SecureSessionStore implements SecureStore {
  const SecureSessionStore();

  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// In-memory [SecureStore] handed to `StorageService` under `flutter test`,
/// where the real plugin has no platform channel to talk to.
class InMemorySecureStore implements SecureStore {
  final Map<String, String> data = <String, String>{};

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String value) async {
    data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    data.remove(key);
  }
}
