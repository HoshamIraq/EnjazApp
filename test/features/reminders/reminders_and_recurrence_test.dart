import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/database/reference_repository.dart';
import 'package:enjaz_app/core/notifications/notification_gateway.dart';
import 'package:enjaz_app/features/organizations/data/repositories/sqlite_organization_repository.dart';
import 'package:enjaz_app/features/reminders/data/repositories/reminder_repository.dart';
import 'package:enjaz_app/features/reminders/domain/usecases/recurrence_engine.dart';
import 'package:enjaz_app/features/tasks/data/repositories/sqlite_task_repository.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late AppDatabase db;
  late FakeAppClock clock;
  late SqliteTaskRepository taskRepo;
  late ReminderRepository remRepo;
  late InMemoryNotificationGateway gateway;
  late OutboxReconciler reconciler;
  late int orgId;
  late int benId;

  setUp(() async {
    db = await AppDatabase.openInMemory(factory: databaseFactoryFfiNoIsolate);
    clock = FakeAppClock(
      utc: DateTime.utc(2026, 12, 3, 9, 0),
      local: DateTime(2026, 12, 3, 12, 0),
    );
    final orgRepo = SqliteOrganizationRepository(
      db,
      clock,
      AppSettingsDao(db, clock),
    );
    final refRepo = SqliteReferenceRepository(db, clock);
    taskRepo = SqliteTaskRepository(db, clock);
    remRepo = ReminderRepository(db, clock);
    gateway = InMemoryNotificationGateway();
    reconciler = OutboxReconciler(db, clock, gateway);

    orgId = (await orgRepo.create(name: 'مؤسسة التذكيرات')).dataOrNull!.id;
    benId = (await refRepo.create(
      type: ReferenceType.beneficiary,
      organizationId: orgId,
      name: 'قسم المتابعة',
    )).dataOrNull!.id;
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'Q08 & Q12: completing task cancels all reminders and outbox reconciles',
    () async {
      final task = (await taskRepo.createFutureTask(
        CreateFutureTaskInput(
          organizationId: orgId,
          description: 'إرسال العرض الفني',
          taskDate: '2026-12-05',
          beneficiaryIds: [benId],
        ),
      )).dataOrNull!;

      final r1 = (await remRepo.addReminder(
        taskId: task.id,
        scheduledAtUtc: DateTime.utc(2026, 12, 4, 10, 0),
      )).dataOrNull!;
      final r2 = (await remRepo.addReminder(
        taskId: task.id,
        scheduledAtUtc: DateTime.utc(2026, 12, 5, 8, 0),
      )).dataOrNull!;

      // Reconcile initial schedules (simulating app restart after commit — Q12)
      final firstSync = await reconciler.reconcile();
      expect(firstSync.processed, 2);
      expect(await gateway.listPendingNotificationIds(), {
        r1.notificationId,
        r2.notificationId,
      });

      // Completing task cancels both reminders atomically (Q08 / AC07)
      final completed = await taskRepo.completeTask(
        taskId: task.id,
        organizationId: orgId,
      );
      expect(completed.isSuccess, isTrue);

      final secondSync = await reconciler.reconcile();
      expect(secondSync.processed, 2);
      expect(await gateway.listPendingNotificationIds(), isEmpty);
    },
  );

  test(
    'Q09 / AC08: duplicate snooze with same actionKey updates once; stale revision ignored',
    () async {
      final task = (await taskRepo.createFutureTask(
        CreateFutureTaskInput(
          organizationId: orgId,
          description: 'مراجعة الفواتير',
          taskDate: '2026-12-05',
          beneficiaryIds: [benId],
        ),
      )).dataOrNull!;

      final rem = (await remRepo.addReminder(
        taskId: task.id,
        scheduledAtUtc: DateTime.utc(2026, 12, 4, 10, 0),
      )).dataOrNull!;

      final snooze1 = (await remRepo.snoozeReminder(
        reminderId: rem.id,
        newScheduledAtUtc: DateTime.utc(2026, 12, 4, 10, 15),
        actionKey: 'act_snooze_15_001',
        expectedRevision: rem.revision,
      )).dataOrNull!;
      expect(snooze1.snoozeCount, 1);

      // Repeating same actionKey is idempotent
      final snoozeDup = (await remRepo.snoozeReminder(
        reminderId: rem.id,
        newScheduledAtUtc: DateTime.utc(2026, 12, 4, 10, 15),
        actionKey: 'act_snooze_15_001',
        expectedRevision: rem.revision,
      )).dataOrNull!;
      expect(snoozeDup.snoozeCount, 1);

      // Stale revision is ignored safely
      final stale = (await remRepo.snoozeReminder(
        reminderId: rem.id,
        newScheduledAtUtc: DateTime.utc(2026, 12, 4, 11, 0),
        actionKey: 'act_stale',
        expectedRevision: 1,
      )).dataOrNull!;
      expect(stale.snoozeCount, 1);

      // task_date remained untouched (R08)
      final reloadedTask = (await taskRepo.getById(
        task.id,
        organizationId: orgId,
      )).dataOrNull!;
      expect(reloadedTask.taskDate, '2026-12-05');
    },
  );

  test(
    'Q11 / AC10: monthly day-31 recurrence clamps Feb to 28 and leap year to 29',
    () {
      final nonLeap = RecurrenceEngine.generateOccurrenceKeys(
        spec: RecurrenceSpec(
          frequency: RecurrenceFrequency.monthly,
          startDate: DateTime(2027, 1, 31),
          dayOfMonth: 31,
        ),
        horizonEnd: DateTime(2027, 4, 30),
      );
      expect(nonLeap, ['2027-01-31', '2027-02-28', '2027-03-31', '2027-04-30']);

      final leap = RecurrenceEngine.generateOccurrenceKeys(
        spec: RecurrenceSpec(
          frequency: RecurrenceFrequency.monthly,
          startDate: DateTime(2028, 1, 31),
          dayOfMonth: 31,
        ),
        horizonEnd: DateTime(2028, 3, 31),
      );
      expect(leap, ['2028-01-31', '2028-02-29', '2028-03-31']);
    },
  );
}
