import 'dart:io';

import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/database/reference_repository.dart';
import 'package:enjaz_app/core/files/image_store.dart';
import 'package:enjaz_app/features/organizations/data/repositories/sqlite_organization_repository.dart';
import 'package:enjaz_app/features/tasks/data/repositories/sqlite_task_repository.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  test(
    'Q06: attach and replace photo keeps single file and cleans up old file',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('enjaz_img_');
      addTearDown(() async => tempDir.delete(recursive: true));

      final db = await AppDatabase.openInMemory(
        factory: databaseFactoryFfiNoIsolate,
      );
      addTearDown(db.close);

      final clock = FakeAppClock(utc: DateTime.utc(2026, 12, 3, 10, 0));
      final orgRepo = SqliteOrganizationRepository(
        db,
        clock,
        AppSettingsDao(db, clock),
      );
      final refRepo = SqliteReferenceRepository(db, clock);
      final taskRepo = SqliteTaskRepository(db, clock);
      final store = ImageStore(db, clock, rootDirectoryOverride: tempDir);

      final orgId = (await orgRepo.create(name: 'مؤسسة الصور')).dataOrNull!.id;
      final benId = (await refRepo.create(
        type: ReferenceType.beneficiary,
        organizationId: orgId,
        name: 'جهة الاختبار',
      )).dataOrNull!.id;
      final task = (await taskRepo.createAchievement(
        CreateAchievementInput(
          organizationId: orgId,
          description: 'إنجاز بصورة',
          taskDate: '2026-12-03',
          beneficiaryIds: [benId],
        ),
      )).dataOrNull!;

      final src1 = File(p.join(tempDir.path, 'orig1.jpg'))
        ..writeAsBytesSync([1, 2, 3, 4]);
      final src2 = File(p.join(tempDir.path, 'orig2.jpg'))
        ..writeAsBytesSync([5, 6, 7, 8, 9]);

      final first = (await store.attachOrReplace(
        taskId: task.id,
        sourcePath: src1.path,
      )).dataOrNull!;
      final firstFile = await store.resolveFile(first.relativePath);
      expect(firstFile.existsSync(), isTrue);

      clock.advance(const Duration(seconds: 1));
      final second = (await store.attachOrReplace(
        taskId: task.id,
        sourcePath: src2.path,
      )).dataOrNull!;
      final secondFile = await store.resolveFile(second.relativePath);
      expect(secondFile.existsSync(), isTrue);
      expect(firstFile.existsSync(), isFalse); // old file cleaned up!
      expect(src1.existsSync(), isTrue); // user's original untouched!

      final rows = await db.raw.query('task_attachments');
      expect(rows.length, 1);

      // Create an orphan file and verify cleanupOrphans removes it
      final orphan = File(p.join(tempDir.path, 'attachments', 'orphan.jpg'))
        ..writeAsBytesSync([0]);
      expect(await store.cleanupOrphans(), 1);
      expect(orphan.existsSync(), isFalse);
      expect(secondFile.existsSync(), isTrue);
    },
  );
}
