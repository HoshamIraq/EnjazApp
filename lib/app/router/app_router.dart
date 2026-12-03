import 'package:enjaz_app/app/router/app_routes.dart';
import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/database/reference_repository.dart';
import 'package:enjaz_app/core/widgets/component_catalog_page.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_shell.dart';
import 'package:enjaz_app/core/widgets/reference_management_page.dart';
import 'package:enjaz_app/features/calendar/presentation/pages/calendar_page.dart';
import 'package:enjaz_app/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:enjaz_app/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:enjaz_app/features/organizations/presentation/pages/organizations_page.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:enjaz_app/features/reminders/presentation/pages/reminders_page.dart';
import 'package:enjaz_app/features/reports/presentation/pages/reports_hub_page.dart';
import 'package:enjaz_app/features/settings/presentation/pages/settings_page.dart';
import 'package:enjaz_app/features/tasks/presentation/pages/cancelled_tasks_page.dart';
import 'package:enjaz_app/features/tasks/presentation/pages/tasks_list_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// مزود التوجيه المركزي عبر go_router مع إعادة التوجيه التلقائي للتهيئة الأولى (FR01/Q01).
final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ValueNotifier<int>(0);
  ref.listen(organizationContextProvider, (_, _) {
    refreshNotifier.value++;
  });
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: AppRoutes.dashboard,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final orgState = ref.read(organizationContextProvider);
      if (orgState.isLoading) return null;
      final needsOnboarding = orgState.valueOrNull?.needsOnboarding ?? true;
      final goingToOnboarding = state.matchedLocation == AppRoutes.onboarding;
      final goingToCatalog = state.matchedLocation == AppRoutes.catalog;

      if (goingToCatalog) return null;
      if (needsOnboarding && !goingToOnboarding) {
        return AppRoutes.onboarding;
      }
      if (!needsOnboarding && goingToOnboarding) {
        return AppRoutes.dashboard;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingPage(),
      ),
      GoRoute(
        path: AppRoutes.catalog,
        builder: (context, state) => const ComponentCatalogPage(),
      ),
      GoRoute(
        path: AppRoutes.organizations,
        builder: (context, state) => const OrganizationsPage(),
      ),
      GoRoute(
        path: AppRoutes.beneficiaries,
        builder: (context, state) =>
            const ReferenceManagementPage(type: ReferenceType.beneficiary),
      ),
      GoRoute(
        path: AppRoutes.employees,
        builder: (context, state) =>
            const ReferenceManagementPage(type: ReferenceType.employee),
      ),
      GoRoute(
        path: AppRoutes.categories,
        builder: (context, state) =>
            const ReferenceManagementPage(type: ReferenceType.category),
      ),
      GoRoute(
        path: AppRoutes.projects,
        builder: (context, state) =>
            const ReferenceManagementPage(type: ReferenceType.project),
      ),
      GoRoute(
        path: AppRoutes.cancelledTasks,
        builder: (context, state) => const CancelledTasksPage(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return EnjazNavigationShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                builder: (context, state) => const DashboardPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.tasks,
                builder: (context, state) => const TasksListPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.calendar,
                builder: (context, state) => const CalendarPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.reports,
                builder: (context, state) => const ReportsHubPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.more,
                builder: (context, state) => const _MoreHubPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _MoreHubPage extends ConsumerWidget {
  const _MoreHubPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.enjazColors;
    final org = ref.watch(currentOrganizationProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('المزيد')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
          children: [
            if (org != null) ...[
              AppCard(
                onTap: () => context.push(AppRoutes.organizations),
                child: Row(
                  children: [
                    Icon(Icons.business_rounded, color: colors.primary),
                    const SizedBox(width: EnjazSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'المؤسسة الحالية',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            org.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: colors.muted),
                  ],
                ),
              ),
              const SizedBox(height: EnjazSpacing.md),
            ],
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      Icons.apartment_rounded,
                      color: colors.primary,
                    ),
                    title: const Text('إدارة المؤسسات'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.organizations),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(
                      Icons.groups_rounded,
                      color: colors.secondary,
                    ),
                    title: const Text('الجهات'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.beneficiaries),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.badge_rounded, color: colors.success),
                    title: const Text('الكادر'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.employees),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.category_rounded, color: colors.accent),
                    title: const Text('التصنيفات'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.categories),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(
                      Icons.work_outline_rounded,
                      color: colors.warning,
                    ),
                    title: const Text('المشاريع'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.projects),
                  ),
                ],
              ),
            ),
            const SizedBox(height: EnjazSpacing.md),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      Icons.notifications_active_outlined,
                      color: colors.primary,
                    ),
                    title: const Text('التذكيرات'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const RemindersPage(),
                      ),
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.cancel_outlined, color: colors.danger),
                    title: const Text('المهام الملغاة'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.cancelledTasks),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.settings_outlined, color: colors.muted),
                    title: const Text('الإعدادات'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.settings),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
