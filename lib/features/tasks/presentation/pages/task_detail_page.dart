import 'dart:io';

import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/files/image_store.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_chips.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:enjaz_app/core/widgets/photo_viewer_page.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:enjaz_app/features/reminders/data/repositories/reminder_repository.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:enjaz_app/features/tasks/presentation/pages/task_form_page.dart';
import 'package:enjaz_app/features/tasks/presentation/providers/task_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// شاشة 07 — تفاصيل المهمة مع تعديل النسبة (0..99 وتأكيد 100%) والتنبيهات وسجل التعديلات.
class TaskDetailPage extends ConsumerStatefulWidget {
  const TaskDetailPage({super.key, required this.taskId});

  final int taskId;

  @override
  ConsumerState<TaskDetailPage> createState() => _TaskDetailPageState();
}

class _TaskDetailPageState extends ConsumerState<TaskDetailPage> {
  TaskItem? _task;
  List<TaskAuditEntry> _auditLogs = const [];
  List<ReminderItem> _reminders = const [];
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
    final repo = ref.read(taskRepositoryProvider);
    final taskRes = await repo.getById(widget.taskId, organizationId: orgId);
    final auditRes = await repo.listAuditLogs(widget.taskId);
    final remRes = await ref
        .read(reminderRepositoryProvider)
        .listForTask(widget.taskId);

    if (!mounted) return;
    taskRes.when(
      success: (t) => setState(() {
        _task = t;
        _auditLogs = auditRes.dataOrNull ?? const [];
        _reminders = remRes.dataOrNull ?? const [];
        _loading = false;
      }),
      failure: (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
    );
  }

  Future<void> _changeStatus(TaskStatus next) async {
    final task = _task;
    if (task == null) return;
    final repo = ref.read(taskRepositoryProvider);
    final res = next == TaskStatus.completed
        ? await repo.completeTask(
            taskId: task.id,
            organizationId: task.organizationId,
          )
        : await repo.changeStatus(
            taskId: task.id,
            organizationId: task.organizationId,
            newStatus: next,
          );
    if (!mounted) return;
    res.when(
      success: (_) {
        ref.read(tasksRefreshTickProvider.notifier).state++;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم تحديث الحالة إلى «${next.arabicLabel}».')),
        );
        _load();
      },
      failure: (f) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(f.message))),
    );
  }

  /// نافذة تعديل نسبة الإنجاز للمهام قيد التنفيذ (0..99، وعند اختيار 100 يُطلب تأكيد الإكمال وإلا تعود لـ 99).
  Future<void> _openProgressSheet() async {
    final task = _task;
    if (task == null || task.status != TaskStatus.inProgress) return;

    var draftProgress = (task.progress ?? 0).clamp(0, 99);
    var saving = false;

    final updated = await AppSheet.show<bool>(
      context,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final colors = ctx.enjazColors;

            Future<void> handleHundred() async {
              final confirmComplete = await ConfirmDialog.show(
                ctx,
                title: 'تحويل المهمة إلى مكتمل؟',
                message:
                    'وصلت نسبة الإنجاز إلى 100%. هل تريد تحويل حالة المهمة إلى «مكتمل»؟',
                confirmLabel: 'تحويل إلى مكتمل',
              );
              if (!ctx.mounted) return;
              if (confirmComplete) {
                setModalState(() => saving = true);
                final res = await ref
                    .read(taskRepositoryProvider)
                    .completeTask(
                      taskId: task.id,
                      organizationId: task.organizationId,
                    );
                if (!ctx.mounted) return;
                res.when(
                  success: (_) => Navigator.of(ctx).pop(true),
                  failure: (f) {
                    setModalState(() {
                      saving = false;
                      draftProgress = 99;
                    });
                    ScaffoldMessenger.of(
                      ctx,
                    ).showSnackBar(SnackBar(content: Text(f.message)));
                  },
                );
              } else {
                // عند عدم قبول التحويل إلى مكتمل تعود النسبة تلقائياً إلى 99 بدل 100
                setModalState(() => draftProgress = 99);
              }
            }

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
                  Row(
                    children: [
                      Text(
                        'تعديل نسبة الإنجاز',
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(EnjazRadius.pill),
                        ),
                        child: Text(
                          '$draftProgress%',
                          style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: EnjazSpacing.md),
                  EnjazProgressBar(progress: draftProgress),
                  const SizedBox(height: EnjazSpacing.sm),
                  Slider(
                    value: draftProgress.toDouble(),
                    min: 0,
                    max: 100,
                    divisions: 100,
                    label: '$draftProgress%',
                    onChanged: saving
                        ? null
                        : (v) => setModalState(() => draftProgress = v.round()),
                    onChangeEnd: saving
                        ? null
                        : (v) async {
                            if (v.round() == 100) {
                              await handleHundred();
                            }
                          },
                  ),
                  Text(
                    'النطاق للمهمة قيد العمل من 0% إلى 99%؛ اختيار 100% يطلب تحويلها إلى مكتمل.',
                    style: Theme.of(
                      ctx,
                    ).textTheme.bodySmall?.copyWith(color: colors.muted),
                  ),
                  const SizedBox(height: EnjazSpacing.md),
                  PrimaryButton(
                    label: 'حفظ النسبة',
                    isLoading: saving,
                    onPressed: () async {
                      if (draftProgress == 100) {
                        await handleHundred();
                        return;
                      }
                      setModalState(() => saving = true);
                      final res = await ref
                          .read(taskRepositoryProvider)
                          .updateTask(
                            UpdateTaskInput(
                              taskId: task.id,
                              organizationId: task.organizationId,
                              description: task.description,
                              taskDate: task.taskDate,
                              beneficiaryIds: task.beneficiaries
                                  .map((b) => b.id)
                                  .toList(),
                              employeeIds: task.employees
                                  .map((e) => e.id)
                                  .toList(),
                              categoryId: task.categoryId,
                              projectId: task.projectId,
                              priority: task.priority,
                              progress: draftProgress.clamp(0, 99),
                              isPinned: task.isPinned,
                            ),
                          );
                      if (!ctx.mounted) return;
                      res.when(
                        success: (_) => Navigator.of(ctx).pop(true),
                        failure: (f) {
                          setModalState(() => saving = false);
                          ScaffoldMessenger.of(
                            ctx,
                          ).showSnackBar(SnackBar(content: Text(f.message)));
                        },
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (updated == true && mounted) {
      ref.read(tasksRefreshTickProvider.notifier).state++;
      await _load();
    }
  }

  Future<void> _openAddReminderSheet() async {
    final task = _task;
    if (task == null) return;

    final nowPlusHour = DateTime.now().add(const Duration(hours: 1));
    var selectedDate = DateTime(
      nowPlusHour.year,
      nowPlusHour.month,
      nowPlusHour.day,
    );
    var selectedTime = TimeOfDay(
      hour: nowPlusHour.hour,
      minute: nowPlusHour.minute,
    );
    String? errorText;
    var saving = false;

    final added = await AppSheet.show<bool>(
      context,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final colors = ctx.enjazColors;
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
                    'إضافة تنبيه للمهمة',
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const SizedBox(height: EnjazSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: selectedDate,
                              firstDate: DateTime(now.year, now.month, now.day),
                              lastDate: DateTime(2100),
                              locale: const Locale('ar'),
                            );
                            if (picked != null) {
                              setModalState(() {
                                selectedDate = picked;
                                errorText = null;
                              });
                            }
                          },
                          icon: const Icon(
                            Icons.calendar_month_rounded,
                            size: 18,
                          ),
                          label: Text(AppClock.formatLocalDate(selectedDate)),
                        ),
                      ),
                      const SizedBox(width: EnjazSpacing.xs),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: ctx,
                              initialTime: selectedTime,
                            );
                            if (picked != null) {
                              setModalState(() {
                                selectedTime = picked;
                                errorText = null;
                              });
                            }
                          },
                          icon: const Icon(Icons.access_time_rounded, size: 18),
                          label: Text(selectedTime.format(ctx)),
                        ),
                      ),
                    ],
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: EnjazSpacing.xs),
                    Text(
                      errorText!,
                      style: Theme.of(
                        ctx,
                      ).textTheme.bodySmall?.copyWith(color: colors.danger),
                    ),
                  ],
                  const SizedBox(height: EnjazSpacing.md),
                  PrimaryButton(
                    label: 'حفظ التنبيه',
                    icon: Icons.notifications_active_rounded,
                    isLoading: saving,
                    onPressed: () async {
                      final localDt = DateTime(
                        selectedDate.year,
                        selectedDate.month,
                        selectedDate.day,
                        selectedTime.hour,
                        selectedTime.minute,
                      );
                      if (!localDt.isAfter(DateTime.now())) {
                        setModalState(
                          () => errorText =
                              'يرجى اختيار تاريخ ووقت مستقبلي للتنبيه.',
                        );
                        return;
                      }
                      setModalState(() {
                        saving = true;
                        errorText = null;
                      });
                      final res = await ref
                          .read(reminderRepositoryProvider)
                          .addReminder(
                            taskId: task.id,
                            scheduledAtUtc: localDt.toUtc(),
                          );
                      if (!ctx.mounted) return;
                      res.when(
                        success: (_) => Navigator.of(ctx).pop(true),
                        failure: (f) => setModalState(() {
                          saving = false;
                          errorText = f.message;
                        }),
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (added == true && mounted) {
      ref.read(tasksRefreshTickProvider.notifier).state++;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تمت إضافة التنبيه بنجاح.')));
      await _load();
    }
  }

  Future<void> _cancelReminder(int reminderId) async {
    final res = await ref
        .read(reminderRepositoryProvider)
        .cancelReminder(reminderId);
    if (!mounted) return;
    res.when(
      success: (_) {
        ref.read(tasksRefreshTickProvider.notifier).state++;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تم إلغاء التنبيه.')));
        _load();
      },
      failure: (f) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(f.message))),
    );
  }

  Future<void> _reactivate() async {
    final task = _task;
    if (task == null) return;
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'إعادة تفعيل المهمة',
      message:
          'ستعود المهمة إلى حالة «قيد الانتظار» دون إعادة جدولة أي مواعيد تذكير قديمة.',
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت إعادة تفعيل المهمة.')),
        );
        _load();
      },
      failure: (f) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(f.message))),
    );
  }

  Future<void> _edit() async {
    final task = _task;
    if (task == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            TaskFormPage(mode: TaskFormMode.edit, existingTask: task),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final today = ref.watch(appClockProvider).todayLocalDate();

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('تفاصيل المهمة')),
        body: const Padding(
          padding: EdgeInsets.all(EnjazSpacing.pagePadding),
          child: LoadingSkeleton(height: 160),
        ),
      );
    }

    if (_error != null || _task == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('تفاصيل المهمة')),
        body: ErrorState(
          message: _error ?? 'المهمة غير موجودة.',
          onRetry: _load,
        ),
      );
    }

    final task = _task!;
    final overdue = task.isOverdue(today);

    return Scaffold(
      appBar: AppBar(
        title: const Text('تفاصيل المهمة'),
        actions: [
          IconAction(
            icon: Icons.edit_outlined,
            tooltip: 'تعديل المهمة',
            onPressed: _edit,
          ),
        ],
      ),
      floatingActionButton: task.status == TaskStatus.inProgress
          ? Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: colors.secondary.withValues(alpha: 0.42),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: FloatingActionButton(
                heroTag: 'task_progress_fab',
                tooltip: 'تعديل نسبة الإنجاز',
                onPressed: _openProgressSheet,
                backgroundColor: colors.secondary,
                foregroundColor: Colors.white,
                shape: const CircleBorder(),
                child: const Icon(Icons.percent_rounded, size: 26),
              ),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: EnjazSpacing.xs,
                          runSpacing: EnjazSpacing.xs,
                          children: [
                            StatusChip(
                              status: task.status.ui,
                              isOverdue: overdue,
                            ),
                            PriorityChip(priority: task.priority.ui),
                            if (task.isPinned)
                              Chip(
                                avatar: Icon(
                                  Icons.push_pin_rounded,
                                  size: 16,
                                  color: colors.primary,
                                ),
                                label: const Text('مثبتة'),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                        const SizedBox(height: EnjazSpacing.md),
                        SelectableText(
                          task.description,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        if (task.progress != null) ...[
                          const SizedBox(height: EnjazSpacing.md),
                          EnjazProgressBar(progress: task.progress!),
                        ],
                        if (task.cancellationReason != null) ...[
                          const SizedBox(height: EnjazSpacing.md),
                          Text(
                            'سبب الإلغاء: ${task.cancellationReason}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.danger),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: EnjazSpacing.md),
                  AppCard(
                    child: Column(
                      children: [
                        _DetailRow(
                          icon: Icons.calendar_today_outlined,
                          label: 'تاريخ المهمة',
                          value: task.taskDate,
                        ),
                        if (task.completionDate != null) ...[
                          const Divider(height: 20),
                          _DetailRow(
                            icon: Icons.event_available_rounded,
                            label: 'تاريخ الإنجاز',
                            value: task.completionDate!,
                          ),
                        ],
                        const Divider(height: 20),
                        _DetailRow(
                          icon: Icons.groups_outlined,
                          label: 'الجهات',
                          value: task.beneficiaries
                              .map(
                                (b) =>
                                    b.isActive ? b.name : '${b.name} (موقوف)',
                              )
                              .join('، '),
                        ),
                        if (task.employees.isNotEmpty) ...[
                          const Divider(height: 20),
                          _DetailRow(
                            icon: Icons.badge_outlined,
                            label: 'المنفذون',
                            value: task.employees
                                .map(
                                  (e) =>
                                      e.isActive ? e.name : '${e.name} (موقوف)',
                                )
                                .join('، '),
                          ),
                        ],
                        if (task.categoryName != null) ...[
                          const Divider(height: 20),
                          _DetailRow(
                            icon: Icons.category_outlined,
                            label: 'التصنيف',
                            value: task.categoryName!,
                          ),
                        ],
                        if (task.projectName != null) ...[
                          const Divider(height: 20),
                          _DetailRow(
                            icon: Icons.work_outline_rounded,
                            label: 'المشروع',
                            value: task.projectName!,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (task.attachment != null) ...[
                    const SizedBox(height: EnjazSpacing.md),
                    AppCard(
                      onTap: () => PhotoViewerPage.open(
                        context,
                        task.attachment!.relativePath,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'الصورة المرفقة',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: EnjazSpacing.xs),
                          FutureBuilder<File>(
                            future: ref
                                .read(imageStoreProvider)
                                .resolveFile(task.attachment!.relativePath),
                            builder: (context, snap) {
                              final f = snap.data;
                              if (f == null || !f.existsSync()) {
                                return const Text(
                                  'تعذر تحميل المعاينة — اضغط للمحاولة',
                                );
                              }
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  EnjazRadius.field,
                                ),
                                child: Image.file(
                                  f,
                                  height: 180,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (task.status == TaskStatus.pending ||
                      task.status == TaskStatus.inProgress) ...[
                    const SizedBox(height: EnjazSpacing.lg),
                    SectionHeader(
                      title: 'التنبيهات والتذكيرات (${_reminders.length})',
                      actionLabel: 'إضافة تنبيه',
                      onAction: _openAddReminderSheet,
                    ),
                    const SizedBox(height: EnjazSpacing.xs),
                    AppCard(
                      child: _reminders.isEmpty
                          ? Row(
                              children: [
                                Icon(
                                  Icons.notifications_none_rounded,
                                  color: colors.muted,
                                ),
                                const SizedBox(width: EnjazSpacing.sm),
                                Expanded(
                                  child: Text(
                                    'لا توجد تنبيهات مجدولة لهذه المهمة بعد.',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(color: colors.muted),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _openAddReminderSheet,
                                  icon: const Icon(Icons.add_alert_rounded),
                                  label: const Text('إضافة'),
                                ),
                              ],
                            )
                          : Column(
                              children: _reminders.map((rem) {
                                final localDt = rem.scheduledDateTimeUtc
                                    .toLocal();
                                final dateLabel = AppClock.formatLocalDate(
                                  localDt,
                                );
                                final timeLabel = TimeOfDay.fromDateTime(
                                  localDt,
                                ).format(context);
                                final isActive =
                                    rem.status == ReminderStatus.pending ||
                                    rem.status == ReminderStatus.snoozed;
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  leading: Icon(
                                    Icons.notifications_active_rounded,
                                    color: isActive
                                        ? colors.warning
                                        : colors.muted,
                                  ),
                                  title: Text(
                                    '$dateLabel • $timeLabel',
                                    textDirection: TextDirection.ltr,
                                  ),
                                  subtitle: Text(rem.status.arabicLabel),
                                  trailing: isActive
                                      ? IconButton(
                                          tooltip: 'إلغاء التنبيه',
                                          icon: Icon(
                                            Icons.close_rounded,
                                            color: colors.danger,
                                          ),
                                          onPressed: () =>
                                              _cancelReminder(rem.id),
                                        )
                                      : null,
                                );
                              }).toList(),
                            ),
                    ),
                  ],
                  const SizedBox(height: EnjazSpacing.lg),
                  SectionHeader(
                    title: 'سجل التعديلات والنشاط (${_auditLogs.length})',
                  ),
                  const SizedBox(height: EnjazSpacing.xs),
                  AppCard(
                    child: _auditLogs.isEmpty
                        ? const Text('لا توجد أحداث مسجلة.')
                        : Column(
                            children: _auditLogs
                                .map(
                                  (log) => ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    leading: Icon(
                                      Icons.history_rounded,
                                      size: 20,
                                      color: colors.primary,
                                    ),
                                    title: Text(_arabicAuditAction(log.action)),
                                    subtitle: Text(
                                      '${log.eventAt.substring(0, 16).replaceFirst('T', ' ')} UTC • ${log.source}',
                                      textDirection: TextDirection.ltr,
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                  ),
                ],
              ),
            ),
            if (task.status == TaskStatus.pending ||
                task.status == TaskStatus.inProgress)
              Padding(
                padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
                child: Row(
                  children: [
                    if (task.status == TaskStatus.pending) ...[
                      Expanded(
                        child: SecondaryButton(
                          label: 'بدء التنفيذ',
                          onPressed: () => _changeStatus(TaskStatus.inProgress),
                        ),
                      ),
                      const SizedBox(width: EnjazSpacing.sm),
                    ],
                    Expanded(
                      child: PrimaryButton(
                        label: 'تم الإنجاز',
                        icon: Icons.check_rounded,
                        onPressed: () => _changeStatus(TaskStatus.completed),
                      ),
                    ),
                  ],
                ),
              )
            else if (task.status == TaskStatus.cancelled)
              Padding(
                padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
                child: PrimaryButton(
                  label: 'إعادة تفعيل المهمة',
                  icon: Icons.restore_rounded,
                  onPressed: _reactivate,
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _arabicAuditAction(String action) {
    return switch (action) {
      'create_achievement' => 'تسجيل إنجاز مكتمل',
      'create_task' => 'إنشاء مهمة جديدة',
      'update' => 'تعديل بيانات المهمة',
      'complete' => 'إكمال المهمة',
      'cancel' => 'إلغاء المهمة',
      'reactivate' => 'إعادة تفعيل المهمة',
      'status_change' => 'تغيير حالة المهمة',
      'duplicate' => 'نسخ من مهمة سابقة',
      'pin' => 'تثبيت المهمة',
      'unpin' => 'إلغاء التثبيت',
      _ => action,
    };
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colors.muted),
        const SizedBox(width: EnjazSpacing.sm),
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.muted),
          ),
        ),
        Expanded(
          child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}
