import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// مخزن أسرار تجريدي (Android Keystore / iOS Keychain في الإنتاج وذاكري في الاختبارات).
abstract class SecretKeyStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class PlatformSecretKeyStore implements SecretKeyStore {
  const PlatformSecretKeyStore();

  static const MethodChannel _channel = MethodChannel(
    'com.enjaz.enjaz_app/secure_store',
  );

  @override
  Future<String?> read(String key) async {
    try {
      return await _channel.invokeMethod<String>('read', {'key': key});
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _channel.invokeMethod<void>('write', {'key': key, 'value': value});
    } on MissingPluginException {
      // fallback صامت في بيئات لا تدعم القناة
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _channel.invokeMethod<void>('delete', {'key': key});
    } on MissingPluginException {
      // تجاهل
    }
  }
}

class InMemorySecretKeyStore implements SecretKeyStore {
  final Map<String, String> _map = {};

  @override
  Future<String?> read(String key) async => _map[key];

  @override
  Future<void> write(String key, String value) async => _map[key] = value;

  @override
  Future<void> delete(String key) async => _map.remove(key);
}

/// خدمة القفل المحلي بـ PIN مع salt وKDF (HMAC-SHA256 متكرر) ومهلة تصاعدية (T27 / Q21).
class AppLockService {
  AppLockService(this._secrets, this._settings, this._clock);

  final SecretKeyStore _secrets;
  final AppSettingsDao _settings;
  final AppClock _clock;

  static const String _pinHashKey = 'enjaz_pin_hash_v1';
  static const String _pinSaltKey = 'enjaz_pin_salt_v1';
  static const int _iterations = 10000;

  int _failedAttempts = 0;
  DateTime? _lockedUntilUtc;

  int get failedAttempts => _failedAttempts;

  Duration remainingLockout() {
    if (_lockedUntilUtc == null) return Duration.zero;
    final diff = _lockedUntilUtc!.difference(_clock.nowUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  Future<bool> isLockEnabled() async {
    final flag = await _settings.getBool(AppSettingKeys.appLockEnabled);
    if (flag != true) return false;
    final hash = await _secrets.read(_pinHashKey);
    return hash != null && hash.isNotEmpty;
  }

  Future<Result<void>> enablePin(String pin) async {
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      return Failure(
        AppFailure.validation('يجب أن يتكون رمز القفل من 4 إلى 6 أرقام.'),
      );
    }
    final salt = _generateSalt();
    final hash = _deriveHash(pin, salt);
    await _secrets.write(_pinSaltKey, salt);
    await _secrets.write(_pinHashKey, hash);
    await _settings.setValue(AppSettingKeys.appLockEnabled, true);
    _failedAttempts = 0;
    _lockedUntilUtc = null;
    return const Success(null);
  }

  Future<Result<bool>> verifyPin(String pin) async {
    final wait = remainingLockout();
    if (wait > Duration.zero) {
      return Failure(
        AppFailure.validation(
          'تم تعليق المحاولات مؤقتاً؛ يرجى الانتظار ${wait.inSeconds} ثانية.',
        ),
      );
    }

    final salt = await _secrets.read(_pinSaltKey);
    final storedHash = await _secrets.read(_pinHashKey);
    if (salt == null || storedHash == null) {
      return const Success(true);
    }

    final computed = _deriveHash(pin, salt);
    final matches = _constantTimeEquals(computed, storedHash);
    if (matches) {
      _failedAttempts = 0;
      _lockedUntilUtc = null;
      return const Success(true);
    }

    _failedAttempts++;
    if (_failedAttempts >= 3) {
      final backoffSeconds = 15 * (1 << (_failedAttempts - 3).clamp(0, 4));
      _lockedUntilUtc = _clock.nowUtc().add(Duration(seconds: backoffSeconds));
    }
    return const Success(false);
  }

  Future<Result<void>> disablePin(String currentPin) async {
    final verified = await verifyPin(currentPin);
    if (verified is Failure<bool>) {
      return Failure(verified.failure);
    }
    if (verified.dataOrNull != true) {
      return Failure(AppFailure.validation('رمز القفل غير صحيح.'));
    }
    await _secrets.delete(_pinHashKey);
    await _secrets.delete(_pinSaltKey);
    await _settings.setValue(AppSettingKeys.appLockEnabled, false);
    return const Success(null);
  }

  String _generateSalt() {
    final rand = Random.secure();
    final bytes = List<int>.generate(16, (_) => rand.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String _deriveHash(String pin, String salt) {
    final key = utf8.encode(pin);
    List<int> block = utf8.encode(salt);
    final hmac = Hmac(sha256, key);
    for (var i = 0; i < _iterations; i++) {
      block = hmac.convert(block).bytes;
    }
    return base64UrlEncode(block);
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}

final secretKeyStoreProvider = Provider<SecretKeyStore>(
  (ref) => const PlatformSecretKeyStore(),
);

final appLockServiceProvider = Provider<AppLockService>((ref) {
  return AppLockService(
    ref.watch(secretKeyStoreProvider),
    ref.watch(appSettingsDaoProvider),
    ref.watch(appClockProvider),
  );
});

final isAppLockedProvider = StateProvider<bool>((ref) => false);
