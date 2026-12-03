import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:enjaz_app/features/tasks/presentation/pages/task_detail_page.dart';
import 'package:enjaz_app/features/tasks/presentation/pages/task_form_page.dart';
import 'package:enjaz_app/features/tasks/presentation/providers/task_providers.dart';
import 'package:enjaz_app/features/tasks/presentation/widgets/task_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// شاشة 09 — التقويم الشهري العربي RTL يبدأ الأسبوع بالسبت مع مؤشرات الحالة وأجندة اليوم (T22).
class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  static const List<String> _arabicMonths = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  /// الأسبوع يبدأ بالسبت وفق 05_UI_UX_DESIGN وD-IMPL-02.
  static const List<String> _arabicWeekdays = [
    'سبت',
    'أحد',
    'اثنين',
    'ثلاثاء',
    'أربعاء',
    'خميس',
    'جمعة',
  ];

  late DateTime _focusedMonth;
  late DateTime _selectedDay;
  Map<String, List<TaskItem>> _tasksByDate = const {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final today = AppClock.parseLocalDate(
      ref.read(appClockProvider).todayLocalDate(),
    );
    _focusedMonth = DateTime(today.year, today.month);
    _selectedDay = today;
    _loadMonth();
  }

  Future<void> _loadMonth() async {
    final orgId = ref.read(currentOrganizationIdProvider);
    if (orgId == null) {
      setState(() => _loading = false);
      return;
    }

    setState(() => _loading = true);
    final firstDay = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final lastDay = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0);

    final res = await ref
        .read(taskRepositoryProvider)
        .listPage(
          TaskQueryFilter(
            organizationId: orgId,
            dateFrom: AppClock.formatLocalDate(firstDay),
            dateTo: AppClock.formatLocalDate(lastDay),
            pageSize: 500,
          ),
        );

    if (!mounted) return;
    final map = <String, List<TaskItem>>{};
    for (final task in res.dataOrNull ?? const <TaskItem>[]) {
      map.putIfAbsent(task.taskDate, () => []).add(task);
    }
    setState(() {
      _tasksByDate = map;
      _loading = false;
    });
  }

  void _changeMonth(int delta) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta);
    });
    _loadMonth();
  }

  void _jumpToToday() {
    final today = AppClock.parseLocalDate(
      ref.read(appClockProvider).todayLocalDate(),
    );
    setState(() {
      _focusedMonth = DateTime(today.year, today.month);
      _selectedDay = today;
    });
    _loadMonth();
  }

  /// تحويل Dart weekday (Mon=1..Sun=7) إلى فهرس يبدأ من السبت (Sat=0, Sun=1..Fri=6).
  int _saturdayStartIndex(int dartWeekday) => (dartWeekday + 1) % 7;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final todayStr = ref.watch(appClockProvider).todayLocalDate();
    final selectedStr = AppClock.formatLocalDate(_selectedDay);
    final dayTasks = _tasksByDate[selectedStr] ?? const [];

    ref.listen(currentOrganizationIdProvider, (_, _) => _loadMonth());
    ref.listen(tasksRefreshTickProvider, (_, _) => _loadMonth());

    final firstOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth = DateTime(
      _focusedMonth.year,
      _focusedMonth.month + 1,
      0,
    ).day;
    final leadingEmpty = _saturdayStartIndex(firstOfMonth.weekday);
    final totalCells = leadingEmpty + daysInMonth;

    return Scaffold(
      appBar: AppBar(
        title: const Text('التقويم'),
        actions: [
          TextButton(onPressed: _jumpToToday, child: const Text('اليوم')),
        ],
      ),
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
          heroTag: 'calendar_add_fab',
          onPressed: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const TaskFormPage(mode: TaskFormMode.futureTask),
              ),
            );
            await _loadMonth();
          },
          backgroundColor: colors.primary,
          foregroundColor: Colors.white,
          shape: const CircleBorder(),
          child: const Icon(Icons.add_rounded, size: 28),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
          children: [
            AppCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      IconAction(
                        icon: Icons.chevron_left_rounded,
                        tooltip: 'الشهر السابق',
                        onPressed: () => _changeMonth(-1),
                      ),
                      Expanded(
                        child: Text(
                          '${_arabicMonths[_focusedMonth.month - 1]} ${_focusedMonth.year}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      IconAction(
                        icon: Icons.chevron_right_rounded,
                        tooltip: 'الشهر التالي',
                        onPressed: () => _changeMonth(1),
                      ),
                    ],
                  ),
                  const SizedBox(height: EnjazSpacing.sm),
                  Row(
                    children: _arabicWeekdays
                        .map(
                          (d) => Expanded(
                            child: Text(
                              d,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: EnjazSpacing.xs),
                  if (_loading)
                    const LoadingSkeleton(height: 220)
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisSpacing: 4,
                            crossAxisSpacing: 4,
                          ),
                      itemCount: totalCells,
                      itemBuilder: (context, index) {
                        if (index < leadingEmpty) {
                          return const SizedBox.shrink();
                        }
                        final dayNum = index - leadingEmpty + 1;
                        final date = DateTime(
                          _focusedMonth.year,
                          _focusedMonth.month,
                          dayNum,
                        );
                        final key = AppClock.formatLocalDate(date);
                        final isSelected = key == selectedStr;
                        final isToday = key == todayStr;
                        final tasks = _tasksByDate[key] ?? const [];

                        final hasCompleted = tasks.any(
                          (t) => t.status == TaskStatus.completed,
                        );
                        final hasOverdue = tasks.any(
                          (t) => t.isOverdue(todayStr),
                        );
                        final hasActive = tasks.any(
                          (t) =>
                              (t.status == TaskStatus.pending ||
                                  t.status == TaskStatus.inProgress) &&
                              !t.isOverdue(todayStr),
                        );

                        return InkWell(
                          onTap: () => setState(() => _selectedDay = date),
                          customBorder: const CircleBorder(),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? colors.primary
                                  : isToday
                                  ? colors.primary.withValues(alpha: 0.14)
                                  : null,
                              shape: BoxShape.circle,
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: colors.primary.withValues(
                                          alpha: 0.35,
                                        ),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '$dayNum',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: isSelected
                                            ? Colors.white
                                            : isToday
                                            ? colors.primary
                                            : colors.text,
                                        fontWeight: isSelected || isToday
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                ),
                                if (tasks.isNotEmpty)
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (hasCompleted)
                                        _dot(
                                          isSelected
                                              ? Colors.white
                                              : colors.success,
                                        ),
                                      if (hasActive)
                                        _dot(
                                          isSelected
                                              ? Colors.white
                                              : colors.secondary,
                                        ),
                                      if (hasOverdue)
                                        _dot(
                                          isSelected
                                              ? Colors.white
                                              : colors.warning,
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: EnjazSpacing.sm),
                  Wrap(
                    spacing: EnjazSpacing.md,
                    children: [
                      _legendItem(context, colors.success, 'مكتملة'),
                      _legendItem(context, colors.secondary, 'قيد المتابعة'),
                      _legendItem(context, colors.warning, 'متأخرة'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: EnjazSpacing.lg),
            SectionHeader(title: 'أجندة يوم $selectedStr (${dayTasks.length})'),
            const SizedBox(height: EnjazSpacing.xs),
            if (dayTasks.isEmpty)
              const EmptyState(
                icon: Icons.event_available_outlined,
                title: 'لا توجد مهام في هذا اليوم',
                description: 'اختر يوماً آخر أو أضف مهمة من تبويب المهام.',
              )
            else
              ...dayTasks.map(
                (t) => Padding(
                  padding: const EdgeInsets.only(bottom: EnjazSpacing.sm),
                  child: TaskCard(
                    task: t,
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TaskDetailPage(taskId: t.id),
                        ),
                      );
                      await _loadMonth();
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _dot(Color color) {
    return Container(
      width: 5,
      height: 5,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  Widget _legendItem(BuildContext context, Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
