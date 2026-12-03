import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/database/audit_writer.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/core/notifications/notification_outbox_dao.dart';
import 'package:enjaz_app/core/utils/arabic_normalizer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late AppDatabase db;
  late FakeAppClock clock;
  const auditWriter = AuditWriter();
  const outboxDao = NotificationOutboxDao();

  setUp(() async {
    db = await AppDatabase.openInMemory(factory: databaseFactoryFfi);
    clock = FakeAppClock(
      utc: DateTime.utc(2026, 12, 3, 9, 30),
      local: DateTime(2026, 12, 3, 12, 30),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('FakeAppClock formats UTC ISO and local YYYY-MM-DD independently', () {
    expect(clock.nowUtcIso(), '2026-12-03T09:30:00.000Z');
    expect(clock.todayLocalDate(), '2026-12-03');
    clock.advance(const Duration(hours: 12));
    expect(clock.todayLocalDate(), '2026-12-04');
  });

  test('Result handles success and failure cleanly', () {
    const Result<int> ok = Success(42);
    const Result<int> err = Failure(
      AppFailure(code: AppErrorCode.validation, message: 'حقل مطلوب'),
    );

    expect(ok.isSuccess, isTrue);
    expect(ok.dataOrNull, 42);
    expect(err.isFailure, isTrue);
    expect(err.failureOrNull?.code, AppErrorCode.validation);
  });

  test(
    'Transaction commits task, audit, status history, and outbox atomically',
    () async {
      final now = clock.nowUtcIso();
      final orgId = await db.raw.insert('organizations', {
        'name': 'المؤسسة الرئيسية',
        'normalized_name': ArabicNormalizer.normalize('المؤسسة الرئيسية'),
        'is_active': 1,
        'created_at': now,
        'updated_at': now,
      });

      await db.transaction((txn) async {
        final taskId = await txn.insert('tasks', {
          'organization_id': orgId,
          'description': 'مراجعة خطة العمل',
          'normalized_description': ArabicNormalizer.normalize(
            'مراجعة خطة العمل',
          ),
          'task_date': clock.todayLocalDate(),
          'status': 'pending',
          'priority': 'high',
          'created_at': now,
          'updated_at': now,
        });

        await auditWriter.writeStatusHistory(
          txn,
          taskId: taskId,
          fromStatus: null,
          toStatus: 'pending',
          eventAtUtc: now,
          source: 'ui',
        );
        await auditWriter.writeTaskAudit(
          txn,
          taskId: taskId,
          action: 'create',
          after: {'status': 'pending', 'priority': 'high'},
          eventAtUtc: now,
          source: 'ui',
        );
        await outboxDao.enqueue(
          txn,
          notificationId: 1001,
          operation: OutboxOperation.schedule,
          payload: {'taskId': taskId},
          revision: 1,
          createdAtUtc: now,
        );
      });

      expect((await db.raw.query('tasks')).length, 1);
      expect((await db.raw.query('task_status_history')).length, 1);
      expect((await db.raw.query('task_audit_logs')).length, 1);

      final pending = await outboxDao.listPending(db.raw);
      expect(pending.length, 1);
      expect(pending.first.notificationId, 1001);

      await outboxDao.recordFailure(
        db.raw,
        id: pending.first.id,
        errorMessage: 'permission_denied',
      );
      final retried = await outboxDao.listPending(db.raw);
      expect(retried.first.attempts, 1);
      expect(retried.first.lastError, 'permission_denied');

      await outboxDao.markProcessed(
        db.raw,
        id: pending.first.id,
        processedAtUtc: clock.nowUtcIso(),
      );
      expect(await outboxDao.listPending(db.raw), isEmpty);
    },
  );

  test(
    'AppSettingsDao persists typed values and supports updates/removal',
    () async {
      final dao = AppSettingsDao(db, clock);
      await dao.setValue(AppSettingKeys.currentOrganizationId, 7);
      await dao.setValue(AppSettingKeys.onboardingCompleted, true);
      await dao.setValue(AppSettingKeys.themeMode, 'dark');

      expect(await dao.getInt(AppSettingKeys.currentOrganizationId), 7);
      expect(await dao.getBool(AppSettingKeys.onboardingCompleted), isTrue);
      expect(await dao.getString(AppSettingKeys.themeMode), 'dark');

      await dao.remove(AppSettingKeys.themeMode);
      expect(await dao.getString(AppSettingKeys.themeMode), isNull);
    },
  );
}
