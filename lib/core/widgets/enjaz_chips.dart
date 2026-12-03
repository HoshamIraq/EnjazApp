import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:flutter/material.dart';

/// حالات المهمة المعتمدة للعرض (مطابقة لـ 04_ERD و11_BUSINESS_RULES).
enum TaskStatusUi {
  pending('قيد الانتظار', Icons.schedule_rounded),
  inProgress('قيد التنفيذ', Icons.play_circle_outline_rounded),
  completed('مكتملة', Icons.check_circle_rounded),
  cancelled('ملغاة', Icons.cancel_outlined);

  const TaskStatusUi(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// أولويات المهمة المعتمدة للعرض.
enum TaskPriorityUi {
  low('منخفضة', Icons.arrow_downward_rounded),
  normal('عادية', Icons.remove_rounded),
  high('مرتفعة', Icons.arrow_upward_rounded),
  urgent('عاجلة', Icons.priority_high_rounded);

  const TaskPriorityUi(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// شارة حالة المهمة (تجمع اللون + الأيقونة + النص لضمان إمكانية الوصول).
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, this.isOverdue = false});

  final TaskStatusUi status;
  final bool isOverdue;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color fg;
    final IconData icon;
    final String label;

    if (isOverdue &&
        (status == TaskStatusUi.pending || status == TaskStatusUi.inProgress)) {
      fg = colors.warning;
      icon = Icons.warning_amber_rounded;
      label = 'متأخرة';
    } else {
      icon = status.icon;
      label = status.label;
      fg = switch (status) {
        TaskStatusUi.pending => colors.secondary,
        TaskStatusUi.inProgress => colors.primary,
        TaskStatusUi.completed => colors.success,
        TaskStatusUi.cancelled => colors.danger,
      };
    }

    return Semantics(
      label: 'الحالة: $label',
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: EnjazSpacing.sm,
          vertical: EnjazSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: fg.withValues(alpha: isDark ? 0.18 : 0.12),
          borderRadius: BorderRadius.circular(EnjazRadius.pill),
          border: Border.all(color: fg.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: EnjazSpacing.xxs),
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

/// شارة الأولوية (لون + أيقونة + نص).
class PriorityChip extends StatelessWidget {
  const PriorityChip({super.key, required this.priority});

  final TaskPriorityUi priority;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = switch (priority) {
      TaskPriorityUi.low => colors.muted,
      TaskPriorityUi.normal => colors.secondary,
      TaskPriorityUi.high => colors.warning,
      TaskPriorityUi.urgent => colors.danger,
    };

    return Semantics(
      label: 'الأولوية: ${priority.label}',
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: EnjazSpacing.sm,
          vertical: EnjazSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: fg.withValues(alpha: isDark ? 0.18 : 0.11),
          borderRadius: BorderRadius.circular(EnjazRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(priority.icon, size: 14, color: fg),
            const SizedBox(width: EnjazSpacing.xxs),
            Text(
              priority.label,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

/// شريحة تصفية تفاعلية مستديرة.
class EnjazFilterChip extends StatelessWidget {
  const EnjazFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.count,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedFg = isDark ? const Color(0xFF17182E) : Colors.white;
    final text = count == null ? label : '$label ($count)';

    return ChoiceChip(
      label: Text(text),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      selectedColor: colors.primary,
      backgroundColor: colors.surface,
      side: BorderSide(color: selected ? colors.primary : colors.border),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EnjazRadius.pill),
      ),
      labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: selected ? selectedFg : colors.text,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: EnjazSpacing.sm,
        vertical: EnjazSpacing.xs,
      ),
    );
  }
}
