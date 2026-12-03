import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/features/organizations/domain/entities/organization.dart';

/// عقد مستودع المؤسسات وإدارة سياق المؤسسة الفعالة.
abstract class OrganizationRepository {
  Future<Result<List<Organization>>> listAll({bool activeOnly = false});

  Future<Result<Organization?>> getById(int id);

  Future<Result<Organization>> create({
    required String name,
    String? description,
  });

  Future<Result<Organization>> update({
    required int id,
    required String name,
    String? description,
  });

  /// إيقاف أو إعادة تفعيل مؤسسة؛ يمنع إيقاف آخر مؤسسة فعالة.
  Future<Result<Organization>> setActive({
    required int id,
    required bool isActive,
  });

  Future<Result<int?>> getCurrentOrganizationId();

  Future<Result<void>> setCurrentOrganizationId(int id);
}
