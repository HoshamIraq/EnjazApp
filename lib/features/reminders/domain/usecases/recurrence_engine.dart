import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:flutter/foundation.dart';

enum RecurrenceFrequency {
  daily('daily', 'يومي'),
  weekly('weekly', 'أسبوعي'),
  monthly('monthly', 'شهري'),
  yearly('yearly', 'سنوي');

  const RecurrenceFrequency(this.dbValue, this.arabicLabel);
  final String dbValue;
  final String arabicLabel;
}

@immutable
class RecurrenceSpec {
  const RecurrenceSpec({
    required this.frequency,
    this.interval = 1,
    required this.startDate,
    this.endDate,
    this.weekdays = const {},
    this.dayOfMonth,
    this.monthOfYear,
  });

  final RecurrenceFrequency frequency;
  final int interval;
  final DateTime startDate;
  final DateTime? endDate;

  /// أيام الأسبوع وفق Dart DateTime.weekday (1=الاثنين .. 7=الأحد).
  final Set<int> weekdays;
  final int? dayOfMonth;
  final int? monthOfYear;
}

/// محرك توليد وقوعات التكرار ضمن أفق محدود (rolling horizon) وفق 09_NOTIFICATIONS وQ11/AC10.
abstract final class RecurrenceEngine {
  static int daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  /// توليد مفاتيح الوقوع (YYYY-MM-DD) الشاملة لـ startDate ضمن [fromDate..horizonEnd].
  static List<String> generateOccurrenceKeys({
    required RecurrenceSpec spec,
    required DateTime horizonEnd,
    int maxCount = 60,
  }) {
    if (spec.interval <= 0) return const [];
    final effectiveEnd =
        spec.endDate != null && spec.endDate!.isBefore(horizonEnd)
        ? spec.endDate!
        : horizonEnd;
    final start = DateTime(
      spec.startDate.year,
      spec.startDate.month,
      spec.startDate.day,
    );
    if (effectiveEnd.isBefore(start)) return const [];

    final keys = <String>[];
    switch (spec.frequency) {
      case RecurrenceFrequency.daily:
        var cursor = start;
        while (!cursor.isAfter(effectiveEnd) && keys.length < maxCount) {
          keys.add(AppClock.formatLocalDate(cursor));
          cursor = DateTime(
            cursor.year,
            cursor.month,
            cursor.day + spec.interval,
          );
        }

      case RecurrenceFrequency.weekly:
        final targetDays = spec.weekdays.isEmpty
            ? {start.weekday}
            : spec.weekdays;
        var cursor = start;
        while (!cursor.isAfter(effectiveEnd) && keys.length < maxCount) {
          final weekDiff = cursor.difference(start).inDays ~/ 7;
          if (weekDiff % spec.interval == 0 &&
              targetDays.contains(cursor.weekday)) {
            keys.add(AppClock.formatLocalDate(cursor));
          }
          cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
        }

      case RecurrenceFrequency.monthly:
        // سياسة آخر يوم للشهر عند عدم وجود اليوم (مثل 31 شباط -> 28/29 — Q11 / AC10)
        final desiredDay = spec.dayOfMonth ?? start.day;
        var step = 0;
        while (keys.length < maxCount) {
          final totalMonths =
              (start.year * 12 + (start.month - 1)) + (step * spec.interval);
          final year = totalMonths ~/ 12;
          final month = (totalMonths % 12) + 1;
          final clampedDay = desiredDay.clamp(1, daysInMonth(year, month));
          final candidate = DateTime(year, month, clampedDay);
          if (candidate.isAfter(effectiveEnd)) break;
          if (!candidate.isBefore(start)) {
            keys.add(AppClock.formatLocalDate(candidate));
          }
          step++;
        }

      case RecurrenceFrequency.yearly:
        final desiredMonth = spec.monthOfYear ?? start.month;
        final desiredDay = spec.dayOfMonth ?? start.day;
        var step = 0;
        while (keys.length < maxCount) {
          final year = start.year + (step * spec.interval);
          final clampedDay = desiredDay.clamp(
            1,
            daysInMonth(year, desiredMonth),
          );
          final candidate = DateTime(year, desiredMonth, clampedDay);
          if (candidate.isAfter(effectiveEnd)) break;
          if (!candidate.isBefore(start)) {
            keys.add(AppClock.formatLocalDate(candidate));
          }
          step++;
        }
    }
    return keys;
  }
}
