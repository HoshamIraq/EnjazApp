import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/audit_writer.dart';
import 'package:enjaz_app/core/database/reference_repository.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/core/notifications/notification_outbox_dao.dart';
import 'package:enjaz_app/core/utils/arabic_normalizer.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:enjaz_app/features/tasks/domain/repositories/task_repository.dart';
import 'package:enjaz_app/features/tasks/domain/usecases/task_validators.dart';
import 'package:sqflite/sqflite.dart';

class SqliteTaskRepository implements TaskRepository {
  const SqliteTaskRepository(
    this._db,
    this._clock, {
    this.auditWriter = const AuditWriter(),
    this.outboxDao = const NotificationOutboxDao(),
  });

  final AppDatabase _db;
  final AppClock _clock;
  final AuditWriter auditWriter;
  final NotificationOutboxDao outboxDao;

  Future<AppFailure?> _ensureOrgActive(
    DatabaseExecutor db,
    int organizationId,
  ) async {
    final rows = await db.query(
      'organizations',
      columns: ['is_active'],
      where: 'id = ?',
      whereArgs: [organizationId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return AppFailure.notFound('المؤسسة غير موجودة.');
    }
    if ((rows.first['is_active']! as int) != 1) {
      return AppFailure.validation(
        'المؤسسة موقوفة حالياً ولا يمكن إضافة مهام جديدة لها.',
      );
    }
    return null;
  }

  Future<void> _cancelActiveRemindersInTxn(
    Transaction txn, {
    required int taskId,
    required String nowUtc,
  }) async {
    final activeReminders = await txn.query(
      'reminders',
      columns: ['id', 'notification_id', 'revision'],
      where: "task_id = ? AND status IN ('pending', 'snoozed')",
      whereArgs: [taskId],
    );
    for (final rem in activeReminders) {
      final remId = rem['id']! as int;
      final notifId = rem['notification_id']! as int;
      final nextRev = (rem['revision']! as int) + 1;
      await txn.update(
        'reminders',
        {'status': 'cancelled', 'revision': nextRev, 'updated_at': nowUtc},
        where: 'id = ?',
        whereArgs: [remId],
      );
      await outboxDao.enqueue(
        txn,
        notificationId: notifId,
        operation: OutboxOperation.cancel,
        payload: {'taskId': taskId, 'reminderId': remId},
        revision: nextRev,
        createdAtUtc: nowUtc,
      );
    }
  }

  Future<TaskItem?> _loadSingleTask(
    DatabaseExecutor db,
    int taskId,
    int organizationId,
  ) async {
    final rows = await db.rawQuery(
      '''
      SELECT t.*,
             c.name AS category_name,
             p.name AS project_name
      FROM tasks t
      LEFT JOIN categories c ON c.id = t.category_id
      LEFT JOIN projects p ON p.id = t.project_id
      WHERE t.id = ? AND t.organization_id = ?
      LIMIT 1
      ''',
      [taskId, organizationId],
    );
    if (rows.isEmpty) return null;
    final hydrated = await _hydrateTasks(db, rows);
    return hydrated.first;
  }

  Future<List<TaskItem>> _hydrateTasks(
    DatabaseExecutor db,
    List<Map<String, Object?>> rows,
  ) async {
    if (rows.isEmpty) return const [];
    final taskIds = rows.map((r) => r['id']! as int).toList();
    final placeholders = List.filled(taskIds.length, '?').join(',');

    final benRows = await db.rawQuery('''
      SELECT tb.task_id, b.*
      FROM task_beneficiaries tb
      INNER JOIN beneficiaries b ON b.id = tb.beneficiary_id
      WHERE tb.task_id IN ($placeholders)
      ORDER BY b.name COLLATE NOCASE ASC
      ''', taskIds);
    final benByTask = <int, List<ReferenceItem>>{};
    for (final r in benRows) {
      final tId = r['task_id']! as int;
      benByTask.putIfAbsent(tId, () => []).add(_refFromRow(r));
    }

    final empRows = await db.rawQuery('''
      SELECT te.task_id, e.*
      FROM task_employees te
      INNER JOIN employees e ON e.id = te.employee_id
      WHERE te.task_id IN ($placeholders)
      ORDER BY e.name COLLATE NOCASE ASC
      ''', taskIds);
    final empByTask = <int, List<ReferenceItem>>{};
    for (final r in empRows) {
      final tId = r['task_id']! as int;
      empByTask.putIfAbsent(tId, () => []).add(_refFromRow(r));
    }

    final attRows = await db.query(
      'task_attachments',
      where: 'task_id IN ($placeholders)',
      whereArgs: taskIds,
    );
    final attByTask = <int, TaskAttachmentInfo>{};
    for (final r in attRows) {
      final tId = r['task_id']! as int;
      attByTask[tId] = TaskAttachmentInfo(
        taskId: tId,
        relativePath: r['relative_path']! as String,
        mimeType: r['mime_type']! as String,
        bytes: r['bytes']! as int,
        createdAt: r['created_at']! as String,
      );
    }

    final remCountRows = await db.rawQuery('''
      SELECT task_id, COUNT(*) AS cnt
      FROM reminders
      WHERE task_id IN ($placeholders) AND status IN ('pending', 'snoozed')
      GROUP BY task_id
      ''', taskIds);
    final remCountByTask = <int, int>{
      for (final r in remCountRows) r['task_id']! as int: r['cnt']! as int,
    };

    return rows.map((r) {
      final id = r['id']! as int;
      return TaskItem(
        id: id,
        organizationId: r['organization_id']! as int,
        description: r['description']! as String,
        categoryId: r['category_id'] as int?,
        categoryName: r['category_name'] as String?,
        projectId: r['project_id'] as int?,
        projectName: r['project_name'] as String?,
        taskDate: r['task_date']! as String,
        status: TaskStatus.fromDb(r['status']! as String),
        priority: TaskPriority.fromDb(r['priority']! as String),
        progress: r['progress'] as int?,
        isPinned: (r['is_pinned']! as int) == 1,
        completionDate: r['completion_date'] as String?,
        completedAt: r['completed_at'] as String?,
        cancelledAt: r['cancelled_at'] as String?,
        cancellationReason: r['cancellation_reason'] as String?,
        createdAt: r['created_at']! as String,
        updatedAt: r['updated_at']! as String,
        recurrenceRuleId: r['recurrence_rule_id'] as int?,
        occurrenceKey: r['occurrence_key'] as String?,
        beneficiaries: benByTask[id] ?? const [],
        employees: empByTask[id] ?? const [],
        attachment: attByTask[id],
        activeReminderCount: remCountByTask[id] ?? 0,
      );
    }).toList();
  }

  static ReferenceItem _refFromRow(Map<String, Object?> r) {
    return ReferenceItem(
      id: r['id']! as int,
      organizationId: r['organization_id']! as int,
      name: r['name']! as String,
      isActive: (r['is_active']! as int) == 1,
      createdAt: r['created_at']! as String,
      updatedAt: r['updated_at']! as String,
    );
  }

  @override
  Future<Result<TaskItem>> createAchievement(
    CreateAchievementInput input,
  ) async {
    final descErr = TaskValidators.validateDescription(input.description);
    if (descErr != null) return Failure(descErr);
    final benErr = TaskValidators.validateBeneficiaries(input.beneficiaryIds);
    if (benErr != null) return Failure(benErr);
    final dateErr = TaskValidators.validateAchievementDate(
      input.taskDate,
      _clock.todayLocalDate(),
    );
    if (dateErr != null) return Failure(dateErr);

    final trimmedDesc = input.description.trim();
    final nowUtc = _clock.nowUtcIso();
    final uniqueBens = input.beneficiaryIds.toSet().toList();
    final uniqueEmps = input.employeeIds.toSet().toList();

    try {
      return await _db.transaction<Result<TaskItem>>((txn) async {
        final orgErr = await _ensureOrgActive(txn, input.organizationId);
        if (orgErr != null) return Failure(orgErr);

        final taskId = await txn.insert('tasks', {
          'organization_id': input.organizationId,
          'description': trimmedDesc,
          'normalized_description': ArabicNormalizer.normalize(trimmedDesc),
          'category_id': input.categoryId,
          'project_id': input.projectId,
          'task_date': input.taskDate,
          'status': TaskStatus.completed.dbValue,
          'priority': input.priority.dbValue,
          'progress': 100,
          'is_pinned': input.isPinned ? 1 : 0,
          'completion_date': input.taskDate,
          'completed_at': nowUtc,
          'created_at': nowUtc,
          'updated_at': nowUtc,
        });

        for (final benId in uniqueBens) {
          await txn.insert('task_beneficiaries', {
            'task_id': taskId,
            'beneficiary_id': benId,
          });
        }
        for (final empId in uniqueEmps) {
          await txn.insert('task_employees', {
            'task_id': taskId,
            'employee_id': empId,
          });
        }

        final created = (await _loadSingleTask(
          txn,
          taskId,
          input.organizationId,
        ))!;

        await auditWriter.writeStatusHistory(
          txn,
          taskId: taskId,
          fromStatus: null,
          toStatus: TaskStatus.completed.dbValue,
          eventAtUtc: nowUtc,
          source: input.source,
        );
        await auditWriter.writeTaskAudit(
          txn,
          taskId: taskId,
          action: 'create_achievement',
          after: created.toAuditMap(),
          eventAtUtc: nowUtc,
          source: input.source,
        );
        return Success(created);
      });
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<TaskItem>> createFutureTask(CreateFutureTaskInput input) async {
    final descErr = TaskValidators.validateDescription(input.description);
    if (descErr != null) return Failure(descErr);
    final benErr = TaskValidators.validateBeneficiaries(input.beneficiaryIds);
    if (benErr != null) return Failure(benErr);
    final dateErr = TaskValidators.validateLocalDate(input.taskDate);
    if (dateErr != null) return Failure(dateErr);
    final progErr = TaskValidators.validateProgressForStatus(
      status: TaskStatus.pending,
      progress: input.progress,
    );
    if (progErr != null) return Failure(progErr);

    final trimmedDesc = input.description.trim();
    final nowUtc = _clock.nowUtcIso();
    final uniqueBens = input.beneficiaryIds.toSet().toList();
    final uniqueEmps = input.employeeIds.toSet().toList();

    try {
      return await _db.transaction<Result<TaskItem>>((txn) async {
        final orgErr = await _ensureOrgActive(txn, input.organizationId);
        if (orgErr != null) return Failure(orgErr);

        final taskId = await txn.insert('tasks', {
          'organization_id': input.organizationId,
          'description': trimmedDesc,
          'normalized_description': ArabicNormalizer.normalize(trimmedDesc),
          'category_id': input.categoryId,
          'project_id': input.projectId,
          'task_date': input.taskDate,
          'status': TaskStatus.pending.dbValue,
          'priority': input.priority.dbValue,
          'progress': input.progress,
          'is_pinned': input.isPinned ? 1 : 0,
          'created_at': nowUtc,
          'updated_at': nowUtc,
        });

        for (final benId in uniqueBens) {
          await txn.insert('task_beneficiaries', {
            'task_id': taskId,
            'beneficiary_id': benId,
          });
        }
        for (final empId in uniqueEmps) {
          await txn.insert('task_employees', {
            'task_id': taskId,
            'employee_id': empId,
          });
        }

        final created = (await _loadSingleTask(
          txn,
          taskId,
          input.organizationId,
        ))!;

        await auditWriter.writeStatusHistory(
          txn,
          taskId: taskId,
          fromStatus: null,
          toStatus: TaskStatus.pending.dbValue,
          eventAtUtc: nowUtc,
          source: input.source,
        );
        await auditWriter.writeTaskAudit(
          txn,
          taskId: taskId,
          action: 'create_task',
          after: created.toAuditMap(),
          eventAtUtc: nowUtc,
          source: input.source,
        );
        return Success(created);
      });
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<TaskItem>> updateTask(UpdateTaskInput input) async {
    final descErr = TaskValidators.validateDescription(input.description);
    if (descErr != null) return Failure(descErr);
    final benErr = TaskValidators.validateBeneficiaries(input.beneficiaryIds);
    if (benErr != null) return Failure(benErr);
    final dateErr = TaskValidators.validateLocalDate(input.taskDate);
    if (dateErr != null) return Failure(dateErr);

    final trimmedDesc = input.description.trim();
    final nowUtc = _clock.nowUtcIso();
    final uniqueBens = input.beneficiaryIds.toSet().toList();
    final uniqueEmps = input.employeeIds.toSet().toList();

    try {
      return await _db.transaction<Result<TaskItem>>((txn) async {
        final before = await _loadSingleTask(
          txn,
          input.taskId,
          input.organizationId,
        );
        if (before == null) {
          return Failure(AppFailure.notFound('المهمة غير موجودة.'));
        }

        final effectiveProgress = before.status == TaskStatus.completed
            ? 100
            : input.progress;
        final progErr = TaskValidators.validateProgressForStatus(
          status: before.status,
          progress: effectiveProgress,
        );
        if (progErr != null) return Failure(progErr);

        await txn.update(
          'tasks',
          {
            'description': trimmedDesc,
            'normalized_description': ArabicNormalizer.normalize(trimmedDesc),
            'category_id': input.categoryId,
            'project_id': input.projectId,
            'task_date': input.taskDate,
            'priority': input.priority.dbValue,
            'progress': effectiveProgress,
            'is_pinned': input.isPinned ? 1 : 0,
            'updated_at': nowUtc,
          },
          where: 'id = ? AND organization_id = ?',
          whereArgs: [input.taskId, input.organizationId],
        );

        await txn.delete(
          'task_beneficiaries',
          where: 'task_id = ?',
          whereArgs: [input.taskId],
        );
        for (final benId in uniqueBens) {
          await txn.insert('task_beneficiaries', {
            'task_id': input.taskId,
            'beneficiary_id': benId,
          });
        }

        await txn.delete(
          'task_employees',
          where: 'task_id = ?',
          whereArgs: [input.taskId],
        );
        for (final empId in uniqueEmps) {
          await txn.insert('task_employees', {
            'task_id': input.taskId,
            'employee_id': empId,
          });
        }

        final after = (await _loadSingleTask(
          txn,
          input.taskId,
          input.organizationId,
        ))!;

        await auditWriter.writeTaskAudit(
          txn,
          taskId: input.taskId,
          action: 'update',
          before: before.toAuditMap(),
          after: after.toAuditMap(),
          eventAtUtc: nowUtc,
          source: input.source,
        );
        return Success(after);
      });
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<TaskItem>> changeStatus({
    required int taskId,
    required int organizationId,
    required TaskStatus newStatus,
    String source = 'ui',
  }) async {
    if (newStatus == TaskStatus.completed) {
      return completeTask(
        taskId: taskId,
        organizationId: organizationId,
        source: source,
      );
    }
    if (newStatus == TaskStatus.cancelled) {
      return cancelTask(
        taskId: taskId,
        organizationId: organizationId,
        source: source,
      );
    }

    final nowUtc = _clock.nowUtcIso();
    try {
      return await _db.transaction<Result<TaskItem>>((txn) async {
        final before = await _loadSingleTask(txn, taskId, organizationId);
        if (before == null) {
          return Failure(AppFailure.notFound('المهمة غير موجودة.'));
        }
        final transErr = TaskValidators.validateStatusTransition(
          from: before.status,
          to: newStatus,
        );
        if (transErr != null) return Failure(transErr);

        await txn.update(
          'tasks',
          {'status': newStatus.dbValue, 'updated_at': nowUtc},
          where: 'id = ? AND organization_id = ?',
          whereArgs: [taskId, organizationId],
        );

        final after = (await _loadSingleTask(txn, taskId, organizationId))!;
        await auditWriter.writeStatusHistory(
          txn,
          taskId: taskId,
          fromStatus: before.status.dbValue,
          toStatus: newStatus.dbValue,
          eventAtUtc: nowUtc,
          source: source,
        );
        await auditWriter.writeTaskAudit(
          txn,
          taskId: taskId,
          action: 'status_change',
          before: before.toAuditMap(),
          after: after.toAuditMap(),
          eventAtUtc: nowUtc,
          source: source,
        );
        return Success(after);
      });
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<TaskItem>> completeTask({
    required int taskId,
    required int organizationId,
    String source = 'ui',
  }) async {
    final nowUtc = _clock.nowUtcIso();
    final todayLocal = _clock.todayLocalDate();

    try {
      return await _db.transaction<Result<TaskItem>>((txn) async {
        final before = await _loadSingleTask(txn, taskId, organizationId);
        if (before == null) {
          return Failure(AppFailure.notFound('المهمة غير موجودة.'));
        }
        if (before.status == TaskStatus.completed) {
          return Success(before);
        }
        final transErr = TaskValidators.validateStatusTransition(
          from: before.status,
          to: TaskStatus.completed,
        );
        if (transErr != null) return Failure(transErr);

        await txn.update(
          'tasks',
          {
            'status': TaskStatus.completed.dbValue,
            'progress': 100,
            'completion_date': todayLocal,
            'completed_at': nowUtc,
            'updated_at': nowUtc,
          },
          where: 'id = ? AND organization_id = ?',
          whereArgs: [taskId, organizationId],
        );

        // R09: إكمال المهمة يلغي تذكيراتها المتبقية
        await _cancelActiveRemindersInTxn(txn, taskId: taskId, nowUtc: nowUtc);

        final after = (await _loadSingleTask(txn, taskId, organizationId))!;
        await auditWriter.writeStatusHistory(
          txn,
          taskId: taskId,
          fromStatus: before.status.dbValue,
          toStatus: TaskStatus.completed.dbValue,
          eventAtUtc: nowUtc,
          source: source,
        );
        await auditWriter.writeTaskAudit(
          txn,
          taskId: taskId,
          action: 'complete',
          before: before.toAuditMap(),
          after: after.toAuditMap(),
          eventAtUtc: nowUtc,
          source: source,
        );
        return Success(after);
      });
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<TaskItem>> cancelTask({
    required int taskId,
    required int organizationId,
    String? reason,
    String source = 'ui',
  }) async {
    final nowUtc = _clock.nowUtcIso();
    final trimmedReason = reason?.trim().isEmpty ?? true
        ? null
        : reason!.trim();

    try {
      return await _db.transaction<Result<TaskItem>>((txn) async {
        final before = await _loadSingleTask(txn, taskId, organizationId);
        if (before == null) {
          return Failure(AppFailure.notFound('المهمة غير موجودة.'));
        }
        final transErr = TaskValidators.validateStatusTransition(
          from: before.status,
          to: TaskStatus.cancelled,
        );
        if (transErr != null) return Failure(transErr);

        // R07: الإلغاء يحفظ النسبة السابقة ولا يفرض صفراً
        await txn.update(
          'tasks',
          {
            'status': TaskStatus.cancelled.dbValue,
            'cancelled_at': nowUtc,
            'cancellation_reason': trimmedReason,
            'updated_at': nowUtc,
          },
          where: 'id = ? AND organization_id = ?',
          whereArgs: [taskId, organizationId],
        );

        // R09: إلغاء المهمة يلغي تذكيراتها
        await _cancelActiveRemindersInTxn(txn, taskId: taskId, nowUtc: nowUtc);

        final after = (await _loadSingleTask(txn, taskId, organizationId))!;
        await auditWriter.writeStatusHistory(
          txn,
          taskId: taskId,
          fromStatus: before.status.dbValue,
          toStatus: TaskStatus.cancelled.dbValue,
          eventAtUtc: nowUtc,
          reason: trimmedReason,
          source: source,
        );
        await auditWriter.writeTaskAudit(
          txn,
          taskId: taskId,
          action: 'cancel',
          before: before.toAuditMap(),
          after: after.toAuditMap(),
          eventAtUtc: nowUtc,
          source: source,
        );
        return Success(after);
      });
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<TaskItem>> reactivateTask({
    required int taskId,
    required int organizationId,
    String source = 'ui',
  }) async {
    final nowUtc = _clock.nowUtcIso();
    try {
      return await _db.transaction<Result<TaskItem>>((txn) async {
        final before = await _loadSingleTask(txn, taskId, organizationId);
        if (before == null) {
          return Failure(AppFailure.notFound('المهمة غير موجودة.'));
        }
        if (before.status != TaskStatus.cancelled) {
          return Failure(
            AppFailure.invalidTransition(
              'يمكن إعادة تفعيل المهام الملغاة فقط.',
            ),
          );
        }

        // R10: تعود pending دون إعادة جدولة مواعيد قديمة، مع الاحتفاظ بالسجل
        await txn.update(
          'tasks',
          {
            'status': TaskStatus.pending.dbValue,
            'cancelled_at': null,
            'cancellation_reason': null,
            'updated_at': nowUtc,
          },
          where: 'id = ? AND organization_id = ?',
          whereArgs: [taskId, organizationId],
        );

        final after = (await _loadSingleTask(txn, taskId, organizationId))!;
        await auditWriter.writeStatusHistory(
          txn,
          taskId: taskId,
          fromStatus: TaskStatus.cancelled.dbValue,
          toStatus: TaskStatus.pending.dbValue,
          eventAtUtc: nowUtc,
          source: source,
        );
        await auditWriter.writeTaskAudit(
          txn,
          taskId: taskId,
          action: 'reactivate',
          before: before.toAuditMap(),
          after: after.toAuditMap(),
          eventAtUtc: nowUtc,
          source: source,
        );
        return Success(after);
      });
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<DuplicateTaskResult>> duplicateTask({
    required int taskId,
    required int organizationId,
    String source = 'ui',
  }) async {
    final nowUtc = _clock.nowUtcIso();
    final todayLocal = _clock.todayLocalDate();

    try {
      return await _db.transaction<Result<DuplicateTaskResult>>((txn) async {
        final original = await _loadSingleTask(txn, taskId, organizationId);
        if (original == null) {
          return Failure(AppFailure.notFound('المهمة غير موجودة.'));
        }

        final skipped = <String>[];
        final activeBenIds = <int>[];
        for (final b in original.beneficiaries) {
          if (b.isActive) {
            activeBenIds.add(b.id);
          } else {
            skipped.add(b.name);
          }
        }
        if (activeBenIds.isEmpty) {
          return Failure(
            AppFailure.validation(
              'تعذر نسخ المهمة لأن جميع الجهات المرتبطة بها موقوفة حالياً.',
            ),
          );
        }

        final activeEmpIds = <int>[];
        for (final e in original.employees) {
          if (e.isActive) {
            activeEmpIds.add(e.id);
          } else {
            skipped.add(e.name);
          }
        }

        int? categoryId = original.categoryId;
        if (categoryId != null) {
          final rows = await txn.query(
            'categories',
            columns: ['is_active', 'name'],
            where: 'id = ?',
            whereArgs: [categoryId],
          );
          if (rows.isEmpty || (rows.first['is_active']! as int) != 1) {
            if (rows.isNotEmpty) skipped.add(rows.first['name']! as String);
            categoryId = null;
          }
        }

        int? projectId = original.projectId;
        if (projectId != null) {
          final rows = await txn.query(
            'projects',
            columns: ['is_active', 'name'],
            where: 'id = ?',
            whereArgs: [projectId],
          );
          if (rows.isEmpty || (rows.first['is_active']! as int) != 1) {
            if (rows.isNotEmpty) skipped.add(rows.first['name']! as String);
            projectId = null;
          }
        }

        // R11: نسخة جديدة pending بتاريخ اليوم، بلا سجل سابق أو تذكيرات أو صورة
        final newId = await txn.insert('tasks', {
          'organization_id': organizationId,
          'description': original.description,
          'normalized_description': ArabicNormalizer.normalize(
            original.description,
          ),
          'category_id': categoryId,
          'project_id': projectId,
          'task_date': todayLocal,
          'status': TaskStatus.pending.dbValue,
          'priority': original.priority.dbValue,
          'progress': null,
          'is_pinned': 0,
          'created_at': nowUtc,
          'updated_at': nowUtc,
        });

        for (final bId in activeBenIds) {
          await txn.insert('task_beneficiaries', {
            'task_id': newId,
            'beneficiary_id': bId,
          });
        }
        for (final eId in activeEmpIds) {
          await txn.insert('task_employees', {
            'task_id': newId,
            'employee_id': eId,
          });
        }

        final duplicated = (await _loadSingleTask(txn, newId, organizationId))!;
        await auditWriter.writeStatusHistory(
          txn,
          taskId: newId,
          fromStatus: null,
          toStatus: TaskStatus.pending.dbValue,
          eventAtUtc: nowUtc,
          source: source,
        );
        await auditWriter.writeTaskAudit(
          txn,
          taskId: newId,
          action: 'duplicate',
          after: {
            ...duplicated.toAuditMap(),
            'duplicated_from_task_id': original.id,
          },
          eventAtUtc: nowUtc,
          source: source,
        );
        return Success(
          DuplicateTaskResult(task: duplicated, skippedInactiveNames: skipped),
        );
      });
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<TaskItem>> togglePin({
    required int taskId,
    required int organizationId,
    required bool isPinned,
    String source = 'ui',
  }) async {
    final nowUtc = _clock.nowUtcIso();
    try {
      return await _db.transaction<Result<TaskItem>>((txn) async {
        final before = await _loadSingleTask(txn, taskId, organizationId);
        if (before == null) {
          return Failure(AppFailure.notFound('المهمة غير موجودة.'));
        }
        await txn.update(
          'tasks',
          {'is_pinned': isPinned ? 1 : 0, 'updated_at': nowUtc},
          where: 'id = ? AND organization_id = ?',
          whereArgs: [taskId, organizationId],
        );
        final after = (await _loadSingleTask(txn, taskId, organizationId))!;
        await auditWriter.writeTaskAudit(
          txn,
          taskId: taskId,
          action: isPinned ? 'pin' : 'unpin',
          before: {'is_pinned': before.isPinned},
          after: {'is_pinned': after.isPinned},
          eventAtUtc: nowUtc,
          source: source,
        );
        return Success(after);
      });
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<TaskItem?>> getById(
    int taskId, {
    required int organizationId,
  }) async {
    try {
      final task = await _loadSingleTask(_db.raw, taskId, organizationId);
      return Success(task);
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<List<TaskItem>>> listPage(TaskQueryFilter filter) async {
    try {
      final today = _clock.todayLocalDate();
      final whereParts = <String>['t.organization_id = ?'];
      final args = <Object?>[filter.organizationId];

      switch (filter.quickFilter) {
        case TaskQuickFilter.all:
          break;
        case TaskQuickFilter.today:
          whereParts.add("t.task_date = ? AND t.status != 'cancelled'");
          args.add(today);
        case TaskQuickFilter.upcoming:
          whereParts.add(
            "t.task_date > ? AND t.status IN ('pending', 'in_progress')",
          );
          args.add(today);
        case TaskQuickFilter.inProgress:
          whereParts.add("t.status = 'in_progress'");
        case TaskQuickFilter.completed:
          whereParts.add("t.status = 'completed'");
        case TaskQuickFilter.cancelled:
          whereParts.add("t.status = 'cancelled'");
        case TaskQuickFilter.overdue:
          whereParts.add(
            "t.task_date < ? AND t.status IN ('pending', 'in_progress')",
          );
          args.add(today);
        case TaskQuickFilter.pinned:
          whereParts.add("t.is_pinned = 1 AND t.status != 'cancelled'");
      }

      if (filter.status != null) {
        whereParts.add('t.status = ?');
        args.add(filter.status!.dbValue);
      }
      if (filter.priority != null) {
        whereParts.add('t.priority = ?');
        args.add(filter.priority!.dbValue);
      }
      if (filter.categoryId != null) {
        whereParts.add('t.category_id = ?');
        args.add(filter.categoryId);
      }
      if (filter.projectId != null) {
        whereParts.add('t.project_id = ?');
        args.add(filter.projectId);
      }
      if (filter.pinnedOnly) {
        whereParts.add('t.is_pinned = 1');
      }
      if (filter.dateFrom != null) {
        whereParts.add('t.task_date >= ?');
        args.add(filter.dateFrom);
      }
      if (filter.dateTo != null) {
        whereParts.add('t.task_date <= ?');
        args.add(filter.dateTo);
      }

      // استخدام EXISTS لمرشحات many-to-many منعاً لتكرار المهام (04_ERD)
      if (filter.beneficiaryIds.isNotEmpty) {
        final ph = List.filled(filter.beneficiaryIds.length, '?').join(',');
        whereParts.add(
          'EXISTS (SELECT 1 FROM task_beneficiaries tb WHERE tb.task_id = t.id AND tb.beneficiary_id IN ($ph))',
        );
        args.addAll(filter.beneficiaryIds);
      }
      if (filter.employeeIds.isNotEmpty) {
        final ph = List.filled(filter.employeeIds.length, '?').join(',');
        whereParts.add(
          'EXISTS (SELECT 1 FROM task_employees te WHERE te.task_id = t.id AND te.employee_id IN ($ph))',
        );
        args.addAll(filter.employeeIds);
      }

      final normalizedQuery = filter.searchQuery == null
          ? ''
          : ArabicNormalizer.normalize(filter.searchQuery!);
      if (normalizedQuery.isNotEmpty) {
        final like = '%$normalizedQuery%';
        whereParts.add('''
          (
            t.normalized_description LIKE ?
            OR EXISTS (
              SELECT 1 FROM task_beneficiaries tb
              INNER JOIN beneficiaries b ON b.id = tb.beneficiary_id
              WHERE tb.task_id = t.id AND b.normalized_name LIKE ?
            )
            OR EXISTS (
              SELECT 1 FROM task_employees te
              INNER JOIN employees e ON e.id = te.employee_id
              WHERE te.task_id = t.id AND e.normalized_name LIKE ?
            )
          )
        ''');
        args.addAll([like, like, like]);
      }

      final orderBy = switch (filter.sort) {
        TaskSort.newest => 't.is_pinned DESC, t.task_date DESC, t.id DESC',
        TaskSort.oldest => 't.is_pinned DESC, t.task_date ASC, t.id ASC',
        TaskSort.priorityHighToLow =>
          '''
          t.is_pinned DESC,
          CASE t.priority
            WHEN 'urgent' THEN 4
            WHEN 'high' THEN 3
            WHEN 'normal' THEN 2
            ELSE 1
          END DESC,
          t.task_date ASC,
          t.id DESC
        ''',
      };

      final offset = filter.page * filter.pageSize;
      final rows = await _db.raw.rawQuery(
        '''
        SELECT t.*,
               c.name AS category_name,
               p.name AS project_name
        FROM tasks t
        LEFT JOIN categories c ON c.id = t.category_id
        LEFT JOIN projects p ON p.id = t.project_id
        WHERE ${whereParts.join(' AND ')}
        ORDER BY $orderBy
        LIMIT ? OFFSET ?
        ''',
        [...args, filter.pageSize, offset],
      );

      return Success(await _hydrateTasks(_db.raw, rows));
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<List<TaskAuditEntry>>> listAuditLogs(int taskId) async {
    try {
      final rows = await _db.raw.query(
        'task_audit_logs',
        where: 'task_id = ?',
        whereArgs: [taskId],
        orderBy: 'event_at DESC, id DESC',
      );
      return Success(
        rows
            .map(
              (r) => TaskAuditEntry(
                id: r['id']! as int,
                taskId: r['task_id']! as int,
                action: r['action']! as String,
                beforeJson: r['before_json'] as String?,
                afterJson: r['after_json'] as String?,
                eventAt: r['event_at']! as String,
                source: r['source']! as String,
              ),
            )
            .toList(),
      );
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<List<TaskStatusHistoryEntry>>> listStatusHistory(
    int taskId,
  ) async {
    try {
      final rows = await _db.raw.query(
        'task_status_history',
        where: 'task_id = ?',
        whereArgs: [taskId],
        orderBy: 'event_at DESC, id DESC',
      );
      return Success(
        rows
            .map(
              (r) => TaskStatusHistoryEntry(
                id: r['id']! as int,
                taskId: r['task_id']! as int,
                fromStatus: r['from_status'] as String?,
                toStatus: r['to_status']! as String,
                eventAt: r['event_at']! as String,
                reason: r['reason'] as String?,
                source: r['source']! as String,
              ),
            )
            .toList(),
      );
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }
}
