import 'dart:convert';

import 'package:sqflite/sqflite.dart';

enum OutboxOperation {
  schedule('schedule'),
  cancel('cancel');

  const OutboxOperation(this.dbValue);
  final String dbValue;

  static OutboxOperation fromDb(String value) =>
      OutboxOperation.values.firstWhere((e) => e.dbValue == value);
}

class OutboxEntry {
  const OutboxEntry({
    required this.id,
    required this.notificationId,
    required this.operation,
    required this.payloadJson,
    required this.revision,
    required this.attempts,
    this.lastError,
    required this.createdAt,
    this.processedAt,
  });

  final int id;
  final int notificationId;
  final OutboxOperation operation;
  final String payloadJson;
  final int revision;
  final int attempts;
  final String? lastError;
  final String createdAt;
  final String? processedAt;

  Map<String, Object?> get payloadMap =>
      (jsonDecode(payloadJson) as Map).cast<String, Object?>();

  factory OutboxEntry.fromRow(Map<String, Object?> row) {
    return OutboxEntry(
      id: row['id']! as int,
      notificationId: row['notification_id']! as int,
      operation: OutboxOperation.fromDb(row['operation']! as String),
      payloadJson: row['payload_json']! as String,
      revision: row['revision']! as int,
      attempts: row['attempts']! as int,
      lastError: row['last_error'] as String?,
      createdAt: row['created_at']! as String,
      processedAt: row['processed_at'] as String?,
    );
  }
}

/// صندوق الصادر المتين لمصالحة الإشعارات مع نظام التشغيل بعد commit (09_NOTIFICATIONS).
class NotificationOutboxDao {
  const NotificationOutboxDao();

  Future<int> enqueue(
    DatabaseExecutor db, {
    required int notificationId,
    required OutboxOperation operation,
    required Map<String, Object?> payload,
    required int revision,
    required String createdAtUtc,
  }) {
    return db.insert('notification_outbox', {
      'notification_id': notificationId,
      'operation': operation.dbValue,
      'payload_json': jsonEncode(payload),
      'revision': revision,
      'attempts': 0,
      'created_at': createdAtUtc,
    });
  }

  Future<List<OutboxEntry>> listPending(
    DatabaseExecutor db, {
    int maxAttempts = 5,
    int limit = 100,
  }) async {
    final rows = await db.query(
      'notification_outbox',
      where: 'processed_at IS NULL AND attempts < ?',
      whereArgs: [maxAttempts],
      orderBy: 'created_at ASC, id ASC',
      limit: limit,
    );
    return rows.map(OutboxEntry.fromRow).toList();
  }

  Future<void> markProcessed(
    DatabaseExecutor db, {
    required int id,
    required String processedAtUtc,
  }) async {
    await db.update(
      'notification_outbox',
      {'processed_at': processedAtUtc, 'last_error': null},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> recordFailure(
    DatabaseExecutor db, {
    required int id,
    required String errorMessage,
  }) async {
    await db.rawUpdate(
      '''
      UPDATE notification_outbox
      SET attempts = attempts + 1, last_error = ?
      WHERE id = ?
      ''',
      [errorMessage, id],
    );
  }
}
