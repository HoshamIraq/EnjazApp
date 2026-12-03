import 'dart:convert';

import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

/// مفاتيح الإعدادات المحفوظة في app_settings (يُمنع حفظ أي PIN خام هنا).
abstract final class AppSettingKeys {
  static const String currentOrganizationId = 'current_organization_id';
  static const String onboardingCompleted = 'onboarding_completed';
  static const String themeMode = 'theme_mode';
  static const String appLockEnabled = 'app_lock_enabled';
  static const String biometricEnabled = 'biometric_enabled';
  static const String hideNotificationContentOnLock =
      'hide_notification_content_on_lock';
  static const String renotifyEnabled = 'renotify_enabled';
  static const String renotifyIntervalMinutes = 'renotify_interval_minutes';
  static const String renotifyMaxCount = 'renotify_max_count';
}

class AppSettingsDao {
  const AppSettingsDao(this._db, this._clock);

  final AppDatabase _db;
  final AppClock _clock;

  Future<Object?> getRaw(String key, {DatabaseExecutor? executor}) async {
    final db = executor ?? _db.raw;
    final rows = await db.query(
      'app_settings',
      columns: ['value_json'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return jsonDecode(rows.first['value_json']! as String);
  }

  Future<int?> getInt(String key, {DatabaseExecutor? executor}) async {
    final val = await getRaw(key, executor: executor);
    return val is int ? val : null;
  }

  Future<bool?> getBool(String key, {DatabaseExecutor? executor}) async {
    final val = await getRaw(key, executor: executor);
    return val is bool ? val : null;
  }

  Future<String?> getString(String key, {DatabaseExecutor? executor}) async {
    final val = await getRaw(key, executor: executor);
    return val is String ? val : null;
  }

  Future<void> setValue(
    String key,
    Object? value, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? _db.raw;
    await db.insert('app_settings', {
      'key': key,
      'value_json': jsonEncode(value),
      'updated_at': _clock.nowUtcIso(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> remove(String key, {DatabaseExecutor? executor}) async {
    final db = executor ?? _db.raw;
    await db.delete('app_settings', where: 'key = ?', whereArgs: [key]);
  }
}

final appSettingsDaoProvider = Provider<AppSettingsDao>((ref) {
  return AppSettingsDao(
    ref.watch(appDatabaseProvider),
    ref.watch(appClockProvider),
  );
});
