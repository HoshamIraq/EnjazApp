import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/core/utils/arabic_normalizer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

/// أنواع البيانات المرجعية المرتبطة بالمؤسسة (04_ERD_DATABASE).
enum ReferenceType {
  beneficiary(
    tableName: 'beneficiaries',
    singularLabel: 'جهة',
    pluralLabel: 'الجهات',
    supportsDescription: false,
  ),
  employee(
    tableName: 'employees',
    singularLabel: 'فرد من الكادر',
    pluralLabel: 'الكادر',
    supportsDescription: false,
  ),
  category(
    tableName: 'categories',
    singularLabel: 'تصنيف',
    pluralLabel: 'التصنيفات',
    supportsDescription: false,
  ),
  project(
    tableName: 'projects',
    singularLabel: 'مشروع',
    pluralLabel: 'المشاريع',
    supportsDescription: true,
  );

  const ReferenceType({
    required this.tableName,
    required this.singularLabel,
    required this.pluralLabel,
    required this.supportsDescription,
  });

  final String tableName;
  final String singularLabel;
  final String pluralLabel;
  final bool supportsDescription;
}

@immutable
class ReferenceItem {
  const ReferenceItem({
    required this.id,
    required this.organizationId,
    required this.name,
    this.description,
    this.beneficiaryId,
    this.beneficiaryName,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final int organizationId;
  final String name;
  final String? description;
  final int? beneficiaryId;
  final String? beneficiaryName;
  final bool isActive;
  final String createdAt;
  final String updatedAt;
}

abstract class ReferenceRepository {
  Future<Result<List<ReferenceItem>>> list({
    required ReferenceType type,
    required int organizationId,
    bool? isActive,
    String? searchQuery,
  });

  Future<Result<List<ReferenceItem>>> listByIds({
    required ReferenceType type,
    required List<int> ids,
  });

  Future<Result<ReferenceItem>> create({
    required ReferenceType type,
    required int organizationId,
    required String name,
    String? description,
    int? beneficiaryId,
  });

  Future<Result<ReferenceItem>> update({
    required ReferenceType type,
    required int id,
    required int organizationId,
    required String name,
    String? description,
    int? beneficiaryId,
  });

  Future<Result<ReferenceItem>> setActive({
    required ReferenceType type,
    required int id,
    required int organizationId,
    required bool isActive,
  });
}

class SqliteReferenceRepository implements ReferenceRepository {
  const SqliteReferenceRepository(this._db, this._clock);

  final AppDatabase _db;
  final AppClock _clock;

  static ReferenceItem _fromRow(Map<String, Object?> row) {
    return ReferenceItem(
      id: row['id']! as int,
      organizationId: row['organization_id']! as int,
      name: row['name']! as String,
      description: row['description'] as String?,
      beneficiaryId: row['beneficiary_id'] as int?,
      beneficiaryName: row['beneficiary_name'] as String?,
      isActive: (row['is_active']! as int) == 1,
      createdAt: row['created_at']! as String,
      updatedAt: row['updated_at']! as String,
    );
  }

  String? _validateName(ReferenceType type, String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'يرجى إدخال اسم ${type.singularLabel}.';
    }
    if (trimmed.length > 120) {
      return 'الاسم يجب ألا يتجاوز 120 حرفاً.';
    }
    return null;
  }

  @override
  Future<Result<List<ReferenceItem>>> list({
    required ReferenceType type,
    required int organizationId,
    bool? isActive,
    String? searchQuery,
  }) async {
    try {
      final whereParts = <String>['organization_id = ?'];
      final args = <Object?>[organizationId];

      if (isActive != null) {
        whereParts.add('is_active = ?');
        args.add(isActive ? 1 : 0);
      }
      final normalizedQuery = searchQuery == null
          ? ''
          : ArabicNormalizer.normalize(searchQuery);
      if (normalizedQuery.isNotEmpty) {
        whereParts.add('normalized_name LIKE ?');
        args.add('%$normalizedQuery%');
      }

      if (type == ReferenceType.project) {
        final projectWhere = <String>['p.organization_id = ?'];
        final projectArgs = <Object?>[organizationId];
        if (isActive != null) {
          projectWhere.add('p.is_active = ?');
          projectArgs.add(isActive ? 1 : 0);
        }
        if (normalizedQuery.isNotEmpty) {
          projectWhere.add('p.normalized_name LIKE ?');
          projectArgs.add('%$normalizedQuery%');
        }
        final rows = await _db.raw.rawQuery('''
          SELECT p.*, b.name AS beneficiary_name
          FROM projects p
          LEFT JOIN beneficiaries b ON b.id = p.beneficiary_id
          WHERE ${projectWhere.join(' AND ')}
          ORDER BY p.is_active DESC, p.name COLLATE NOCASE ASC
          ''', projectArgs);
        return Success(rows.map(_fromRow).toList());
      }

      final rows = await _db.raw.query(
        type.tableName,
        where: whereParts.join(' AND '),
        whereArgs: args,
        orderBy: 'is_active DESC, name COLLATE NOCASE ASC',
      );
      return Success(rows.map(_fromRow).toList());
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<List<ReferenceItem>>> listByIds({
    required ReferenceType type,
    required List<int> ids,
  }) async {
    if (ids.isEmpty) return const Success([]);
    try {
      final placeholders = List.filled(ids.length, '?').join(',');
      final rows = await _db.raw.query(
        type.tableName,
        where: 'id IN ($placeholders)',
        whereArgs: ids,
      );
      return Success(rows.map(_fromRow).toList());
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<ReferenceItem>> create({
    required ReferenceType type,
    required int organizationId,
    required String name,
    String? description,
    int? beneficiaryId,
  }) async {
    final error = _validateName(type, name);
    if (error != null) return Failure(AppFailure.validation(error));

    final trimmed = name.trim();
    final normalized = ArabicNormalizer.normalize(trimmed);
    final now = _clock.nowUtcIso();
    final values = <String, Object?>{
      'organization_id': organizationId,
      'name': trimmed,
      'normalized_name': normalized,
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    };
    if (type.supportsDescription) {
      values['description'] = description?.trim().isEmpty ?? true
          ? null
          : description!.trim();
    }
    if (type == ReferenceType.project) {
      values['beneficiary_id'] = beneficiaryId;
    }

    try {
      final id = await _db.raw.insert(type.tableName, values);
      if (type == ReferenceType.project) {
        final rows = await _db.raw.rawQuery(
          '''
          SELECT p.*, b.name AS beneficiary_name
          FROM projects p
          LEFT JOIN beneficiaries b ON b.id = p.beneficiary_id
          WHERE p.id = ?
          LIMIT 1
          ''',
          [id],
        );
        return Success(_fromRow(rows.first));
      }
      return Success(
        ReferenceItem(
          id: id,
          organizationId: organizationId,
          name: trimmed,
          description: values['description'] as String?,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
      );
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<ReferenceItem>> update({
    required ReferenceType type,
    required int id,
    required int organizationId,
    required String name,
    String? description,
    int? beneficiaryId,
  }) async {
    final error = _validateName(type, name);
    if (error != null) return Failure(AppFailure.validation(error));

    final trimmed = name.trim();
    final normalized = ArabicNormalizer.normalize(trimmed);
    final now = _clock.nowUtcIso();
    final values = <String, Object?>{
      'name': trimmed,
      'normalized_name': normalized,
      'updated_at': now,
    };
    if (type.supportsDescription) {
      values['description'] = description?.trim().isEmpty ?? true
          ? null
          : description!.trim();
    }
    if (type == ReferenceType.project) {
      values['beneficiary_id'] = beneficiaryId;
    }

    try {
      final count = await _db.raw.update(
        type.tableName,
        values,
        where: 'id = ? AND organization_id = ?',
        whereArgs: [id, organizationId],
      );
      if (count == 0) {
        return Failure(
          AppFailure.notFound('السجل غير موجود في المؤسسة الحالية.'),
        );
      }
      if (type == ReferenceType.project) {
        final rows = await _db.raw.rawQuery(
          '''
          SELECT p.*, b.name AS beneficiary_name
          FROM projects p
          LEFT JOIN beneficiaries b ON b.id = p.beneficiary_id
          WHERE p.id = ?
          LIMIT 1
          ''',
          [id],
        );
        return Success(_fromRow(rows.first));
      }
      final rows = await _db.raw.query(
        type.tableName,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      return Success(_fromRow(rows.first));
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }

  @override
  Future<Result<ReferenceItem>> setActive({
    required ReferenceType type,
    required int id,
    required int organizationId,
    required bool isActive,
  }) async {
    final now = _clock.nowUtcIso();
    try {
      final count = await _db.raw.update(
        type.tableName,
        {'is_active': isActive ? 1 : 0, 'updated_at': now},
        where: 'id = ? AND organization_id = ?',
        whereArgs: [id, organizationId],
      );
      if (count == 0) {
        return Failure(
          AppFailure.notFound('السجل غير موجود في المؤسسة الحالية.'),
        );
      }
      final rows = await _db.raw.query(
        type.tableName,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      return Success(_fromRow(rows.first));
    } on DatabaseException catch (e) {
      return Failure(AppFailure.fromDatabaseException(e));
    }
  }
}

final referenceRepositoryProvider = Provider<ReferenceRepository>((ref) {
  return SqliteReferenceRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(appClockProvider),
  );
});
