import 'package:e_commerce_app/core/services/secure_session_store.dart';
import 'package:e_commerce_app/core/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stand-in for the platform keystore with per-call failure switches.
class FakeSecureStore implements SecureStore {
  FakeSecureStore({Map<String, String>? seed}) : data = {...?seed};

  final Map<String, String> data;
  int writeCount = 0;
  bool failRead = false;
  bool failWrite = false;
  bool failDelete = false;
  bool vanishOnWrite = false;

  @override
  Future<String?> read(String key) async {
    if (failRead) {
      throw StateError('keystore unavailable');
    }
    return data[key];
  }

  @override
  Future<void> write(String key, String value) async {
    if (failWrite) {
      throw StateError('keystore unavailable');
    }
    if (!vanishOnWrite) {
      data[key] = value;
    }
    writeCount++;
  }

  @override
  Future<void> delete(String key) async {
    if (failDelete) {
      throw StateError('keystore unavailable');
    }
    data.remove(key);
  }
}

void main() {
  const tokenKey = 'zeescents_token';
  const userKey = 'zeescents_user';
  const guestKey = 'zeescents_guest_cart';
  const legacyToken = 'legacy.jwt.token';
  const legacyUser = '{"id":1,"email":"qa@example.test"}';

  Future<void> seedPrefs(Map<String, Object> values) async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues(values);
  }

  group('legacy plaintext migration', () {
    test(
      'moves token and user into secure storage and drops plaintext',
      () async {
        await seedPrefs({tokenKey: legacyToken, userKey: legacyUser});
        final secure = FakeSecureStore();

        await StorageService.init(secureStore: secure);

        expect(secure.data, {tokenKey: legacyToken, userKey: legacyUser});
        expect(secure.writeCount, 2);
        expect(StorageService.getToken(), legacyToken);
        expect(StorageService.getUserJson(), legacyUser);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.containsKey(tokenKey), isFalse);
        expect(prefs.containsKey(userKey), isFalse);
      },
    );

    test('is idempotent - a second launch writes nothing', () async {
      await seedPrefs({tokenKey: legacyToken, userKey: legacyUser});
      final secure = FakeSecureStore();
      await StorageService.init(secureStore: secure);
      final writes = secure.writeCount;

      await StorageService.init(secureStore: secure);

      expect(secure.writeCount, writes);
      expect(secure.data[tokenKey], legacyToken);
      expect(secure.data[userKey], legacyUser);
      expect(StorageService.getToken(), legacyToken);
      expect(StorageService.getUserJson(), legacyUser);
    });

    test('resumes after a kill between the secure write and the plaintext '
        'delete', () async {
      await seedPrefs({tokenKey: legacyToken, userKey: legacyUser});
      // Exactly the state an interruption at that point leaves behind:
      final secure = FakeSecureStore(
        seed: {tokenKey: legacyToken, userKey: legacyUser},
      );

      await StorageService.init(secureStore: secure);

      expect(secure.writeCount, 0); // already written - no second copy
      expect(StorageService.getToken(), legacyToken);
      expect(StorageService.getUserJson(), legacyUser);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(tokenKey), isFalse);
      expect(prefs.containsKey(userKey), isFalse);
    });

    test('keeps the plaintext copy when the write is not confirmed', () async {
      await seedPrefs({tokenKey: legacyToken});
      final secure = FakeSecureStore()..vanishOnWrite = true;

      await StorageService.init(secureStore: secure);

      expect(StorageService.getToken(), isNull); // signed out this run
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(tokenKey), legacyToken); // retried next launch
    });

    test('never touches the guest cart UUID', () async {
      await seedPrefs({guestKey: 'guest-uuid'});
      final secure = FakeSecureStore();

      await StorageService.init(secureStore: secure);

      expect(secure.data, isEmpty);
      expect(StorageService.getOrCreateGuestCartToken(), 'guest-uuid');
    });
  });

  group('keystore failures', () {
    test('a failing read signs out and drops the broken entry', () async {
      await seedPrefs(<String, Object>{});
      final secure = FakeSecureStore(
        seed: {tokenKey: 'stored.jwt', userKey: '{"id":1}'},
      )..failRead = true;

      await StorageService.init(secureStore: secure); // must not throw

      expect(StorageService.getToken(), isNull);
      expect(StorageService.getUserJson(), isNull);
      expect(secure.data, isEmpty);
    });

    test('a failing write signs out and leaves no entry behind', () async {
      await seedPrefs(<String, Object>{});
      final secure = FakeSecureStore()..failWrite = true;
      await StorageService.init(secureStore: secure);

      await StorageService.setToken('new.jwt.token');
      await StorageService.saveUserJson('{"id":1}');

      expect(StorageService.getToken(), isNull);
      expect(StorageService.getUserJson(), isNull);
      expect(secure.data, isEmpty);
    });

    test('a store that cannot delete does not crash logout', () async {
      await seedPrefs(<String, Object>{});
      final secure = FakeSecureStore()..failDelete = true;
      await StorageService.init(secureStore: secure);
      await StorageService.setToken('new.jwt.token');

      await StorageService.clearSession(); // must not throw

      expect(StorageService.getToken(), isNull);
      expect(StorageService.getUserJson(), isNull);
    });
  });

  group('logout', () {
    test(
      'clears secure token and user but keeps the guest cart UUID',
      () async {
        await seedPrefs(<String, Object>{});
        final secure = FakeSecureStore();
        await StorageService.init(secureStore: secure);
        await StorageService.setToken('active.jwt.token');
        await StorageService.saveUserJson('{"id":1}');
        final guest = StorageService.getOrCreateGuestCartToken();
        expect(guest, isNotEmpty);

        await StorageService.clearSession();

        expect(StorageService.getToken(), isNull);
        expect(StorageService.getUserJson(), isNull);
        expect(secure.data, isEmpty);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(guestKey), guest);
        expect(StorageService.getOrCreateGuestCartToken(), guest);
      },
    );

    test('also wipes a leftover plaintext session', () async {
      await seedPrefs({
        tokenKey: legacyToken,
        userKey: legacyUser,
        guestKey: 'guest-uuid',
      });
      final secure = FakeSecureStore();
      await StorageService.init(secureStore: secure);
      expect(StorageService.getToken(), legacyToken);

      await StorageService.clearSession();

      expect(secure.data, isEmpty);
      expect(StorageService.getToken(), isNull);
      expect(StorageService.getUserJson(), isNull);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(tokenKey), isFalse);
      expect(prefs.containsKey(userKey), isFalse);
      expect(prefs.getString(guestKey), 'guest-uuid');
    });
  });
}
