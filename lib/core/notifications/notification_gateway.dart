import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/core/notifications/notification_outbox_dao.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// بوابة الإشعارات المحلية (تُنفذ فعلياً على Android/iOS وبنسخة وهمية للاختبارات).
abstract class NotificationGateway {
  Future<bool> hasPermission();

  Future<bool> requestPermission();

  Future<void> schedule({
    required int notificationId,
    required String title,
    required String body,
    required DateTime scheduledAtUtc,
    required Map<String, Object?> payload,
  });

  Future<void> cancel(int notificationId);

  Future<Set<int>> listPendingNotificationIds();
}

/// بوابة ذاكرية آمنة للاختبارات والبيئات التي لا تدعم جدولة نظام التشغيل.
class InMemoryNotificationGateway implements NotificationGateway {
  InMemoryNotificationGateway({this.permissionGranted = true});

  bool permissionGranted;
  final Map<int, Map<String, Object?>> scheduled = {};
  bool shouldFailNext = false;

  @override
  Future<bool> hasPermission() async => permissionGranted;

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<void> schedule({
    required int notificationId,
    required String title,
    required String body,
    required DateTime scheduledAtUtc,
    required Map<String, Object?> payload,
  }) async {
    if (shouldFailNext) {
      shouldFailNext = false;
      throw StateError('Simulated scheduler failure');
    }
    if (!permissionGranted) {
      throw StateError('Notification permission denied');
    }
    scheduled[notificationId] = {
      'title': title,
      'body': body,
      'scheduledAtUtc': scheduledAtUtc.toUtc().toIso8601String(),
      'payload': payload,
    };
  }

  @override
  Future<void> cancel(int notificationId) async {
    scheduled.remove(notificationId);
  }

  @override
  Future<Set<int>> listPendingNotificationIds() async => scheduled.keys.toSet();
}

/// مصالح صندوق الصادر (Outbox) لمطابقة قاعدة البيانات مع جدولة النظام بعد commit (Q12 / AC19).
class OutboxReconciler {
  const OutboxReconciler(
    this._db,
    this._clock,
    this._gateway, {
    this.outboxDao = const NotificationOutboxDao(),
  });

  final AppDatabase _db;
  final AppClock _clock;
  final NotificationGateway _gateway;
  final NotificationOutboxDao outboxDao;

  /// معالجة جميع عمليات الجدولة والإلغاء المعلقة بشكل idempotent.
  Future<({int processed, int failed})> reconcile() async {
    final pending = await outboxDao.listPending(_db.raw);
    var processed = 0;
    var failed = 0;

    for (final entry in pending) {
      try {
        switch (entry.operation) {
          case OutboxOperation.cancel:
            await _gateway.cancel(entry.notificationId);
          case OutboxOperation.schedule:
            final payload = entry.payloadMap;
            final scheduledIso = payload['scheduledAtUtc'] as String?;
            if (scheduledIso != null) {
              await _gateway.schedule(
                notificationId: entry.notificationId,
                title: (payload['title'] as String?) ?? 'إنجاز — تذكير بمهمة',
                body: (payload['body'] as String?) ?? '',
                scheduledAtUtc: DateTime.parse(scheduledIso).toUtc(),
                payload: payload,
              );
            }
        }
        await outboxDao.markProcessed(
          _db.raw,
          id: entry.id,
          processedAtUtc: _clock.nowUtcIso(),
        );
        processed++;
      } catch (e) {
        await outboxDao.recordFailure(
          _db.raw,
          id: entry.id,
          errorMessage: e.toString(),
        );
        failed++;
      }
    }
    return (processed: processed, failed: failed);
  }
}

/// بوابة الإشعارات المحلية الفعلية على Android عبر MethodChannel وAlarmManager.
/// تعود تلقائياً إلى البوابة الذاكرية في بيئات الاختبار التي لا تحتوي قناة أصلية.
class PlatformNotificationGateway implements NotificationGateway {
  PlatformNotificationGateway({
    MethodChannel? channel,
    InMemoryNotificationGateway? fallback,
  }) : _channel =
           channel ?? const MethodChannel('com.enjaz.enjaz_app/notifications'),
       _fallback = fallback ?? InMemoryNotificationGateway();

  final MethodChannel _channel;
  final InMemoryNotificationGateway _fallback;

  @override
  Future<bool> hasPermission() async {
    try {
      final res = await _channel.invokeMethod<bool>('hasPermission');
      return res ?? true;
    } on MissingPluginException {
      return _fallback.hasPermission();
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      final res = await _channel.invokeMethod<bool>('requestPermission');
      return res ?? true;
    } on MissingPluginException {
      return _fallback.requestPermission();
    }
  }

  @override
  Future<void> schedule({
    required int notificationId,
    required String title,
    required String body,
    required DateTime scheduledAtUtc,
    required Map<String, Object?> payload,
  }) async {
    try {
      await _channel.invokeMethod<void>('schedule', {
        'notificationId': notificationId,
        'triggerAtMillis': scheduledAtUtc.toUtc().millisecondsSinceEpoch,
        'title': title,
        'body': body,
      });
    } on MissingPluginException {
      await _fallback.schedule(
        notificationId: notificationId,
        title: title,
        body: body,
        scheduledAtUtc: scheduledAtUtc,
        payload: payload,
      );
    }
  }

  @override
  Future<void> cancel(int notificationId) async {
    try {
      await _channel.invokeMethod<void>('cancel', {
        'notificationId': notificationId,
      });
    } on MissingPluginException {
      await _fallback.cancel(notificationId);
    }
  }

  @override
  Future<Set<int>> listPendingNotificationIds() async {
    try {
      final list = await _channel.invokeListMethod<int>('listPending');
      return (list ?? const <int>[]).toSet();
    } on MissingPluginException {
      return _fallback.listPendingNotificationIds();
    }
  }
}

final notificationGatewayProvider = Provider<NotificationGateway>((ref) {
  return PlatformNotificationGateway();
});

final outboxReconcilerProvider = Provider<OutboxReconciler>((ref) {
  return OutboxReconciler(
    ref.watch(appDatabaseProvider),
    ref.watch(appClockProvider),
    ref.watch(notificationGatewayProvider),
  );
});
