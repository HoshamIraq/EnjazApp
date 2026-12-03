import 'dart:convert';

import 'package:sqflite/sqflite.dart';

/// كاتب سجل التدقيق وتاريخ الحالات داخل نفس معاملة SQLite (R14 / FR21).
class AuditWriter {
  const AuditWriter();

  Future<void> writeTaskAudit(
    DatabaseExecutor db, {
    required int taskId,
    required String action,
    Map<String, Object?>? before,
    Map<String, Object?>? after,
    required String eventAtUtc,
    required String source,
  }) async {
    await db.insert('task_audit_logs', {
      'task_id': taskId,
      'action': action,
      'before_json': before == null ? null : jsonEncode(before),
      'after_json': after == null ? null : jsonEncode(after),
      'event_at': eventAtUtc,
      'source': source,
    });
  }

  Future<void> writeStatusHistory(
    DatabaseExecutor db, {
    required int taskId,
    String? fromStatus,
    required String toStatus,
    required String eventAtUtc,
    String? reason,
    required String source,
  }) async {
    await db.insert('task_status_history', {
      'task_id': taskId,
      'from_status': fromStatus,
      'to_status': toStatus,
      'event_at': eventAtUtc,
      'reason': reason,
      'source': source,
    });
  }
}
