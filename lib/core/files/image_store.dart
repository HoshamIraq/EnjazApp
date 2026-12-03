import 'dart:io';

import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// خدمة تخزين الصور المرفقة (صورة واحدة فقط لكل مهمة داخل مجلد التطبيق الخاص — R13 / Q06).
class ImageStore {
  ImageStore(this._db, this._clock, {Directory? rootDirectoryOverride})
    : _rootOverride = rootDirectoryOverride;

  final AppDatabase _db;
  final AppClock _clock;
  final Directory? _rootOverride;

  static const String _folderName = 'attachments';

  Future<Directory> _rootDir() async {
    if (_rootOverride != null) return _rootOverride;
    return getApplicationDocumentsDirectory();
  }

  Future<Directory> _attachmentsDir() async {
    final root = await _rootDir();
    final dir = Directory(p.join(root.path, _folderName));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> resolveFile(String relativePath) async {
    final root = await _rootDir();
    return File(p.join(root.path, relativePath));
  }

  /// إرفاق أو استبدال صورة مهمة واحدة بعملية آمنة: نسخ أولاً ثم commit ثم تنظيف القديم.
  Future<Result<TaskAttachmentInfo>> attachOrReplace({
    required int taskId,
    required String sourcePath,
    String mimeType = 'image/jpeg',
  }) async {
    final sourceFile = File(sourcePath);
    if (!sourceFile.existsSync()) {
      return Failure(AppFailure.notFound('تعذر العثور على ملف الصورة المحدد.'));
    }

    File? stagedFile;
    try {
      final dir = await _attachmentsDir();
      final ext = p.extension(sourcePath).isEmpty
          ? '.jpg'
          : p.extension(sourcePath);
      final fileName =
          'task_${taskId}_${_clock.nowUtc().microsecondsSinceEpoch}$ext';
      final relativePath = p.join(_folderName, fileName);
      stagedFile = File(p.join(dir.path, fileName));

      await sourceFile.copy(stagedFile.path);
      final bytes = await stagedFile.length();
      final nowUtc = _clock.nowUtcIso();

      String? oldRelativePath;
      await _db.transaction((txn) async {
        final existing = await txn.query(
          'task_attachments',
          columns: ['relative_path'],
          where: 'task_id = ?',
          whereArgs: [taskId],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          oldRelativePath = existing.first['relative_path'] as String?;
        }

        await txn.insert('task_attachments', {
          'task_id': taskId,
          'relative_path': relativePath,
          'mime_type': mimeType,
          'bytes': bytes,
          'created_at': nowUtc,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      });

      // حذف الملف القديم بعد نجاح الحفظ في SQLite فقط (Q06)
      if (oldRelativePath != null && oldRelativePath != relativePath) {
        final oldFile = await resolveFile(oldRelativePath!);
        if (oldFile.existsSync()) {
          await oldFile.delete();
        }
      }

      return Success(
        TaskAttachmentInfo(
          taskId: taskId,
          relativePath: relativePath,
          mimeType: mimeType,
          bytes: bytes,
          createdAt: nowUtc,
        ),
      );
    } on FileSystemException {
      await _safeDelete(stagedFile);
      return Failure(
        AppFailure.storage(
          'تعذر حفظ الصورة؛ يرجى التحقق من مساحة التخزين المتاحة.',
        ),
      );
    } on DatabaseException catch (e) {
      await _safeDelete(stagedFile);
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  Future<Result<void>> removeAttachment(int taskId) async {
    try {
      String? oldRelativePath;
      await _db.transaction((txn) async {
        final existing = await txn.query(
          'task_attachments',
          columns: ['relative_path'],
          where: 'task_id = ?',
          whereArgs: [taskId],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          oldRelativePath = existing.first['relative_path'] as String?;
        }
        await txn.delete(
          'task_attachments',
          where: 'task_id = ?',
          whereArgs: [taskId],
        );
      });

      if (oldRelativePath != null) {
        await _safeDelete(await resolveFile(oldRelativePath!));
      }
      return const Success(null);
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  /// تنظيف الملفات اليتيمة غير المرتبطة بأي سجل في task_attachments (T33).
  Future<int> cleanupOrphans() async {
    final dir = await _attachmentsDir();
    final rows = await _db.raw.query(
      'task_attachments',
      columns: ['relative_path'],
    );
    final referenced = rows
        .map((r) => p.basename(r['relative_path']! as String))
        .toSet();

    var deleted = 0;
    for (final entity in dir.listSync()) {
      if (entity is File && !referenced.contains(p.basename(entity.path))) {
        await _safeDelete(entity);
        deleted++;
      }
    }
    return deleted;
  }

  Future<void> _safeDelete(File? file) async {
    if (file == null) return;
    try {
      if (file.existsSync()) {
        await file.delete();
      }
    } catch (_) {
      // تجاهل أخطاء التنظيف غير الحرجة
    }
  }
}

final imageStoreProvider = Provider<ImageStore>((ref) {
  return ImageStore(
    ref.watch(appDatabaseProvider),
    ref.watch(appClockProvider),
  );
});
