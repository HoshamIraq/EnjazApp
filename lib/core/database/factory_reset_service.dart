import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/core/files/image_store.dart';
import 'package:enjaz_app/core/notifications/notification_gateway.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

/// جداول البيانات القابلة للتصفير الاختياري من شاشة «ضبط المصنع».
enum FactoryResetTable {
  tasks(
    arabicLabel: 'المهام والإنجازات',
    subtitle: 'المهام، سجل التعديلات، المرفقات، والتنبيهات المرتبطة',
    icon: Icons.checklist_rounded,
  ),
  reminders(
    arabicLabel: 'التذكيرات والتنبيهات',
    subtitle: 'جميع التنبيهات المجدولة وإشعارات النظام',
    icon: Icons.notifications_off_outlined,
  ),
  beneficiaries(
    arabicLabel: 'الجهات',
    subtitle: 'جميع الجهات المسجلة مع فك ارتباطها بالمهام والمشاريع',
    icon: Icons.groups_outlined,
  ),
  employees(
    arabicLabel: 'الكوادر / المنفذون',
    subtitle: 'جميع أفراد الكادر مع فك ارتباطهم بالمهام',
    icon: Icons.badge_outlined,
  ),
  categories(
    arabicLabel: 'الأصناف / التصنيفات',
    subtitle: 'جميع التصنيفات مع فك ارتباطها بالمهام',
    icon: Icons.category_outlined,
  ),
  projects(
    arabicLabel: 'المشاريع',
    subtitle: 'جميع المشاريع مع فك ارتباطها بالمهام',
    icon: Icons.layers_outlined,
  ),
  organizations(
    arabicLabel: 'المؤسسات (تصفير شامل)',
    subtitle: 'يمسح المؤسسات وكافة الجداول ويعيد التطبيق للبداية',
    icon: Icons.business_outlined,
  );

  const FactoryResetTable({
    required this.arabicLabel,
    required this.subtitle,
    required this.icon,
  });

  final String arabicLabel;
  final String subtitle;
  final IconData icon;
}

/// خدمة تصفير الجداول المختارة ذرياً مع احترام قيود المفاتيح الأجنبية وإلغاء الإشعارات.
class FactoryResetService {
  const FactoryResetService(this._db, this._gateway, this._imageStore);

  final AppDatabase _db;
  final NotificationGateway _gateway;
  final ImageStore _imageStore;

  Future<Result<bool>> wipeTables(Set<FactoryResetTable> selected) async {
    if (selected.isEmpty) {
      return Failure(
        AppFailure.validation('يرجى تحديد جدول واحد على الأقل للتصفير.'),
      );
    }

    final fullReset = selected.contains(FactoryResetTable.organizations);
    final wipeTasks = fullReset || selected.contains(FactoryResetTable.tasks);
    final wipeReminders =
        fullReset ||
        wipeTasks ||
        selected.contains(FactoryResetTable.reminders);
    final wipeProjects =
        fullReset || selected.contains(FactoryResetTable.projects);
    final wipeCategories =
        fullReset || selected.contains(FactoryResetTable.categories);
    final wipeEmployees =
        fullReset || selected.contains(FactoryResetTable.employees);
    final wipeBeneficiaries =
        fullReset || selected.contains(FactoryResetTable.beneficiaries);

    final notificationIdsToCancel = <int>[];
    final attachmentPathsToDelete = <String>[];

    try {
      await _db.transaction<void>((txn) async {
        if (wipeReminders) {
          final remRows = await txn.query(
            'reminders',
            columns: ['notification_id'],
          );
          for (final r in remRows) {
            final nid = r['notification_id'] as int?;
            if (nid != null) notificationIdsToCancel.add(nid);
          }
          await txn.delete('notification_outbox');
          await txn.delete('reminder_logs');
          await txn.delete('reminders');
        }

        if (wipeTasks) {
          final attRows = await txn.query(
            'task_attachments',
            columns: ['relative_path'],
          );
          for (final r in attRows) {
            final path = r['relative_path'] as String?;
            if (path != null) attachmentPathsToDelete.add(path);
          }
          await txn.delete('task_audit_logs');
          await txn.delete('task_status_history');
          await txn.delete('task_attachments');
          await txn.delete('task_employees');
          await txn.delete('task_beneficiaries');
          await txn.delete('tasks');
          await txn.delete('recurrence_rules');
        }

        if (wipeProjects) {
          if (!wipeTasks) {
            await txn.rawUpdate(
              'UPDATE tasks SET project_id = NULL WHERE project_id IS NOT NULL',
            );
          }
          await txn.delete('projects');
        }

        if (wipeCategories) {
          if (!wipeTasks) {
            await txn.rawUpdate(
              'UPDATE tasks SET category_id = NULL WHERE category_id IS NOT NULL',
            );
          }
          await txn.delete('categories');
        }

        if (wipeEmployees) {
          if (!wipeTasks) {
            await txn.delete('task_employees');
          }
          await txn.delete('employees');
        }

        if (wipeBeneficiaries) {
          if (!wipeProjects) {
            await txn.rawUpdate(
              'UPDATE projects SET beneficiary_id = NULL WHERE beneficiary_id IS NOT NULL',
            );
          }
          if (!wipeTasks) {
            await txn.delete('task_beneficiaries');
          }
          await txn.delete('beneficiaries');
        }

        if (fullReset) {
          await txn.delete('organizations');
          await txn.delete(
            'app_settings',
            where: 'key IN (?, ?)',
            whereArgs: [
              AppSettingKeys.onboardingCompleted,
              AppSettingKeys.currentOrganizationId,
            ],
          );
        }
      });

      // إلغاء الإشعارات المجدولة على النظام بعد نجاح الحذف
      if (wipeReminders) {
        try {
          final pendingNative = await _gateway.listPendingNotificationIds();
          final allIds = {...notificationIdsToCancel, ...pendingNative};
          for (final nid in allIds) {
            await _gateway.cancel(nid);
          }
        } catch (_) {}
      }

      // حذف ملفات الصور المرفقة من التخزين المحلي
      for (final relPath in attachmentPathsToDelete) {
        try {
          final file = await _imageStore.resolveFile(relPath);
          if (file.existsSync()) {
            await file.delete();
          }
        } catch (_) {}
      }

      return Success(fullReset);
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }
}

final factoryResetServiceProvider = Provider<FactoryResetService>((ref) {
  return FactoryResetService(
    ref.watch(appDatabaseProvider),
    ref.watch(notificationGatewayProvider),
    ref.watch(imageStoreProvider),
  );
});
