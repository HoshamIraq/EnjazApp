import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/features/tasks/data/repositories/sqlite_task_repository.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

enum ReportPeriod {
  today('اليوم'),
  yesterday('أمس'),
  currentWeek('هذا الأسبوع'),
  currentMonth('هذا الشهر'),
  currentYear('هذه السنة'),
  custom('فترة مخصصة');

  const ReportPeriod(this.arabicLabel);
  final String arabicLabel;
}

enum ReportDateType {
  taskDate('تاريخ المهمة'),
  completionDate('تاريخ الإنجاز'),
  createdAt('تاريخ التسجيل'),
  cancelledAt('تاريخ الإلغاء');

  const ReportDateType(this.arabicLabel);
  final String arabicLabel;
}

@immutable
class BreakdownRow {
  const BreakdownRow({
    required this.name,
    required this.count,
    this.isActive = true,
  });

  final String name;
  final int count;
  final bool isActive;
}

@immutable
class ReportStatistics {
  const ReportStatistics({
    required this.totalUniqueTasks,
    required this.completedCount,
    required this.cancelledCount,
    required this.activeCount,
    required this.overdueCount,
    required this.snoozedUniqueTasksCount,
    required this.byBeneficiary,
    required this.byEmployee,
    required this.byCategory,
    required this.tasks,
    required this.dateFrom,
    required this.dateTo,
  });

  final int totalUniqueTasks;
  final int completedCount;
  final int cancelledCount;
  final int activeCount;
  final int overdueCount;
  final int snoozedUniqueTasksCount;
  final List<BreakdownRow> byBeneficiary;
  final List<BreakdownRow> byEmployee;
  final List<BreakdownRow> byCategory;
  final List<TaskItem> tasks;
  final String dateFrom;
  final String dateTo;

  /// Q17 / AC13: null عند انعدام البيانات منعاً للقسمة على صفر.
  double? get completionRate =>
      totalUniqueTasks == 0 ? null : (completedCount / totalUniqueTasks) * 100;

  double? get cancellationRate =>
      totalUniqueTasks == 0 ? null : (cancelledCount / totalUniqueTasks) * 100;

  double? get snoozeRate => totalUniqueTasks == 0
      ? null
      : (snoozedUniqueTasksCount / totalUniqueTasks) * 100;
}

@immutable
class ReportQuery {
  const ReportQuery({
    required this.organizationId,
    this.period = ReportPeriod.currentMonth,
    this.dateType = ReportDateType.taskDate,
    this.customFrom,
    this.customTo,
    this.status,
    this.priority,
    this.beneficiaryIds = const [],
    this.employeeIds = const [],
    this.categoryId,
    this.projectId,
  });

  final int organizationId;
  final ReportPeriod period;
  final ReportDateType dateType;
  final String? customFrom;
  final String? customTo;
  final TaskStatus? status;
  final TaskPriority? priority;
  final List<int> beneficiaryIds;
  final List<int> employeeIds;
  final int? categoryId;
  final int? projectId;
}

/// مستودع التقارير والإحصاءات مع عد فريد للمهام وتفصيل many-to-many (T23 / Q16 / Q17).
class ReportRepository {
  const ReportRepository(this._db, this._clock);

  final AppDatabase _db;
  final AppClock _clock;

  /// حساب نطاق التاريخ المحلي الشامل للطرفين (الأسبوع يبدأ السبت).
  ({String from, String to}) resolveRange(ReportQuery query) {
    final today = AppClock.parseLocalDate(_clock.todayLocalDate());
    switch (query.period) {
      case ReportPeriod.today:
        final d = AppClock.formatLocalDate(today);
        return (from: d, to: d);
      case ReportPeriod.yesterday:
        final y = DateTime(today.year, today.month, today.day - 1);
        final d = AppClock.formatLocalDate(y);
        return (from: d, to: d);
      case ReportPeriod.currentWeek:
        // السبت = 0
        final daysSinceSaturday = (today.weekday + 1) % 7;
        final start = DateTime(
          today.year,
          today.month,
          today.day - daysSinceSaturday,
        );
        final end = DateTime(start.year, start.month, start.day + 6);
        return (
          from: AppClock.formatLocalDate(start),
          to: AppClock.formatLocalDate(end),
        );
      case ReportPeriod.currentMonth:
        final start = DateTime(today.year, today.month, 1);
        final end = DateTime(today.year, today.month + 1, 0);
        return (
          from: AppClock.formatLocalDate(start),
          to: AppClock.formatLocalDate(end),
        );
      case ReportPeriod.currentYear:
        final start = DateTime(today.year, 1, 1);
        final end = DateTime(today.year, 12, 31);
        return (
          from: AppClock.formatLocalDate(start),
          to: AppClock.formatLocalDate(end),
        );
      case ReportPeriod.custom:
        final f = query.customFrom ?? AppClock.formatLocalDate(today);
        final t = query.customTo ?? f;
        return (from: f, to: t);
    }
  }

  Future<Result<ReportStatistics>> buildReport(ReportQuery query) async {
    try {
      final range = resolveRange(query);
      final today = _clock.todayLocalDate();

      final taskRepo = SqliteTaskRepository(_db, _clock);
      final allRes = await taskRepo.listPage(
        TaskQueryFilter(
          organizationId: query.organizationId,
          status: query.status,
          priority: query.priority,
          beneficiaryIds: query.beneficiaryIds,
          employeeIds: query.employeeIds,
          categoryId: query.categoryId,
          projectId: query.projectId,
          pageSize: 10000,
        ),
      );
      if (allRes is Failure<List<TaskItem>>) {
        return Failure(allRes.failure);
      }

      final allTasks = allRes.dataOrNull!;
      final cohort = allTasks.where((t) {
        final dateVal = switch (query.dateType) {
          ReportDateType.taskDate => t.taskDate,
          ReportDateType.completionDate => t.completionDate,
          ReportDateType.createdAt => t.createdAt.substring(0, 10),
          ReportDateType.cancelledAt => t.cancelledAt?.substring(0, 10),
        };
        if (dateVal == null) return false;
        return dateVal.compareTo(range.from) >= 0 &&
            dateVal.compareTo(range.to) <= 0;
      }).toList();

      var completed = 0;
      var cancelled = 0;
      var active = 0;
      var overdue = 0;

      final benCounts = <int, (String, int, bool)>{};
      final empCounts = <int, (String, int, bool)>{};
      final catCounts = <String, int>{};

      for (final t in cohort) {
        switch (t.status) {
          case TaskStatus.completed:
            completed++;
          case TaskStatus.cancelled:
            cancelled++;
          case TaskStatus.pending:
          case TaskStatus.inProgress:
            active++;
            if (t.isOverdue(today)) overdue++;
        }

        for (final b in t.beneficiaries) {
          final prev = benCounts[b.id];
          benCounts[b.id] = (b.name, (prev?.$2 ?? 0) + 1, b.isActive);
        }
        for (final e in t.employees) {
          final prev = empCounts[e.id];
          empCounts[e.id] = (e.name, (prev?.$2 ?? 0) + 1, e.isActive);
        }
        final catName = t.categoryName ?? 'بدون تصنيف';
        catCounts[catName] = (catCounts[catName] ?? 0) + 1;
      }

      // عدد المهام الفريدة التي سُجل لها تأجيل واحد فأكثر ضمن المجموعة
      var snoozedTasks = 0;
      if (cohort.isNotEmpty) {
        final ids = cohort.map((t) => t.id).toList();
        final ph = List.filled(ids.length, '?').join(',');
        final snoozeRows = await _db.raw.rawQuery('''
          SELECT COUNT(DISTINCT r.task_id) AS cnt
          FROM reminders r
          WHERE r.task_id IN ($ph) AND r.snooze_count > 0
          ''', ids);
        snoozedTasks = (snoozeRows.first['cnt'] as int?) ?? 0;
      }

      final byBen =
          benCounts.values
              .map((v) => BreakdownRow(name: v.$1, count: v.$2, isActive: v.$3))
              .toList()
            ..sort((a, b) => b.count.compareTo(a.count));

      final byEmp =
          empCounts.values
              .map((v) => BreakdownRow(name: v.$1, count: v.$2, isActive: v.$3))
              .toList()
            ..sort((a, b) => b.count.compareTo(a.count));

      final byCat =
          catCounts.entries
              .map((e) => BreakdownRow(name: e.key, count: e.value))
              .toList()
            ..sort((a, b) => b.count.compareTo(a.count));

      return Success(
        ReportStatistics(
          totalUniqueTasks: cohort.length,
          completedCount: completed,
          cancelledCount: cancelled,
          activeCount: active,
          overdueCount: overdue,
          snoozedUniqueTasksCount: snoozedTasks,
          byBeneficiary: byBen,
          byEmployee: byEmp,
          byCategory: byCat,
          tasks: cohort,
          dateFrom: range.from,
          dateTo: range.to,
        ),
      );
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }
}

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  return ReportRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(appClockProvider),
  );
});
