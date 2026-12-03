import 'dart:convert';

import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/database/reference_repository.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/features/organizations/data/repositories/sqlite_organization_repository.dart';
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
  late SqliteOrganizationRepository orgRepo;
  late SqliteReferenceRepository refRepo;
  late SqliteTaskRepository taskRepo;
  late int orgId;
  late int ben1;
  late int ben2;
  late int emp1;
  late int emp2;

  setUp(() async {
    db = await AppDatabase.openInMemory(factory: databaseFactoryFfiNoIsolate);
    clock = FakeAppClock(
      utc: DateTime.utc(2026, 12, 3, 9, 0),
      local: DateTime(2026, 12, 3, 12, 0),
    );
    orgRepo = SqliteOrganizationRepository(
      db,
      clock,
      AppSettingsDao(db, clock),
    );
    refRepo = SqliteReferenceRepository(db, clock);
    taskRepo = SqliteTaskRepository(db, clock);

    orgId = (await orgRepo.create(name: 'المؤسسة الرئيسية')).dataOrNull!.id;
    ben1 = (await refRepo.create(
      type: ReferenceType.beneficiary,
      organizationId: orgId,
      name: 'قسم التقنية',
    )).dataOrNull!.id;
    ben2 = (await refRepo.create(
      type: ReferenceType.beneficiary,
      organizationId: orgId,
      name: 'قسم الصيانة',
    )).dataOrNull!.id;
    emp1 = (await refRepo.create(
      type: ReferenceType.employee,
      organizationId: orgId,
      name: 'محمد سالم',
    )).dataOrNull!.id;
    emp2 = (await refRepo.create(
      type: ReferenceType.employee,
      organizationId: orgId,
      name: 'سارة علي',
    )).dataOrNull!.id;
  });

  tearDown(() async {
    await db.close();
  });

  test('Q02: rejects achievement without description or beneficiary', () async {
    final noDesc = await taskRepo.createAchievement(
      CreateAchievementInput(
        organizationId: orgId,
        description: '   ',
        taskDate: '2026-12-03',
        beneficiaryIds: [ben1],
      ),
    );
    expect(noDesc.isFailure, isTrue);
    expect(noDesc.failureOrNull?.code, AppErrorCode.validation);

    final noBen = await taskRepo.createAchievement(
      CreateAchievementInput(
        organizationId: orgId,
        description: 'إنجاز مهم',
        taskDate: '2026-12-03',
        beneficiaryIds: const [],
      ),
    );
    expect(noBen.isFailure, isTrue);
    expect(noBen.failureOrNull?.code, AppErrorCode.validation);
  });

  test(
    'Q03: saves backdated achievement with separate completionDate and createdAt',
    () async {
      final res = await taskRepo.createAchievement(
        CreateAchievementInput(
          organizationId: orgId,
          description: 'صيانة الخوادم الرئيسية',
          taskDate: '2026-11-28',
          beneficiaryIds: [ben1, ben2],
          employeeIds: [emp1, emp2],
        ),
      );
      expect(res.isSuccess, isTrue);
      final task = res.dataOrNull!;
      expect(task.status, TaskStatus.completed);
      expect(task.progress, 100);
      expect(task.taskDate, '2026-11-28');
      expect(task.completionDate, '2026-11-28');
      expect(task.createdAt, '2026-12-03T09:00:00.000Z');
      expect(task.beneficiaries.length, 2);
      expect(task.employees.length, 2);

      // Rejects future date on direct achievement (R04)
      final futureRes = await taskRepo.createAchievement(
        CreateAchievementInput(
          organizationId: orgId,
          description: 'إنجاز مستقبلي',
          taskDate: '2026-12-10',
          beneficiaryIds: [ben1],
        ),
      );
      expect(futureRes.isFailure, isTrue);
    },
  );

  test(
    'R06/R07: enforces status machine and rejects reopening completed task',
    () async {
      final created = (await taskRepo.createFutureTask(
        CreateFutureTaskInput(
          organizationId: orgId,
          description: 'متابعة العقد السنوي',
          taskDate: '2026-12-05',
          beneficiaryIds: [ben1],
          progress: 40,
        ),
      )).dataOrNull!;

      // Rejects progress=100 on non-completed task
      final invalid100 = await taskRepo.updateTask(
        UpdateTaskInput(
          taskId: created.id,
          organizationId: orgId,
          description: created.description,
          taskDate: created.taskDate,
          beneficiaryIds: [ben1],
          progress: 100,
        ),
      );
      expect(invalid100.isFailure, isTrue);

      // pending -> inProgress -> completed
      final inProg = await taskRepo.changeStatus(
        taskId: created.id,
        organizationId: orgId,
        newStatus: TaskStatus.inProgress,
      );
      expect(inProg.dataOrNull?.status, TaskStatus.inProgress);

      final completed = await taskRepo.completeTask(
        taskId: created.id,
        organizationId: orgId,
      );
      expect(completed.dataOrNull?.status, TaskStatus.completed);
      expect(completed.dataOrNull?.progress, 100);
      expect(completed.dataOrNull?.completionDate, '2026-12-03');

      // Cannot reopen completed task
      final reopen = await taskRepo.changeStatus(
        taskId: created.id,
        organizationId: orgId,
        newStatus: TaskStatus.pending,
      );
      expect(reopen.isFailure, isTrue);
      expect(reopen.failureOrNull?.code, AppErrorCode.invalidTransition);
    },
  );

  test(
    'Q10: cancel preserves progress & writes reason; reactivate returns to pending',
    () async {
      final created = (await taskRepo.createFutureTask(
        CreateFutureTaskInput(
          organizationId: orgId,
          description: 'اجتماع الموردين',
          taskDate: '2026-12-01',
          beneficiaryIds: [ben1],
          progress: 35,
        ),
      )).dataOrNull!;

      expect(created.isOverdue(clock.todayLocalDate()), isTrue);

      final cancelled = (await taskRepo.cancelTask(
        taskId: created.id,
        organizationId: orgId,
        reason: 'تأجيل من الجهة',
      )).dataOrNull!;
      expect(cancelled.status, TaskStatus.cancelled);
      expect(cancelled.progress, 35);
      expect(cancelled.cancellationReason, 'تأجيل من الجهة');

      final reactivated = (await taskRepo.reactivateTask(
        taskId: created.id,
        organizationId: orgId,
      )).dataOrNull!;
      expect(reactivated.status, TaskStatus.pending);
      expect(reactivated.cancellationReason, isNull);

      final history = (await taskRepo.listStatusHistory(
        created.id,
      )).dataOrNull!;
      expect(history.length, 3); // create, cancel, reactivate
    },
  );

  test('Q27: editing task writes accurate before/after audit log', () async {
    final created = (await taskRepo.createFutureTask(
      CreateFutureTaskInput(
        organizationId: orgId,
        description: 'وصف قديم',
        taskDate: '2026-12-04',
        beneficiaryIds: [ben1],
      ),
    )).dataOrNull!;

    await taskRepo.updateTask(
      UpdateTaskInput(
        taskId: created.id,
        organizationId: orgId,
        description: 'وصف محدّث',
        taskDate: '2026-12-06',
        beneficiaryIds: [ben1, ben2],
        priority: TaskPriority.urgent,
      ),
    );

    final logs = (await taskRepo.listAuditLogs(created.id)).dataOrNull!;
    final updateLog = logs.firstWhere((l) => l.action == 'update');
    final before = jsonDecode(updateLog.beforeJson!) as Map<String, dynamic>;
    final after = jsonDecode(updateLog.afterJson!) as Map<String, dynamic>;
    expect(before['description'], 'وصف قديم');
    expect(after['description'], 'وصف محدّث');
    expect(after['priority'], 'urgent');
  });

  test(
    'R11: duplicate creates fresh pending task with active links only',
    () async {
      final created = (await taskRepo.createAchievement(
        CreateAchievementInput(
          organizationId: orgId,
          description: 'جرد المستودع',
          taskDate: '2026-12-01',
          beneficiaryIds: [ben1, ben2],
          employeeIds: [emp1, emp2],
        ),
      )).dataOrNull!;

      // Deactivate emp2 before duplicating
      await refRepo.setActive(
        type: ReferenceType.employee,
        id: emp2,
        organizationId: orgId,
        isActive: false,
      );

      final dup = (await taskRepo.duplicateTask(
        taskId: created.id,
        organizationId: orgId,
      )).dataOrNull!;

      expect(dup.task.id, isNot(created.id));
      expect(dup.task.status, TaskStatus.pending);
      expect(dup.task.taskDate, '2026-12-03');
      expect(dup.task.employees.map((e) => e.id), [emp1]);
      expect(dup.skippedInactiveNames, contains('سارة علي'));
    },
  );

  test(
    'listPage with multiple beneficiaries/employees never duplicates tasks',
    () async {
      await taskRepo.createAchievement(
        CreateAchievementInput(
          organizationId: orgId,
          description: 'مهمة مشتركة بين جهتين وموظفين',
          taskDate: '2026-12-03',
          beneficiaryIds: [ben1, ben2],
          employeeIds: [emp1, emp2],
        ),
      );

      final page = (await taskRepo.listPage(
        TaskQueryFilter(
          organizationId: orgId,
          beneficiaryIds: [ben1, ben2],
          employeeIds: [emp1, emp2],
        ),
      )).dataOrNull!;
      expect(page.length, 1);
    },
  );
}
