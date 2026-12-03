import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/core/utils/arabic_normalizer.dart';
import 'package:enjaz_app/features/organizations/domain/entities/organization.dart';
import 'package:enjaz_app/features/organizations/domain/repositories/organization_repository.dart';
import 'package:sqflite/sqflite.dart';

class SqliteOrganizationRepository implements OrganizationRepository {
  const SqliteOrganizationRepository(this._db, this._clock, this._settings);

  final AppDatabase _db;
  final AppClock _clock;
  final AppSettingsDao _settings;

  static Organization _fromRow(Map<String, Object?> row) {
    return Organization(
      id: row['id']! as int,
      name: row['name']! as String,
      description: row['description'] as String?,
      isActive: (row['is_active']! as int) == 1,
      createdAt: row['created_at']! as String,
      updatedAt: row['updated_at']! as String,
      taskCount: (row['task_count'] as int?) ?? 0,
    );
  }

  String? _validateName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'يرجى إدخال اسم المؤسسة.';
    }
    if (trimmed.length > 120) {
      return 'اسم المؤسسة يجب ألا يتجاوز 120 حرفاً.';
    }
    return null;
  }

  @override
  Future<Result<List<Organization>>> listAll({bool activeOnly = false}) async {
    try {
      final whereClause = activeOnly ? 'WHERE o.is_active = 1' : '';
      final rows = await _db.raw.rawQuery('''
        SELECT o.*, COUNT(t.id) AS task_count
        FROM organizations o
        LEFT JOIN tasks t ON t.organization_id = o.id
        $whereClause
        GROUP BY o.id
        ORDER BY o.is_active DESC, o.id ASC
      ''');
      return Success(rows.map(_fromRow).toList());
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<Organization?>> getById(int id) async {
    try {
      final rows = await _db.raw.rawQuery(
        '''
        SELECT o.*, COUNT(t.id) AS task_count
        FROM organizations o
        LEFT JOIN tasks t ON t.organization_id = o.id
        WHERE o.id = ?
        GROUP BY o.id
        LIMIT 1
        ''',
        [id],
      );
      if (rows.isEmpty) return const Success(null);
      return Success(_fromRow(rows.first));
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<Organization>> create({
    required String name,
    String? description,
  }) async {
    final error = _validateName(name);
    if (error != null) return Failure(AppFailure.validation(error));

    final trimmedName = name.trim();
    final trimmedDesc = description?.trim().isEmpty ?? true
        ? null
        : description!.trim();
    final normalized = ArabicNormalizer.normalize(trimmedName);
    final now = _clock.nowUtcIso();

    try {
      final org = await _db.transaction((txn) async {
        final id = await txn.insert('organizations', {
          'name': trimmedName,
          'normalized_name': normalized,
          'description': trimmedDesc,
          'is_active': 1,
          'created_at': now,
          'updated_at': now,
        });

        final currentId = await _settings.getInt(
          AppSettingKeys.currentOrganizationId,
          executor: txn,
        );
        if (currentId == null) {
          await _settings.setValue(
            AppSettingKeys.currentOrganizationId,
            id,
            executor: txn,
          );
        }

        return Organization(
          id: id,
          name: trimmedName,
          description: trimmedDesc,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        );
      });
      return Success(org);
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<Organization>> update({
    required int id,
    required String name,
    String? description,
  }) async {
    final error = _validateName(name);
    if (error != null) return Failure(AppFailure.validation(error));

    final trimmedName = name.trim();
    final trimmedDesc = description?.trim().isEmpty ?? true
        ? null
        : description!.trim();
    final normalized = ArabicNormalizer.normalize(trimmedName);
    final now = _clock.nowUtcIso();

    try {
      final count = await _db.raw.update(
        'organizations',
        {
          'name': trimmedName,
          'normalized_name': normalized,
          'description': trimmedDesc,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      if (count == 0) {
        return Failure(AppFailure.notFound('المؤسسة غير موجودة.'));
      }
      final updated = await getById(id);
      return updated.when(
        success: (org) => org == null
            ? Failure(AppFailure.notFound('المؤسسة غير موجودة.'))
            : Success(org),
        failure: Failure.new,
      );
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<Organization>> setActive({
    required int id,
    required bool isActive,
  }) async {
    final now = _clock.nowUtcIso();
    try {
      final result = await _db.transaction<Result<Organization>>((txn) async {
        final targetRows = await txn.query(
          'organizations',
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (targetRows.isEmpty) {
          return Failure(AppFailure.notFound('المؤسسة غير موجودة.'));
        }

        if (!isActive) {
          final activeOthers = await txn.query(
            'organizations',
            columns: ['id'],
            where: 'is_active = 1 AND id != ?',
            whereArgs: [id],
            orderBy: 'id ASC',
          );
          if (activeOthers.isEmpty) {
            return Failure(
              AppFailure.validation(
                'لا يمكن إيقاف آخر مؤسسة فعالة؛ يجب بقاء مؤسسة فعالة واحدة على الأقل.',
              ),
            );
          }

          final currentId = await _settings.getInt(
            AppSettingKeys.currentOrganizationId,
            executor: txn,
          );
          if (currentId == id) {
            final fallbackId = activeOthers.first['id']! as int;
            await _settings.setValue(
              AppSettingKeys.currentOrganizationId,
              fallbackId,
              executor: txn,
            );
          }
        }

        await txn.update(
          'organizations',
          {'is_active': isActive ? 1 : 0, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [id],
        );

        final updatedRows = await txn.rawQuery(
          '''
          SELECT o.*, COUNT(t.id) AS task_count
          FROM organizations o
          LEFT JOIN tasks t ON t.organization_id = o.id
          WHERE o.id = ?
          GROUP BY o.id
          LIMIT 1
          ''',
          [id],
        );
        return Success(_fromRow(updatedRows.first));
      });
      return result;
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<int?>> getCurrentOrganizationId() async {
    try {
      final stored = await _settings.getInt(
        AppSettingKeys.currentOrganizationId,
      );
      if (stored != null) {
        final rows = await _db.raw.query(
          'organizations',
          columns: ['id'],
          where: 'id = ? AND is_active = 1',
          whereArgs: [stored],
          limit: 1,
        );
        if (rows.isNotEmpty) return Success(stored);
      }

      // Fallback إلى أول مؤسسة فعالة إن وجدت
      final firstActive = await _db.raw.query(
        'organizations',
        columns: ['id'],
        where: 'is_active = 1',
        orderBy: 'id ASC',
        limit: 1,
      );
      if (firstActive.isEmpty) return const Success(null);
      final fallbackId = firstActive.first['id']! as int;
      await _settings.setValue(
        AppSettingKeys.currentOrganizationId,
        fallbackId,
      );
      return Success(fallbackId);
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<void>> setCurrentOrganizationId(int id) async {
    try {
      final rows = await _db.raw.query(
        'organizations',
        columns: ['id', 'is_active'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) {
        return Failure(AppFailure.notFound('المؤسسة غير موجودة.'));
      }
      if ((rows.first['is_active']! as int) != 1) {
        return Failure(
          AppFailure.validation('لا يمكن تعيين مؤسسة موقوفة كسياق عمل حالي.'),
        );
      }
      await _settings.setValue(AppSettingKeys.currentOrganizationId, id);
      return const Success(null);
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }
}
