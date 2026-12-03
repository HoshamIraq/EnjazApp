import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_chips.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:enjaz_app/features/reminders/data/repositories/reminder_repository.dart';
import 'package:enjaz_app/features/tasks/presentation/pages/task_detail_page.dart';
import 'package:enjaz_app/features/tasks/presentation/providers/task_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// شاشة 08 — التذكيرات: تبويبات القادمة والمثبتة والسابقة مع خيارات التأجيل والإكمال.
class RemindersPage extends ConsumerStatefulWidget {
  const RemindersPage({super.key});

  @override
  ConsumerState<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends ConsumerState<RemindersPage> {
  ReminderTab _tab = ReminderTab.upcoming;
  List<ReminderItem> _items = const [];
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
        .read(reminderRepositoryProvider)
        .listForOrganization(orgId, tab: _tab);
    if (!mounted) return;
    res.when(
      success: (list) => setState(() {
        _items = list;
        _loading = false;
      }),
      failure: (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
    );
  }

  Future<void> _showSnoozePicker(ReminderItem item) async {
    final nowUtc = ref.read(appClockProvider).nowUtc();
    final presets = <(String, Duration)>[
      ('5 دقائق', const Duration(minutes: 5)),
      ('15 دقيقة', const Duration(minutes: 15)),
      ('30 دقيقة', const Duration(minutes: 30)),
      ('ساعة واحدة', const Duration(hours: 1)),
      ('3 ساعات', const Duration(hours: 3)),
      ('غداً في نفس الوقت', const Duration(days: 1)),
    ];

    final chosen = await AppSheet.show<Duration>(
      context,
      builder: (ctx) {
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
              Text('تأجيل التذكير', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: EnjazSpacing.sm),
              ...presets.map(
                (p) => ListTile(
                  leading: const Icon(Icons.snooze_rounded),
                  title: Text(p.$1),
                  onTap: () => Navigator.of(ctx).pop(p.$2),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (chosen == null || !mounted) return;
    final res = await ref
        .read(reminderRepositoryProvider)
        .snoozeReminder(
          reminderId: item.id,
          newScheduledAtUtc: nowUtc.add(chosen),
          actionKey: 'ui_${item.id}_${nowUtc.microsecondsSinceEpoch}',
          expectedRevision: item.revision,
        );
    if (!mounted) return;
    res.when(
      success: (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تأجيل التذكير بنجاح.')),
        );
        _load();
      },
      failure: (f) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(f.message))),
    );
  }

  Future<void> _completeTask(ReminderItem item) async {
    final orgId = ref.read(currentOrganizationIdProvider);
    if (orgId == null) return;
    final res = await ref
        .read(taskRepositoryProvider)
        .completeTask(taskId: item.taskId, organizationId: orgId);
    if (!mounted) return;
    res.when(
      success: (_) {
        ref.read(tasksRefreshTickProvider.notifier).state++;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إكمال المهمة وإلغاء تذكيراتها.')),
        );
        _load();
      },
      failure: (f) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(f.message))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    ref.listen(currentOrganizationIdProvider, (_, _) => _load());
    ref.listen(tasksRefreshTickProvider, (_, _) => _load());

    return Scaffold(
      appBar: AppBar(title: const Text('التذكيرات')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: EnjazSpacing.pagePadding,
                vertical: EnjazSpacing.xs,
              ),
              child: Row(
                children: [
                  EnjazFilterChip(
                    label: 'القادمة',
                    selected: _tab == ReminderTab.upcoming,
                    onSelected: (_) {
                      setState(() => _tab = ReminderTab.upcoming);
                      _load();
                    },
                  ),
                  const SizedBox(width: EnjazSpacing.xs),
                  EnjazFilterChip(
                    label: 'المثبتة',
                    selected: _tab == ReminderTab.pinned,
                    onSelected: (_) {
                      setState(() => _tab = ReminderTab.pinned);
                      _load();
                    },
                  ),
                  const SizedBox(width: EnjazSpacing.xs),
                  EnjazFilterChip(
                    label: 'السابقة',
                    selected: _tab == ReminderTab.past,
                    onSelected: (_) {
                      setState(() => _tab = ReminderTab.past);
                      _load();
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.all(EnjazSpacing.pagePadding),
                      child: LoadingSkeleton(height: 92),
                    )
                  : _error != null
                  ? ErrorState(message: _error!, onRetry: _load)
                  : _items.isEmpty
                  ? const EmptyState(
                      icon: Icons.notifications_none_rounded,
                      title: 'لا توجد تذكيرات',
                      description:
                          'أضف تذكيراً من تفاصيل أي مهمة نشطة ليظهر هنا.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: EnjazSpacing.sm),
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        final localTime = item.scheduledDateTimeUtc
                            .toLocal()
                            .toString()
                            .substring(0, 16);
                        final isActive =
                            item.status == ReminderStatus.pending ||
                            item.status == ReminderStatus.snoozed;
                        return AppCard(
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    TaskDetailPage(taskId: item.taskId),
                              ),
                            );
                            await _load();
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.notifications_active_rounded,
                                    size: 18,
                                    color: colors.primary,
                                  ),
                                  const SizedBox(width: EnjazSpacing.xs),
                                  Expanded(
                                    child: Text(
                                      item.taskDescription,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                  ),
                                  PriorityChip(priority: item.taskPriority.ui),
                                ],
                              ),
                              const SizedBox(height: EnjazSpacing.xs),
                              Row(
                                children: [
                                  Text(
                                    localTime,
                                    textDirection: TextDirection.ltr,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                  if (item.snoozeCount > 0) ...[
                                    const SizedBox(width: EnjazSpacing.sm),
                                    Text(
                                      'أُجّل ${item.snoozeCount} مرة',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: colors.warning),
                                    ),
                                  ],
                                ],
                              ),
                              if (isActive) ...[
                                const SizedBox(height: EnjazSpacing.xs),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => _showSnoozePicker(item),
                                      icon: const Icon(
                                        Icons.snooze_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('تأجيل'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _completeTask(item),
                                      icon: Icon(
                                        Icons.check_circle_outline,
                                        size: 18,
                                        color: colors.success,
                                      ),
                                      label: Text(
                                        'إكمال',
                                        style: TextStyle(color: colors.success),
                                      ),
                                    ),
                                    IconAction(
                                      icon: item.isPinned
                                          ? Icons.push_pin_rounded
                                          : Icons.push_pin_outlined,
                                      tooltip: 'تثبيت',
                                      color: item.isPinned
                                          ? colors.primary
                                          : colors.muted,
                                      onPressed: () async {
                                        await ref
                                            .read(reminderRepositoryProvider)
                                            .togglePin(item.id, !item.isPinned);
                                        await _load();
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
