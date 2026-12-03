import 'package:flutter_riverpod/flutter_riverpod.dart';

/// عقد الساعة القابل للحقن لفصل الوقت الحقيقي عن الاختبارات (08_ARCHITECTURE).
abstract class AppClock {
  DateTime nowUtc();

  DateTime nowLocal();

  String nowUtcIso() => nowUtc().toUtc().toIso8601String();

  /// تاريخ التقويم المحلي بصيغة YYYY-MM-DD مستقل عن توقيت UTC.
  String todayLocalDate() => formatLocalDate(nowLocal());

  static String formatLocalDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime parseLocalDate(String yyyyMmDd) {
    final parts = yyyyMmDd.split('-');
    if (parts.length != 3) {
      throw FormatException('صيغة تاريخ غير صالحة: $yyyyMmDd');
    }
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }
}

class SystemAppClock extends AppClock {
  @override
  DateTime nowUtc() => DateTime.now().toUtc();

  @override
  DateTime nowLocal() => DateTime.now();
}

/// ساعة وهمية حتمية للاختبارات.
class FakeAppClock extends AppClock {
  FakeAppClock({required DateTime utc, DateTime? local})
    : _utc = utc.toUtc(),
      _local = local ?? utc.toLocal();

  DateTime _utc;
  DateTime _local;

  void advance(Duration delta) {
    _utc = _utc.add(delta);
    _local = _local.add(delta);
  }

  void setTime({required DateTime utc, DateTime? local}) {
    _utc = utc.toUtc();
    _local = local ?? utc.toLocal();
  }

  @override
  DateTime nowUtc() => _utc;

  @override
  DateTime nowLocal() => _local;
}

final appClockProvider = Provider<AppClock>((ref) => SystemAppClock());
