import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/core/notifications/notification_gateway.dart';
import 'package:enjaz_app/core/notifications/notification_outbox_dao.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

enum ReminderStatus {
  pending('pending', 'قادم'),
  fired('fired', 'مُطلق'),
  snoozed('snoozed', 'مؤجل'),
  dismissed('dismissed', 'متجاهل'),
  cancelled('cancelled', 'ملغى');

  const ReminderStatus(this.dbValue, this.arabicLabel);
  final String dbValue;
  final String arabicLabel;

  static ReminderStatus fromDb(String v) =>
      ReminderStatus.values.firstWhere((e) => e.dbValue == v);
}

enum ReminderTab { upcoming, pinned, past }

@immutable
class ReminderItem {
  const ReminderItem({
    required this.id,
    required this.taskId,
    required this.taskDescription,
    required this.taskPriority,
    required this.taskStatus,
    required this.scheduledAtUtc,
    required this.timezoneId,
    required this.status,
    required this.isPinned,
    required this.notificationId,
    required this.snoozeCount,
    required this.revision,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final int taskId;
  final String taskDescription;
  final TaskPriority taskPriority;
  final TaskStatus taskStatus;
  final String scheduledAtUtc;
  final String timezoneId;
  final ReminderStatus status;
  final bool isPinned;
  final int notificationId;
  final int snoozeCount;
  final int revision;
  final String createdAt;
  final String updatedAt;

  DateTime get scheduledDateTimeUtc => DateTime.parse(scheduledAtUtc).toUtc();
}

/// مستودع التذكيرات مع idempotency لعمليات التأجيل والإلغاء وoutbox (T14 / Q08 / Q09).
class ReminderRepository {
  const ReminderRepository(
    this._db,
    this._clock, {
    this.outboxDao = const NotificationOutboxDao(),
    this.gateway,
    this.reconciler,
  });

  final AppDatabase _db;
  final AppClock _clock;
  final NotificationOutboxDao outboxDao;
  final NotificationGateway? gateway;
  final OutboxReconciler? reconciler;

  Future<void> _syncNativeNotifications({bool ensurePermission = false}) async {
    try {
      if (ensurePermission && gateway != null) {
        await gateway!.requestPermission();
      }
      await reconciler?.reconcile();
    } catch (_) {
      // تبقى العمليات محفوظة في notification_outbox لإعادة المحاولة لاحقاً.
    }
  }

  static ReminderItem _fromRow(Map<String, Object?> r) {
    return ReminderItem(
      id: r['id']! as int,
      taskId: r['task_id']! as int,
      taskDescription: (r['task_description'] as String?) ?? '',
      taskPriority: TaskPriority.fromDb(
        (r['task_priority'] as String?) ?? 'normal',
      ),
      taskStatus: TaskStatus.fromDb((r['task_status'] as String?) ?? 'pending'),
      scheduledAtUtc: r['scheduled_at_utc']! as String,
      timezoneId: r['timezone_id']! as String,
      status: ReminderStatus.fromDb(r['status']! as String),
      isPinned: (r['is_pinned']! as int) == 1,
      notificationId: r['notification_id']! as int,
      snoozeCount: r['snooze_count']! as int,
      revision: r['revision']! as int,
      createdAt: r['created_at']! as String,
      updatedAt: r['updated_at']! as String,
    );
  }

  Future<Result<ReminderItem>> addReminder({
    required int taskId,
    required DateTime scheduledAtUtc,
    String timezoneId = 'UTC',
    bool isPinned = false,
  }) async {
    final nowUtc = _clock.nowUtc();
    if (!scheduledAtUtc.toUtc().isAfter(nowUtc)) {
      return Failure(
        AppFailure.validation('يرجى اختيار تاريخ ووقت مستقبلي للتذكير.'),
      );
    }

    final nowIso = _clock.nowUtcIso();
    final schedIso = scheduledAtUtc.toUtc().toIso8601String();

    try {
      final result = await _db.transaction<Result<ReminderItem>>((txn) async {
        final taskRows = await txn.query(
          'tasks',
          columns: ['id', 'description', 'status', 'priority'],
          where: 'id = ?',
          whereArgs: [taskId],
          limit: 1,
        );
        if (taskRows.isEmpty) {
          return Failure(AppFailure.notFound('المهمة غير موجودة.'));
        }
        final status = TaskStatus.fromDb(taskRows.first['status']! as String);
        // R21 / D-79: لا تذكير لمهمة مكتملة أو ملغاة
        if (status == TaskStatus.completed || status == TaskStatus.cancelled) {
          return Failure(
            AppFailure.validation('لا يمكن إضافة تذكير لمهمة مكتملة أو ملغاة.'),
          );
        }

        final maxIdRows = await txn.rawQuery(
          'SELECT COALESCE(MAX(notification_id), 1000) AS m FROM reminders',
        );
        final nextNotifId = ((maxIdRows.first['m'] as int?) ?? 1000) + 1;

        final id = await txn.insert('reminders', {
          'task_id': taskId,
          'scheduled_at_utc': schedIso,
          'timezone_id': timezoneId,
          'status': ReminderStatus.pending.dbValue,
          'is_pinned': isPinned ? 1 : 0,
          'notification_id': nextNotifId,
          'snooze_count': 0,
          'revision': 1,
          'created_at': nowIso,
          'updated_at': nowIso,
        });

        await txn.insert('reminder_logs', {
          'reminder_id': id,
          'event_type': 'scheduled',
          'event_at': nowIso,
          'new_schedule': schedIso,
        });

        await outboxDao.enqueue(
          txn,
          notificationId: nextNotifId,
          operation: OutboxOperation.schedule,
          payload: {
            'taskId': taskId,
            'reminderId': id,
            'title': 'إنجاز — تذكير بمهمة',
            'body': taskRows.first['description'] as String,
            'scheduledAtUtc': schedIso,
          },
          revision: 1,
          createdAtUtc: nowIso,
        );

        final loaded = await _loadById(txn, id);
        return Success(loaded!);
      });
      if (result.isSuccess) {
        await _syncNativeNotifications(ensurePermission: true);
      }
      return result;
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  /// تأجيل التذكير مع idempotency عبر action_key وتجاهل revision قديم (Q09 / AC08).
  /// لا يغيّر task_date إطلاقاً (R08).
  Future<Result<ReminderItem>> snoozeReminder({
    required int reminderId,
    required DateTime newScheduledAtUtc,
    required String actionKey,
    int? expectedRevision,
  }) async {
    final nowUtc = _clock.nowUtc();
    if (!newScheduledAtUtc.toUtc().isAfter(nowUtc)) {
      return Failure(
        AppFailure.validation('يجب أن يكون وقت التأجيل الجديد في المستقبل.'),
      );
    }

    final nowIso = _clock.nowUtcIso();
    final newSchedIso = newScheduledAtUtc.toUtc().toIso8601String();

    try {
      final result = await _db.transaction<Result<ReminderItem>>((txn) async {
        // التحقق من عدم تكرار action_key (idempotency)
        final existingAction = await txn.query(
          'reminder_logs',
          columns: ['id'],
          where: 'action_key = ?',
          whereArgs: [actionKey],
          limit: 1,
        );
        final current = await _loadById(txn, reminderId);
        if (current == null) {
          return Failure(AppFailure.notFound('التذكير غير موجود.'));
        }
        if (existingAction.isNotEmpty) {
          return Success(current);
        }
        // تجاهل revision قديم بأمان
        if (expectedRevision != null && expectedRevision < current.revision) {
          return Success(current);
        }
        if (current.status == ReminderStatus.cancelled ||
            current.taskStatus == TaskStatus.completed ||
            current.taskStatus == TaskStatus.cancelled) {
          return Failure(
            AppFailure.invalidTransition(
              'لا يمكن تأجيل تذكير ملغى أو لمهمة منتهية.',
            ),
          );
        }

        final nextRev = current.revision + 1;
        await txn.update(
          'reminders',
          {
            'scheduled_at_utc': newSchedIso,
            'status': ReminderStatus.snoozed.dbValue,
            'snooze_count': current.snoozeCount + 1,
            'revision': nextRev,
            'updated_at': nowIso,
          },
          where: 'id = ?',
          whereArgs: [reminderId],
        );

        await txn.insert('reminder_logs', {
          'reminder_id': reminderId,
          'event_type': 'snoozed',
          'event_at': nowIso,
          'old_schedule': current.scheduledAtUtc,
          'new_schedule': newSchedIso,
          'action_key': actionKey,
        });

        await outboxDao.enqueue(
          txn,
          notificationId: current.notificationId,
          operation: OutboxOperation.schedule,
          payload: {
            'taskId': current.taskId,
            'reminderId': reminderId,
            'title': 'إنجاز — تذكير بمهمة',
            'body': current.taskDescription,
            'scheduledAtUtc': newSchedIso,
          },
          revision: nextRev,
          createdAtUtc: nowIso,
        );

        return Success((await _loadById(txn, reminderId))!);
      });
      if (result.isSuccess) {
        await _syncNativeNotifications(ensurePermission: true);
      }
      return result;
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  Future<Result<void>> cancelReminder(int reminderId) async {
    final nowIso = _clock.nowUtcIso();
    try {
      final result = await _db.transaction<Result<void>>((txn) async {
        final current = await _loadById(txn, reminderId);
        if (current == null) {
          return Failure(AppFailure.notFound('التذكير غير موجود.'));
        }
        final nextRev = current.revision + 1;
        await txn.update(
          'reminders',
          {
            'status': ReminderStatus.cancelled.dbValue,
            'revision': nextRev,
            'updated_at': nowIso,
          },
          where: 'id = ?',
          whereArgs: [reminderId],
        );
        await txn.insert('reminder_logs', {
          'reminder_id': reminderId,
          'event_type': 'cancelled',
          'event_at': nowIso,
        });
        await outboxDao.enqueue(
          txn,
          notificationId: current.notificationId,
          operation: OutboxOperation.cancel,
          payload: {'taskId': current.taskId, 'reminderId': reminderId},
          revision: nextRev,
          createdAtUtc: nowIso,
        );
        return const Success(null);
      });
      if (result.isSuccess) {
        await _syncNativeNotifications();
      }
      return result;
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  Future<Result<void>> togglePin(int reminderId, bool isPinned) async {
    try {
      await _db.raw.update(
        'reminders',
        {'is_pinned': isPinned ? 1 : 0, 'updated_at': _clock.nowUtcIso()},
        where: 'id = ?',
        whereArgs: [reminderId],
      );
      return const Success(null);
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  Future<Result<List<ReminderItem>>> listForTask(int taskId) async {
    try {
      final rows = await _db.raw.rawQuery(
        '''
        SELECT r.*, t.description AS task_description, t.priority AS task_priority, t.status AS task_status
        FROM reminders r
        INNER JOIN tasks t ON t.id = r.task_id
        WHERE r.task_id = ?
        ORDER BY r.scheduled_at_utc ASC
        ''',
        [taskId],
      );
      return Success(rows.map(_fromRow).toList());
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  Future<Result<List<ReminderItem>>> listForOrganization(
    int organizationId, {
    required ReminderTab tab,
  }) async {
    try {
      final where = switch (tab) {
        ReminderTab.upcoming =>
          "t.organization_id = ? AND r.status IN ('pending', 'snoozed')",
        ReminderTab.pinned =>
          "t.organization_id = ? AND r.is_pinned = 1 AND r.status IN ('pending', 'snoozed')",
        ReminderTab.past =>
          "t.organization_id = ? AND r.status IN ('fired', 'dismissed', 'cancelled')",
      };
      final rows = await _db.raw.rawQuery(
        '''
        SELECT r.*, t.description AS task_description, t.priority AS task_priority, t.status AS task_status
        FROM reminders r
        INNER JOIN tasks t ON t.id = r.task_id
        WHERE $where
        ORDER BY r.is_pinned DESC, r.scheduled_at_utc ASC
        ''',
        [organizationId],
      );
      return Success(rows.map(_fromRow).toList());
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  Future<ReminderItem?> _loadById(DatabaseExecutor db, int id) async {
    final rows = await db.rawQuery(
      '''
      SELECT r.*, t.description AS task_description, t.priority AS task_priority, t.status AS task_status
      FROM reminders r
      INNER JOIN tasks t ON t.id = r.task_id
      WHERE r.id = ?
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }
}

final reminderRepositoryProvider = Provider<ReminderRepository>((ref) {
  return ReminderRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(appClockProvider),
    gateway: ref.watch(notificationGatewayProvider),
    reconciler: ref.watch(outboxReconcilerProvider),
  );
});
