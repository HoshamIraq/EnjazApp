import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_chips.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:enjaz_app/features/tasks/presentation/pages/task_detail_page.dart';
import 'package:enjaz_app/features/tasks/presentation/pages/task_form_page.dart';
import 'package:enjaz_app/features/tasks/presentation/providers/task_providers.dart';
import 'package:enjaz_app/features/tasks/presentation/widgets/task_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// شاشة 03 — قائمة المهام: بحث، شرائح تصفية أفقية، فرز، pagination، وإجراءات سريعة.
class TasksListPage extends ConsumerStatefulWidget {
  const TasksListPage({
    super.key,
    this.initialQuickFilter = TaskQuickFilter.all,
  });

  final TaskQuickFilter initialQuickFilter;

  @override
  ConsumerState<TasksListPage> createState() => _TasksListPageState();
}

class _TasksListPageState extends ConsumerState<TasksListPage> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  late TaskQuickFilter _quickFilter;
  TaskSort _sort = TaskSort.newest;
  TaskPriority? _priorityFilter;
  bool _showSearch = false;

  final List<TaskItem> _tasks = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  static const int _pageSize = 30;

  @override
  void initState() {
    super.initState();
    _quickFilter = widget.initialQuickFilter;
    _scrollCtrl.addListener(_onScroll);
    _reload();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_loadingMore || !_hasMore) return;
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 200) {
      _loadNextPage();
    }
  }

  Future<void> _reload() async {
    final orgId = ref.read(currentOrganizationIdProvider);
    if (orgId == null) {
      setState(() {
        _tasks.clear();
        _loading = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _page = 0;
      _hasMore = true;
    });

    final res = await ref
        .read(taskRepositoryProvider)
        .listPage(
          TaskQueryFilter(
            organizationId: orgId,
            quickFilter: _quickFilter,
            searchQuery: _searchCtrl.text,
            priority: _priorityFilter,
            sort: _sort,
            page: 0,
            pageSize: _pageSize,
          ),
        );

    if (!mounted) return;
    res.when(
      success: (items) => setState(() {
        _tasks
          ..clear()
          ..addAll(items);
        _hasMore = items.length == _pageSize;
        _loading = false;
      }),
      failure: (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
    );
  }

  Future<void> _loadNextPage() async {
    final orgId = ref.read(currentOrganizationIdProvider);
    if (orgId == null) return;
    setState(() => _loadingMore = true);

    final nextPage = _page + 1;
    final res = await ref
        .read(taskRepositoryProvider)
        .listPage(
          TaskQueryFilter(
            organizationId: orgId,
            quickFilter: _quickFilter,
            searchQuery: _searchCtrl.text,
            priority: _priorityFilter,
            sort: _sort,
            page: nextPage,
            pageSize: _pageSize,
          ),
        );

    if (!mounted) return;
    res.when(
      success: (items) => setState(() {
        _page = nextPage;
        _tasks.addAll(items);
        _hasMore = items.length == _pageSize;
        _loadingMore = false;
      }),
      failure: (_) => setState(() => _loadingMore = false),
    );
  }

  Future<void> _openCreateSheet() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const TaskFormPage(mode: TaskFormMode.futureTask),
      ),
    );
    await _reload();
  }

  Future<void> _openSortFilterSheet() async {
    await AppSheet.show<void>(
      context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(
                EnjazSpacing.md,
                EnjazSpacing.sm,
                EnjazSpacing.md,
                EnjazSpacing.lg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'التصفية والفرز',
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const SizedBox(height: EnjazSpacing.md),
                  Text('الأولوية', style: Theme.of(ctx).textTheme.titleSmall),
                  const SizedBox(height: EnjazSpacing.xs),
                  Wrap(
                    spacing: EnjazSpacing.xs,
                    children: [
                      EnjazFilterChip(
                        label: 'الكل',
                        selected: _priorityFilter == null,
                        onSelected: (_) =>
                            setModalState(() => _priorityFilter = null),
                      ),
                      ...TaskPriority.values.map(
                        (p) => EnjazFilterChip(
                          label: p.arabicLabel,
                          selected: _priorityFilter == p,
                          onSelected: (_) =>
                              setModalState(() => _priorityFilter = p),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: EnjazSpacing.md),
                  Text('الفرز', style: Theme.of(ctx).textTheme.titleSmall),
                  const SizedBox(height: EnjazSpacing.xs),
                  Wrap(
                    spacing: EnjazSpacing.xs,
                    children: [
                      EnjazFilterChip(
                        label: 'الأحدث',
                        selected: _sort == TaskSort.newest,
                        onSelected: (_) =>
                            setModalState(() => _sort = TaskSort.newest),
                      ),
                      EnjazFilterChip(
                        label: 'الأقدم',
                        selected: _sort == TaskSort.oldest,
                        onSelected: (_) =>
                            setModalState(() => _sort = TaskSort.oldest),
                      ),
                      EnjazFilterChip(
                        label: 'الأولوية',
                        selected: _sort == TaskSort.priorityHighToLow,
                        onSelected: (_) => setModalState(
                          () => _sort = TaskSort.priorityHighToLow,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: EnjazSpacing.lg),
                  PrimaryButton(
                    label: 'تطبيق',
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _reload();
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _completeTask(TaskItem task) async {
    final res = await ref
        .read(taskRepositoryProvider)
        .completeTask(taskId: task.id, organizationId: task.organizationId);
    if (!mounted) return;
    res.when(
      success: (_) {
        ref.read(tasksRefreshTickProvider.notifier).state++;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تم إكمال المهمة بنجاح.')));
        _reload();
      },
      failure: (f) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(f.message))),
    );
  }

  Future<void> _togglePin(TaskItem task) async {
    await ref
        .read(taskRepositoryProvider)
        .togglePin(
          taskId: task.id,
          organizationId: task.organizationId,
          isPinned: !task.isPinned,
        );
    ref.read(tasksRefreshTickProvider.notifier).state++;
    await _reload();
  }

  Future<void> _duplicateTask(TaskItem task) async {
    final res = await ref
        .read(taskRepositoryProvider)
        .duplicateTask(taskId: task.id, organizationId: task.organizationId);
    if (!mounted) return;
    res.when(
      success: (dup) {
        ref.read(tasksRefreshTickProvider.notifier).state++;
        final msg = dup.skippedInactiveNames.isEmpty
            ? 'تم نسخ المهمة بنجاح.'
            : 'تم نسخ المهمة مع استبعاد الموقوفين: ${dup.skippedInactiveNames.join('، ')}';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
        _reload();
      },
      failure: (f) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(f.message))),
    );
  }

  Future<void> _cancelTask(TaskItem task) async {
    final reason = await _askCancellationReason(context);
    if (reason == null || !mounted) return;
    final res = await ref
        .read(taskRepositoryProvider)
        .cancelTask(
          taskId: task.id,
          organizationId: task.organizationId,
          reason: reason,
        );
    if (!mounted) return;
    res.when(
      success: (_) {
        ref.read(tasksRefreshTickProvider.notifier).state++;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إلغاء المهمة وحفظ سجلها.')),
        );
        _reload();
      },
      failure: (f) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(f.message))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    ref.listen(currentOrganizationIdProvider, (_, _) => _reload());
    ref.listen(tasksRefreshTickProvider, (_, _) => _reload());

    const chips = [
      (TaskQuickFilter.all, 'الكل'),
      (TaskQuickFilter.today, 'اليوم'),
      (TaskQuickFilter.upcoming, 'القادمة'),
      (TaskQuickFilter.inProgress, 'قيد التنفيذ'),
      (TaskQuickFilter.overdue, 'المتأخرة'),
      (TaskQuickFilter.completed, 'المكتملة'),
      (TaskQuickFilter.pinned, 'المثبتة'),
      (TaskQuickFilter.cancelled, 'الملغاة'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('المهام والإنجازات'),
        actions: [
          IconAction(
            icon: _showSearch ? Icons.search_off_rounded : Icons.search_rounded,
            tooltip: 'بحث',
            onPressed: () {
              setState(() {
                _showSearch = !_showSearch;
                if (!_showSearch && _searchCtrl.text.isNotEmpty) {
                  _searchCtrl.clear();
                  _reload();
                }
              });
            },
          ),
          IconAction(
            icon: Icons.tune_rounded,
            tooltip: 'تصفية وفرز',
            color: _priorityFilter != null ? colors.primary : null,
            onPressed: _openSortFilterSheet,
          ),
          IconAction(
            icon: Icons.add_rounded,
            tooltip: 'إضافة إنجاز أو مهمة',
            color: colors.primary,
            onPressed: _openCreateSheet,
          ),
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
          heroTag: 'tasks_add_fab',
          onPressed: _openCreateSheet,
          backgroundColor: colors.primary,
          foregroundColor: Colors.white,
          shape: const CircleBorder(),
          child: const Icon(Icons.add_rounded, size: 28),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_showSearch)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  EnjazSpacing.pagePadding,
                  EnjazSpacing.xs,
                  EnjazSpacing.pagePadding,
                  EnjazSpacing.xs,
                ),
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  onChanged: (_) => _reload(),
                  decoration: const InputDecoration(
                    hintText: 'ابحث في الوصف أو الجهات أو الكادر...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: EnjazSpacing.pagePadding,
                ),
                itemCount: chips.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: EnjazSpacing.xs),
                itemBuilder: (context, index) {
                  final (filter, label) = chips[index];
                  return EnjazFilterChip(
                    label: label,
                    selected: _quickFilter == filter,
                    onSelected: (_) {
                      setState(() => _quickFilter = filter);
                      _reload();
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: EnjazSpacing.xs),
            Expanded(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.all(EnjazSpacing.pagePadding),
                      child: Column(
                        children: [
                          LoadingSkeleton(height: 110),
                          SizedBox(height: EnjazSpacing.sm),
                          LoadingSkeleton(height: 110),
                        ],
                      ),
                    )
                  : _error != null
                  ? ErrorState(message: _error!, onRetry: _reload)
                  : _tasks.isEmpty
                  ? EmptyState(
                      icon: Icons.task_alt_outlined,
                      title: 'لا توجد مهام مطابقة',
                      description:
                          'أضف إنجازاً يومياً أو مهمة مستقبلية، أو عدّل خيارات التصفية.',
                      actionLabel: 'إضافة جديدة',
                      onAction: _openCreateSheet,
                    )
                  : RefreshIndicator(
                      onRefresh: _reload,
                      child: ListView.separated(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
                        itemCount: _tasks.length + (_loadingMore ? 1 : 0),
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: EnjazSpacing.sm),
                        itemBuilder: (context, index) {
                          if (index >= _tasks.length) {
                            return const Padding(
                              padding: EdgeInsets.all(EnjazSpacing.md),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }
                          final task = _tasks[index];
                          return TaskCard(
                            task: task,
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      TaskDetailPage(taskId: task.id),
                                ),
                              );
                              await _reload();
                            },
                            onComplete: () => _completeTask(task),
                            onTogglePin: () => _togglePin(task),
                            onEdit: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TaskFormPage(
                                    mode: TaskFormMode.edit,
                                    existingTask: task,
                                  ),
                                ),
                              );
                              await _reload();
                            },
                            onDuplicate: () => _duplicateTask(task),
                            onCancel: () => _cancelTask(task),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<String?> _askCancellationReason(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _CancelReasonDialog(),
  );
}

class _CancelReasonDialog extends StatefulWidget {
  const _CancelReasonDialog();

  @override
  State<_CancelReasonDialog> createState() => _CancelReasonDialogState();
}

class _CancelReasonDialogState extends State<_CancelReasonDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    return AlertDialog(
      title: const Text('تأكيد إلغاء المهمة'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'سيتم إلغاء المهمة وتذكيراتها المرتبطة مع حفظها في قائمة الملغاة وإمكانية إعادة تفعيلها لاحقاً.',
          ),
          const SizedBox(height: EnjazSpacing.sm),
          TextField(
            controller: _ctrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'سبب الإلغاء (اختياري)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('تراجع'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: colors.danger),
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: const Text('تأكيد الإلغاء'),
        ),
      ],
    );
  }
}
