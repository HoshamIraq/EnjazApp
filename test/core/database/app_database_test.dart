import 'dart:io';

import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/database_schema.dart';
import 'package:enjaz_app/core/utils/arabic_normalizer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late AppDatabase db;

  setUp(() async {
    db = await AppDatabase.openInMemory(factory: databaseFactoryFfi);
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> insertOrg(String name) {
    const now = '2026-12-03T10:00:00Z';
    return db.raw.insert('organizations', {
      'name': name,
      'normalized_name': ArabicNormalizer.normalize(name),
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<int> insertBeneficiary(int orgId, String name) {
    const now = '2026-12-03T10:00:00Z';
    return db.raw.insert('beneficiaries', {
      'organization_id': orgId,
      'name': name,
      'normalized_name': ArabicNormalizer.normalize(name),
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<int> insertTask(int orgId, {String status = 'pending'}) {
    const now = '2026-12-03T10:00:00Z';
    return db.raw.insert('tasks', {
      'organization_id': orgId,
      'description': 'إعداد التقرير الشهري',
      'normalized_description': ArabicNormalizer.normalize(
        'إعداد التقرير الشهري',
      ),
      'task_date': '2026-12-03',
      'status': status,
      'priority': 'normal',
      'progress': status == 'completed' ? 100 : null,
      'completion_date': status == 'completed' ? '2026-12-03' : null,
      'completed_at': status == 'completed' ? now : null,
      'created_at': now,
      'updated_at': now,
    });
  }

  test('PRAGMA foreign_keys is enabled and all 17 tables exist', () async {
    final fk = await db.raw.rawQuery('PRAGMA foreign_keys');
    expect(fk.first.values.first, 1);

    final tables = await db.raw.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
    );
    final names = tables.map((r) => r['name'] as String).toSet();
    expect(
      names,
      containsAll([
        'organizations',
        'beneficiaries',
        'employees',
        'categories',
        'projects',
        'recurrence_rules',
        'tasks',
        'task_beneficiaries',
        'task_employees',
        'task_attachments',
        'reminders',
        'reminder_logs',
        'task_status_history',
        'task_audit_logs',
        'app_settings',
        'daily_summary_settings',
        'notification_outbox',
      ]),
    );
  });

  test(
    'Q04: rejects linking beneficiary from another organization atomically',
    () async {
      final orgA = await insertOrg('مؤسسة أ');
      final orgB = await insertOrg('مؤسسة ب');
      final taskA = await insertTask(orgA);
      final benB = await insertBeneficiary(orgB, 'قسم المالية');

      await expectLater(
        db.raw.insert('task_beneficiaries', {
          'task_id': taskA,
          'beneficiary_id': benB,
        }),
        throwsA(
          isA<DatabaseException>().having(
            (e) => e.toString(),
            'message',
            contains('CROSS_ORG_BENEFICIARY'),
          ),
        ),
      );

      final rows = await db.raw.query('task_beneficiaries');
      expect(rows, isEmpty);
    },
  );

  test('rejects moving a task to another organization (R19)', () async {
    final orgA = await insertOrg('مؤسسة أ');
    final orgB = await insertOrg('مؤسسة ب');
    final taskA = await insertTask(orgA);

    await expectLater(
      db.raw.update(
        'tasks',
        {'organization_id': orgB},
        where: 'id = ?',
        whereArgs: [taskA],
      ),
      throwsA(
        isA<DatabaseException>().having(
          (e) => e.toString(),
          'message',
          contains('TASK_ORG_IMMUTABLE'),
        ),
      ),
    );
  });

  test(
    'enforces completed task CHECK constraint (progress=100 & dates)',
    () async {
      final orgId = await insertOrg('مؤسسة الاختبار');
      const now = '2026-12-03T10:00:00Z';

      await expectLater(
        db.raw.insert('tasks', {
          'organization_id': orgId,
          'description': 'مهمة ناقصة',
          'normalized_description': 'مهمه ناقصه',
          'task_date': '2026-12-03',
          'status': 'completed',
          'priority': 'normal',
          'progress': 50,
          'completion_date': '2026-12-03',
          'completed_at': now,
          'created_at': now,
          'updated_at': now,
        }),
        throwsA(isA<DatabaseException>()),
      );
    },
  );

  test(
    'enforces single photo per task via primary key on task_attachments',
    () async {
      final orgId = await insertOrg('مؤسسة الاختبار');
      final taskId = await insertTask(orgId);
      const now = '2026-12-03T10:00:00Z';

      await db.raw.insert('task_attachments', {
        'task_id': taskId,
        'relative_path': 'attachments/photo1.jpg',
        'mime_type': 'image/jpeg',
        'bytes': 1024,
        'created_at': now,
      });

      await expectLater(
        db.raw.insert('task_attachments', {
          'task_id': taskId,
          'relative_path': 'attachments/photo2.jpg',
          'mime_type': 'image/jpeg',
          'bytes': 2048,
          'created_at': now,
        }),
        throwsA(isA<DatabaseException>()),
      );
    },
  );

  test('ArabicNormalizer normalizes alef/ya/taa marbuta and diacritics', () {
    expect(
      ArabicNormalizer.normalize('إِدارةُ الأَعمالِ المُتقدّمة'),
      ArabicNormalizer.normalize('ادارة الاعمال المتقدمة'),
    );
    expect(
      ArabicNormalizer.normalize('مُستشفى  الأمل'),
      ArabicNormalizer.normalize('مستشفي الامل'),
    );
  });

  test('Q26: versioned schema upgrade preserves existing data', () async {
    final tempDir = await Directory.systemTemp.createTemp('enjaz_upgrade_');
    addTearDown(() async => tempDir.delete(recursive: true));
    final dbPath = p.join(tempDir.path, 'upgrade_test.db');

    final v1 = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: DatabaseSchema.currentVersion,
        singleInstance: false,
        onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
        onCreate: (d, _) async {
          for (final stmt in DatabaseSchema.createV1Statements) {
            await d.execute(stmt);
          }
        },
      ),
    );
    await v1.insert('organizations', {
      'name': 'مؤسسة محفوظة',
      'normalized_name': ArabicNormalizer.normalize('مؤسسة محفوظة'),
      'is_active': 1,
      'created_at': '2026-12-03T10:00:00Z',
      'updated_at': '2026-12-03T10:00:00Z',
    });
    await v1.close();

    var upgradeCalled = false;
    final v2 = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: DatabaseSchema.currentVersion + 1,
        singleInstance: false,
        onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
        onUpgrade: (d, oldV, newV) async {
          upgradeCalled =
              oldV == DatabaseSchema.currentVersion &&
              newV == DatabaseSchema.currentVersion + 1;
        },
      ),
    );
    addTearDown(v2.close);

    expect(upgradeCalled, isTrue);
    final orgs = await v2.query('organizations');
    expect(orgs.length, 1);
    expect(orgs.first['name'], 'مؤسسة محفوظة');
  });

  test('EXPLAIN QUERY PLAN uses index for organization task filtering', () async {
    final plan = await db.raw.rawQuery(
      'EXPLAIN QUERY PLAN SELECT id FROM tasks WHERE organization_id = ? AND task_date = ? AND status = ?',
      [1, '2026-12-03', 'pending'],
    );
    final detail = plan.map((r) => r['detail'].toString()).join(' ');
    expect(detail, contains('idx_tasks_org_date_status'));
  });
}
