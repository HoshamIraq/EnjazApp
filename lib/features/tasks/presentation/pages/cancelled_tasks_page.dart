import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:enjaz_app/features/tasks/presentation/pages/task_detail_page.dart';
import 'package:enjaz_app/features/tasks/presentation/providers/task_providers.dart';
import 'package:enjaz_app/features/tasks/presentation/widgets/task_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// شاشة 12 — قائمة المهام الملغاة مع إمكانية إعادة التفعيل (لا حذف نهائي — D-63).
class CancelledTasksPage extends ConsumerStatefulWidget {
  const CancelledTasksPage({super.key});

  @override
  ConsumerState<CancelledTasksPage> createState() => _CancelledTasksPageState();
}

class _CancelledTasksPageState extends ConsumerState<CancelledTasksPage> {
  List<TaskItem> _tasks = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final orgId = ref.read(currentOrganizationIdProvider);
    if (orgId == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await ref
        .read(taskRepositoryProvider)
        .listPage(
          TaskQueryFilter(
            organizationId: orgId,
            quickFilter: TaskQuickFilter.cancelled,
            pageSize: 100,
          ),
        );
    if (!mounted) return;
    res.when(
      success: (items) => setState(() {
        _tasks = items;
        _loading = false;
      }),
      failure: (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
    );
  }

  Future<void> _reactivate(TaskItem task) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'إعادة تفعيل المهمة',
      message: 'ستعود المهمة إلى قائمة المهام النشطة بحالة «قيد الانتظار».',
      confirmLabel: 'إعادة التفعيل',
    );
    if (!confirmed || !mounted) return;
    final res = await ref
        .read(taskRepositoryProvider)
        .reactivateTask(taskId: task.id, organizationId: task.organizationId);
    if (!mounted) return;
    res.when(
      success: (_) {
        ref.read(tasksRefreshTickProvider.notifier).state++;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تمت إعادة التفعيل.')));
        _load();
      },
      failure: (f) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(f.message))),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentOrganizationIdProvider, (_, _) => _load());
    return Scaffold(
      appBar: AppBar(title: const Text('المهام الملغاة')),
      body: SafeArea(
        child: _loading
            ? const Padding(
                padding: EdgeInsets.all(EnjazSpacing.pagePadding),
                child: LoadingSkeleton(height: 100),
              )
            : _error != null
            ? ErrorState(message: _error!, onRetry: _load)
            : _tasks.isEmpty
            ? const EmptyState(
                icon: Icons.cancel_outlined,
                title: 'لا توجد مهام ملغاة',
                description:
                    'المهام التي تقوم بإلغائها تُحفظ هنا مع سجلها الكامل.',
              )
            : ListView.separated(
                padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
                itemCount: _tasks.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: EnjazSpacing.sm),
                itemBuilder: (context, index) {
                  final task = _tasks[index];
                  return TaskCard(
                    task: task,
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TaskDetailPage(taskId: task.id),
                        ),
                      );
                      await _load();
                    },
                    onReactivate: () => _reactivate(task),
                  );
                },
              ),
      ),
    );
  }
}
