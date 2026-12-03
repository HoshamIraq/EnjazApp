import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/features/organizations/data/repositories/sqlite_organization_repository.dart';
import 'package:enjaz_app/features/organizations/domain/entities/organization.dart';
import 'package:enjaz_app/features/organizations/domain/repositories/organization_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final organizationRepositoryProvider = Provider<OrganizationRepository>((ref) {
  return SqliteOrganizationRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(appClockProvider),
    ref.watch(appSettingsDaoProvider),
  );
});

/// حالة وجود مسودة غير محفوظة في شاشة مفتوحة لتنبيه المستخدم عند تبديل المؤسسة (Q28).
final hasUnsavedDraftProvider = StateProvider<bool>((ref) => false);

/// حالة سياق المؤسسات والمؤسسة الحالية الفعالة.
class OrganizationContextState {
  const OrganizationContextState({
    required this.organizations,
    required this.currentOrganizationId,
    required this.onboardingCompleted,
  });

  final List<Organization> organizations;
  final int? currentOrganizationId;
  final bool onboardingCompleted;

  List<Organization> get activeOrganizations =>
      organizations.where((o) => o.isActive).toList();

  Organization? get currentOrganization {
    if (currentOrganizationId == null) return null;
    for (final org in organizations) {
      if (org.id == currentOrganizationId) return org;
    }
    return null;
  }

  bool get needsOnboarding =>
      !onboardingCompleted || currentOrganization == null;
}

class OrganizationContextNotifier
    extends AsyncNotifier<OrganizationContextState> {
  @override
  Future<OrganizationContextState> build() async {
    return _load();
  }

  Future<OrganizationContextState> _load() async {
    final repo = ref.read(organizationRepositoryProvider);
    final settings = ref.read(appSettingsDaoProvider);

    final listRes = await repo.listAll();
    final orgs = listRes.when(success: (data) => data, failure: (f) => throw f);

    final curRes = await repo.getCurrentOrganizationId();
    final currentId = curRes.when(success: (id) => id, failure: (f) => throw f);

    final onboarded =
        (await settings.getBool(AppSettingKeys.onboardingCompleted)) ?? false;

    return OrganizationContextState(
      organizations: orgs,
      currentOrganizationId: currentId,
      onboardingCompleted: onboarded,
    );
  }

  Future<void> refresh() async {
    state = AsyncData(await _load());
  }

  Future<Result<Organization>> createOrganization({
    required String name,
    String? description,
    bool switchToNew = false,
  }) async {
    final repo = ref.read(organizationRepositoryProvider);
    final res = await repo.create(name: name, description: description);
    if (res is Success<Organization>) {
      if (switchToNew) {
        await repo.setCurrentOrganizationId(res.data.id);
      }
      await refresh();
    }
    return res;
  }

  Future<Result<Organization>> updateOrganization({
    required int id,
    required String name,
    String? description,
  }) async {
    final repo = ref.read(organizationRepositoryProvider);
    final res = await repo.update(id: id, name: name, description: description);
    if (res.isSuccess) {
      await refresh();
    }
    return res;
  }

  Future<Result<Organization>> setOrganizationActive({
    required int id,
    required bool isActive,
  }) async {
    final repo = ref.read(organizationRepositoryProvider);
    final res = await repo.setActive(id: id, isActive: isActive);
    if (res.isSuccess) {
      await refresh();
    }
    return res;
  }

  Future<Result<void>> switchOrganization(int id) async {
    final repo = ref.read(organizationRepositoryProvider);
    final res = await repo.setCurrentOrganizationId(id);
    if (res.isSuccess) {
      ref.read(hasUnsavedDraftProvider.notifier).state = false;
      await refresh();
    }
    return res;
  }

  Future<void> completeOnboarding() async {
    final settings = ref.read(appSettingsDaoProvider);
    await settings.setValue(AppSettingKeys.onboardingCompleted, true);
    await refresh();
  }
}

final organizationContextProvider =
    AsyncNotifierProvider<
      OrganizationContextNotifier,
      OrganizationContextState
    >(OrganizationContextNotifier.new);

/// مزود مختصر لمعرف المؤسسة الحالية (يرتبط به كل مزودات البيانات المرجعية والمهام).
final currentOrganizationIdProvider = Provider<int?>((ref) {
  return ref
      .watch(organizationContextProvider)
      .valueOrNull
      ?.currentOrganizationId;
});

final currentOrganizationProvider = Provider<Organization?>((ref) {
  return ref
      .watch(organizationContextProvider)
      .valueOrNull
      ?.currentOrganization;
});
