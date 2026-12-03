import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_chips.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// بطاقة المهمة الموحدة المستلهمة مباشرة من التصميم المرجعي ودليل 05_UI_UX_DESIGN.
class TaskCard extends ConsumerWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onTap,
    this.onComplete,
    this.onTogglePin,
    this.onEdit,
    this.onDuplicate,
    this.onCancel,
    this.onReactivate,
  });

  final TaskItem task;
  final VoidCallback onTap;
  final VoidCallback? onComplete;
  final VoidCallback? onTogglePin;
  final VoidCallback? onEdit;
  final VoidCallback? onDuplicate;
  final VoidCallback? onCancel;
  final VoidCallback? onReactivate;

  Color _priorityStripeColor(EnjazColors colors) {
    if (task.status == TaskStatus.completed) return colors.success;
    if (task.status == TaskStatus.cancelled) return colors.muted;
    return switch (task.priority) {
      TaskPriority.urgent => colors.danger,
      TaskPriority.high => colors.warning,
      TaskPriority.normal => colors.secondary,
      TaskPriority.low => colors.border,
    };
  }

  String _beneficiariesSummary() {
    if (task.beneficiaries.isEmpty) return 'بلا جهة';
    final first = task.beneficiaries.first.name;
    final extra = task.beneficiaries.length - 1;
    return extra > 0 ? '$first +$extra' : first;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.enjazColors;
    final today = ref.watch(appClockProvider).todayLocalDate();
    final overdue = task.isOverdue(today);
    final isActive =
        task.status == TaskStatus.pending ||
        task.status == TaskStatus.inProgress;
    final isDone = task.status == TaskStatus.completed;

    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // شريط الأولوية الملون البارز على الحافة اليمنى (في RTL)
            Container(
              width: 6,
              decoration: BoxDecoration(
                color: _priorityStripeColor(colors),
                borderRadius: const BorderRadiusDirectional.only(
                  topStart: Radius.circular(EnjazRadius.card),
                  bottomStart: Radius.circular(EnjazRadius.card),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  EnjazSpacing.sm,
                  EnjazSpacing.md,
                  EnjazSpacing.md,
                  EnjazSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // مربع إكمال المهمة المستدير (مثل المرجع 01 و02)
                        InkWell(
                          onTap: isActive ? onComplete : null,
                          borderRadius: BorderRadius.circular(8),
                          child: AnimatedContainer(
                            duration: EnjazDurations.effective(
                              context,
                              EnjazDurations.fast,
                            ),
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: isDone
                                  ? colors.success
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: isDone ? colors.success : colors.muted,
                                width: 1.8,
                              ),
                            ),
                            child: isDone
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(width: EnjazSpacing.sm),
                        Expanded(
                          child: Text(
                            task.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: isDone ? colors.muted : colors.text,
                                  decoration:
                                      task.status == TaskStatus.cancelled
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                          ),
                        ),
                        if (onTogglePin != null)
                          IconAction(
                            icon: task.isPinned
                                ? Icons.push_pin_rounded
                                : Icons.push_pin_outlined,
                            tooltip: task.isPinned
                                ? 'إلغاء التثبيت'
                                : 'تثبيت المهمة',
                            color: task.isPinned
                                ? colors.primary
                                : colors.muted,
                            onPressed: onTogglePin,
                          ),
                        PopupMenuButton<String>(
                          tooltip: 'خيارات المهمة',
                          onSelected: (value) {
                            switch (value) {
                              case 'details':
                                onTap();
                              case 'edit':
                                onEdit?.call();
                              case 'duplicate':
                                onDuplicate?.call();
                              case 'cancel':
                                onCancel?.call();
                              case 'reactivate':
                                onReactivate?.call();
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem(
                              value: 'details',
                              child: Text('التفاصيل'),
                            ),
                            if (onEdit != null)
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('تعديل'),
                              ),
                            if (onDuplicate != null)
                              const PopupMenuItem(
                                value: 'duplicate',
                                child: Text('نسخ المهمة'),
                              ),
                            if (isActive && onCancel != null)
                              const PopupMenuItem(
                                value: 'cancel',
                                child: Text('إلغاء المهمة'),
                              ),
                            if (task.status == TaskStatus.cancelled &&
                                onReactivate != null)
                              const PopupMenuItem(
                                value: 'reactivate',
                                child: Text('إعادة التفعيل'),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: EnjazSpacing.xs),
                    Wrap(
                      spacing: EnjazSpacing.xs,
                      runSpacing: EnjazSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusChip(status: task.status.ui, isOverdue: overdue),
                        PriorityChip(priority: task.priority.ui),
                        if (task.attachment != null)
                          Icon(
                            Icons.image_outlined,
                            size: 16,
                            color: colors.muted,
                          ),
                        if (task.activeReminderCount > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.notifications_active_outlined,
                                size: 16,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '${task.activeReminderCount}',
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(color: colors.primary),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: EnjazSpacing.sm),
                    Row(
                      children: [
                        Icon(
                          Icons.groups_outlined,
                          size: 15,
                          color: colors.muted,
                        ),
                        const SizedBox(width: EnjazSpacing.xxs),
                        Expanded(
                          child: Text(
                            _beneficiariesSummary(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        const SizedBox(width: EnjazSpacing.xs),
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 14,
                          color: overdue ? colors.warning : colors.muted,
                        ),
                        const SizedBox(width: EnjazSpacing.xxs),
                        Text(
                          task.taskDate,
                          textDirection: TextDirection.ltr,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: overdue ? colors.warning : colors.muted,
                                fontWeight: overdue
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                              ),
                        ),
                      ],
                    ),
                    if (task.progress != null &&
                        task.status != TaskStatus.completed) ...[
                      const SizedBox(height: EnjazSpacing.xs),
                      EnjazProgressBar(progress: task.progress!),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
