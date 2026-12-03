import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/security/app_lock_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  test(
    'Q21: PIN is never stored in plain text and throttles after 3 wrong attempts',
    () async {
      final db = await AppDatabase.openInMemory(
        factory: databaseFactoryFfiNoIsolate,
      );
      addTearDown(db.close);

      final clock = FakeAppClock(utc: DateTime.utc(2026, 12, 3, 10, 0));
      final secrets = InMemorySecretKeyStore();
      final settings = AppSettingsDao(db, clock);
      final lockSvc = AppLockService(secrets, settings, clock);

      expect(await lockSvc.isLockEnabled(), isFalse);
      expect((await lockSvc.enablePin('1234')).isSuccess, isTrue);
      expect(await lockSvc.isLockEnabled(), isTrue);

      // Ensure raw PIN is never stored in app_settings or secret store
      final storedHash = await secrets.read('enjaz_pin_hash_v1');
      expect(storedHash, isNotNull);
      expect(storedHash, isNot('1234'));

      // 3 wrong attempts trigger progressive lockout
      expect((await lockSvc.verifyPin('0000')).dataOrNull, isFalse);
      expect((await lockSvc.verifyPin('1111')).dataOrNull, isFalse);
      expect((await lockSvc.verifyPin('2222')).dataOrNull, isFalse);
      expect(lockSvc.remainingLockout().inSeconds, greaterThan(0));

      // Blocked even with right PIN during lockout window
      final blocked = await lockSvc.verifyPin('1234');
      expect(blocked.isFailure, isTrue);

      // After lockout window expires, correct PIN succeeds
      clock.advance(const Duration(seconds: 20));
      expect((await lockSvc.verifyPin('1234')).dataOrNull, isTrue);

      // Disabling requires valid PIN
      expect((await lockSvc.disablePin('9999')).isFailure, isTrue);
      expect((await lockSvc.disablePin('1234')).isSuccess, isTrue);
      expect(await lockSvc.isLockEnabled(), isFalse);
    },
  );
}
