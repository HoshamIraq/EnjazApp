import 'package:enjaz_app/app/router/app_routes.dart';
import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/core/widgets/enjaz_artwork.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:enjaz_app/features/organizations/presentation/widgets/organization_switcher_sheet.dart';
import 'package:enjaz_app/features/reminders/presentation/pages/reminders_page.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:enjaz_app/features/tasks/presentation/pages/task_detail_page.dart';
import 'package:enjaz_app/features/tasks/presentation/pages/task_form_page.dart';
import 'package:enjaz_app/features/tasks/presentation/pages/tasks_list_page.dart';
import 'package:enjaz_app/features/tasks/presentation/providers/task_providers.dart';
import 'package:enjaz_app/features/tasks/presentation/widgets/task_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class _DashboardSnapshot {
  const _DashboardSnapshot({
    required this.todayCompleted,
    required this.todayTasks,
    required this.overdueCount,
    required this.upcomingReminders,
    required this.totalActiveOrDone,
    required this.totalCompleted,
    required this.pinnedTasks,
    required this.recentTasks,
  });

  final int todayCompleted;
  final int todayTasks;
  final int overdueCount;
  final int upcomingReminders;
  final int totalActiveOrDone;
  final int totalCompleted;
  final List<TaskItem> pinnedTasks;
  final List<TaskItem> recentTasks;

  int get completionPercent => totalActiveOrDone == 0
      ? 0
      : ((totalCompleted / totalActiveOrDone) * 100).round();
}

/// شاشة 02 — لوحة الرئيسية بتصميم عصري مطابق للمرجع البصري وببيانات SQLite حقيقية (T21).
class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  _DashboardSnapshot? _snapshot;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final orgId = ref.read(currentOrganizationIdProvider);
    if (orgId == null) {
      setState(() => _loading = false);
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final db = ref.read(appDatabaseProvider);
      final today = ref.read(appClockProvider).todayLocalDate();
      final taskRepo = ref.read(taskRepositoryProvider);

      final kpiRows = await db.raw.rawQuery(
        '''
        SELECT
          SUM(CASE WHEN status = 'completed' AND completion_date = ? THEN 1 ELSE 0 END) AS today_completed,
          SUM(CASE WHEN task_date = ? AND status != 'cancelled' THEN 1 ELSE 0 END) AS today_tasks,
          SUM(CASE WHEN task_date < ? AND status IN ('pending', 'in_progress') THEN 1 ELSE 0 END) AS overdue_count,
          SUM(CASE WHEN status != 'cancelled' THEN 1 ELSE 0 END) AS total_non_cancelled,
          SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END) AS total_completed
        FROM tasks
        WHERE organization_id = ?
        ''',
        [today, today, today, orgId],
      );

      final remRows = await db.raw.rawQuery(
        '''
        SELECT COUNT(*) AS cnt
        FROM reminders r
        INNER JOIN tasks t ON t.id = r.task_id
        WHERE t.organization_id = ? AND r.status IN ('pending', 'snoozed')
        ''',
        [orgId],
      );

      final pinnedRes = await taskRepo.listPage(
        TaskQueryFilter(
          organizationId: orgId,
          quickFilter: TaskQuickFilter.pinned,
          pageSize: 5,
        ),
      );
      final recentRes = await taskRepo.listPage(
        TaskQueryFilter(
          organizationId: orgId,
          quickFilter: TaskQuickFilter.all,
          pageSize: 6,
        ),
      );

      if (!mounted) return;
      final row = kpiRows.first;
      setState(() {
        _snapshot = _DashboardSnapshot(
          todayCompleted: (row['today_completed'] as int?) ?? 0,
          todayTasks: (row['today_tasks'] as int?) ?? 0,
          overdueCount: (row['overdue_count'] as int?) ?? 0,
          upcomingReminders: (remRows.first['cnt'] as int?) ?? 0,
          totalActiveOrDone: (row['total_non_cancelled'] as int?) ?? 0,
          totalCompleted: (row['total_completed'] as int?) ?? 0,
          pinnedTasks: pinnedRes.dataOrNull ?? const [],
          recentTasks: recentRes.dataOrNull ?? const [],
        );
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _openForm(TaskFormMode mode) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => TaskFormPage(mode: mode)));
    await _load();
  }

  void _openFilteredTasks(TaskQuickFilter filter) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => TasksListPage(initialQuickFilter: filter),
          ),
        )
        .then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final org = ref.watch(currentOrganizationProvider);
    final today = ref.watch(appClockProvider).todayLocalDate();

    ref.listen(currentOrganizationIdProvider, (_, _) => _load());
    ref.listen(tasksRefreshTickProvider, (_, _) => _load());

    return Scaffold(
      floatingActionButton: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: colors.primary.withValues(alpha: 0.40),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: FloatingActionButton(
          heroTag: 'dashboard_add_fab',
          tooltip: 'إضافة مهمة',
          onPressed: () => _openForm(TaskFormMode.futureTask),
          backgroundColor: colors.primary,
          foregroundColor: Colors.white,
          shape: const CircleBorder(),
          child: const Icon(Icons.add_rounded, size: 28),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // ترويسة الغروب والجبال الكاملة مع الترحيب ومحدد المؤسسة وشريط البحث السريع
            MountainSunsetBanner(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(30),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    EnjazSpacing.pagePadding,
                    EnjazSpacing.sm,
                    EnjazSpacing.pagePadding,
                    EnjazSpacing.lg,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'مرحباً بك في إنجاز',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    if (org != null) ...[
                                      InkWell(
                                        onTap: () =>
                                            OrganizationSwitcherSheet.show(
                                              context,
                                            ),
                                        borderRadius: BorderRadius.circular(
                                          EnjazRadius.pill,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.22,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              EnjazRadius.pill,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                org.name,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelMedium
                                                    ?.copyWith(
                                                      color: Colors.white,
                                                    ),
                                              ),
                                              const Icon(
                                                Icons
                                                    .keyboard_arrow_down_rounded,
                                                size: 16,
                                                color: Colors.white,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: EnjazSpacing.xs),
                                    ],
                                    Text(
                                      today,
                                      textDirection: TextDirection.ltr,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: Colors.white.withValues(
                                              alpha: 0.9,
                                            ),
                                          ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.20),
                              shape: BoxShape.circle,
                            ),
                            child: IconAction(
                              icon: Icons.notifications_outlined,
                              tooltip: 'التذكيرات',
                              color: Colors.white,
                              badgeCount: _snapshot?.upcomingReminders,
                              onPressed: () {
                                Navigator.of(context)
                                    .push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => const RemindersPage(),
                                      ),
                                    )
                                    .then((_) => _load());
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: EnjazSpacing.md),
                      // شريط بحث سريع عائم (ينتقل لتبويب المهام للبحث الفوري)
                      InkWell(
                        onTap: () => context.go(AppRoutes.tasks),
                        borderRadius: BorderRadius.circular(EnjazRadius.pill),
                        child: Container(
                          height: 46,
                          padding: const EdgeInsets.symmetric(
                            horizontal: EnjazSpacing.md,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? colors.surface.withValues(alpha: 0.92)
                                : Colors.white.withValues(alpha: 0.96),
                            borderRadius: BorderRadius.circular(
                              EnjazRadius.pill,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.10),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.search_rounded, color: colors.muted),
                              const SizedBox(width: EnjazSpacing.xs),
                              Text(
                                'بحث سريع في المهام والجهات...',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: colors.muted),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // شبكة الاختصارات 3×2 المعتمدة بارتفاع مرن يدعم تكبير الخط حتى 200%
                  Column(
                    children: [
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _QuickTile(
                                label: 'المهام',
                                icon: Icons.checklist_rounded,
                                color: colors.primary,
                                onTap: () => context.go(AppRoutes.tasks),
                              ),
                            ),
                            const SizedBox(width: EnjazSpacing.sm),
                            Expanded(
                              child: _QuickTile(
                                label: 'المشاريع',
                                icon: Icons.layers_rounded,
                                color: colors.secondary,
                                onTap: () => context.push(AppRoutes.projects),
                              ),
                            ),
                            const SizedBox(width: EnjazSpacing.sm),
                            Expanded(
                              child: _QuickTile(
                                label: 'التذكيرات',
                                icon: Icons.notifications_active_rounded,
                                color: colors.warning,
                                onTap: () => Navigator.of(context)
                                    .push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => const RemindersPage(),
                                      ),
                                    )
                                    .then((_) => _load()),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: EnjazSpacing.sm),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _QuickTile(
                                label: 'التقويم',
                                icon: Icons.calendar_month_rounded,
                                color: const Color(0xFF0EA5E9),
                                onTap: () => context.go(AppRoutes.calendar),
                              ),
                            ),
                            const SizedBox(width: EnjazSpacing.sm),
                            Expanded(
                              child: _QuickTile(
                                label: 'التقارير',
                                icon: Icons.pie_chart_rounded,
                                color: colors.accent,
                                onTap: () => context.go(AppRoutes.reports),
                              ),
                            ),
                            const SizedBox(width: EnjazSpacing.sm),
                            Expanded(
                              child: _QuickTile(
                                label: 'الجهات',
                                icon: Icons.groups_rounded,
                                color: colors.success,
                                onTap: () =>
                                    context.push(AppRoutes.beneficiaries),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: EnjazSpacing.lg),

                  if (_loading) ...[
                    const LoadingSkeleton(height: 110),
                    const SizedBox(height: EnjazSpacing.sm),
                    const LoadingSkeleton(height: 110),
                  ] else if (_error != null) ...[
                    ErrorState(message: _error!, onRetry: _load),
                  ] else if (_snapshot != null) ...[
                    // قسم اليوم باختصار ببطاقات باستيل ناعمة
                    const SectionHeader(title: 'اليوم باختصار'),
                    const SizedBox(height: EnjazSpacing.xs),
                    BentoGrid(
                      children: [
                        _PastelKpiCard(
                          label: 'إنجازات اليوم',
                          value: '${_snapshot!.todayCompleted}',
                          icon: Icons.check_circle_rounded,
                          accent: colors.success,
                          onTap: () =>
                              _openFilteredTasks(TaskQuickFilter.completed),
                        ),
                        _PastelKpiCard(
                          label: 'مهام اليوم',
                          value: '${_snapshot!.todayTasks}',
                          icon: Icons.today_rounded,
                          accent: colors.secondary,
                          onTap: () =>
                              _openFilteredTasks(TaskQuickFilter.today),
                        ),
                        _PastelKpiCard(
                          label: 'متأخرة',
                          value: '${_snapshot!.overdueCount}',
                          icon: Icons.warning_amber_rounded,
                          accent: colors.warning,
                          onTap: () =>
                              _openFilteredTasks(TaskQuickFilter.overdue),
                        ),
                        _PastelKpiCard(
                          label: 'تذكيرات قادمة',
                          value: '${_snapshot!.upcomingReminders}',
                          icon: Icons.notifications_active_rounded,
                          accent: colors.primary,
                          onTap: () => Navigator.of(context)
                              .push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const RemindersPage(),
                                ),
                              )
                              .then((_) => _load()),
                        ),
                      ],
                    ),
                    const SizedBox(height: EnjazSpacing.md),

                    // بطاقة تقدم الإنجازات (مثل "تقدم أهدافي" في المرجع 01)
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'تقدم الإنجازات',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const Spacer(),
                              Text(
                                '${_snapshot!.totalCompleted} من ${_snapshot!.totalActiveOrDone}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: EnjazSpacing.sm),
                          EnjazProgressBar(
                            progress: _snapshot!.completionPercent,
                            color: colors.success,
                          ),
                        ],
                      ),
                    ),

                    if (_snapshot!.pinnedTasks.isNotEmpty) ...[
                      const SizedBox(height: EnjazSpacing.lg),
                      SectionHeader(
                        title: 'المثبتات المهمة',
                        actionLabel: 'عرض الكل',
                        onAction: () =>
                            _openFilteredTasks(TaskQuickFilter.pinned),
                      ),
                      const SizedBox(height: EnjazSpacing.xs),
                      ..._snapshot!.pinnedTasks.map(
                        (t) => Padding(
                          padding: const EdgeInsets.only(
                            bottom: EnjazSpacing.sm,
                          ),
                          child: TaskCard(
                            task: t,
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TaskDetailPage(taskId: t.id),
                                ),
                              );
                              await _load();
                            },
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: EnjazSpacing.lg),
                    SectionHeader(
                      title: 'أحدث الأعمال والمهام',
                      actionLabel: 'عرض الكل',
                      onAction: () => context.go(AppRoutes.tasks),
                    ),
                    const SizedBox(height: EnjazSpacing.xs),
                    if (_snapshot!.recentTasks.isEmpty)
                      EmptyState(
                        icon: Icons.auto_awesome_outlined,
                        title: 'ابدأ أول إنجاز لك اليوم',
                        description:
                            'لا توجد مهام أو إنجازات مسجلة بعد في هذه المؤسسة.',
                        actionLabel: 'إضافة إنجاز',
                        onAction: () => _openForm(TaskFormMode.achievement),
                      )
                    else
                      ..._snapshot!.recentTasks.map(
                        (t) => Padding(
                          padding: const EdgeInsets.only(
                            bottom: EnjazSpacing.sm,
                          ),
                          child: TaskCard(
                            task: t,
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TaskDetailPage(taskId: t.id),
                                ),
                              );
                              await _load();
                            },
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(EnjazSpacing.sm),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.22 : 0.13),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: EnjazSpacing.xs),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
      ),
    );
  }
}

class _PastelKpiCard extends StatelessWidget {
  const _PastelKpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = accent.withValues(alpha: isDark ? 0.16 : 0.10);
    return AppCard(
      onTap: onTap,
      backgroundColor: tint,
      borderColor: accent.withValues(alpha: isDark ? 0.35 : 0.22),
      padding: const EdgeInsets.all(EnjazSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 22),
              const Spacer(),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: EnjazSpacing.xs),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
      ),
    );
  }
}
