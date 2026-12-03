import 'package:enjaz_app/app/router/app_routes.dart';
import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/app/theme/theme_provider.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/database/factory_reset_service.dart';
import 'package:enjaz_app/core/security/app_lock_service.dart';
import 'package:enjaz_app/core/widgets/enjaz_artwork.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_chips.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:enjaz_app/features/tasks/presentation/providers/task_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// شاشة 18 — الإعدادات بتصميم مطابق للمرجع مع بانر الجبال الهادئة وأيقونات ملونة وضبط المصنع.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _lockEnabled = false;
  bool _hideNotifContent = true;
  bool _morningSummary = false;
  bool _eveningSummary = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final lockSvc = ref.read(appLockServiceProvider);
    final settings = ref.read(appSettingsDaoProvider);
    final lock = await lockSvc.isLockEnabled();
    final hide = await settings.getBool(
      AppSettingKeys.hideNotificationContentOnLock,
    );
    final morning = await settings.getBool('summary_morning_enabled');
    final evening = await settings.getBool('summary_evening_enabled');
    if (!mounted) return;
    setState(() {
      _lockEnabled = lock;
      _hideNotifContent = hide ?? true;
      _morningSummary = morning ?? false;
      _eveningSummary = evening ?? false;
    });
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    ref.read(themeModeProvider.notifier).state = mode;
    await ref
        .read(appSettingsDaoProvider)
        .setValue(AppSettingKeys.themeMode, mode.name);
  }

  Future<void> _togglePinLock(bool enable) async {
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => _PinPromptDialog(
        title: enable ? 'تفعيل قفل التطبيق' : 'تعطيل قفل التطبيق',
        subtitle: enable
            ? 'أدخل رمز قفل من 4 إلى 6 أرقام. تنبيه: لا يوجد حساب استعادة في حال نسيان الرمز.'
            : 'أدخل رمز القفل الحالي لتأكيد التعطيل.',
      ),
    );
    if (pin == null || !mounted) return;

    final svc = ref.read(appLockServiceProvider);
    final res = enable ? await svc.enablePin(pin) : await svc.disablePin(pin);
    if (!mounted) return;
    res.when(
      success: (_) {
        setState(() => _lockEnabled = enable);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              enable ? 'تم تفعيل قفل التطبيق.' : 'تم تعطيل قفل التطبيق.',
            ),
          ),
        );
      },
      failure: (f) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(f.message))),
    );
  }

  Future<void> _openFactoryResetSheet() async {
    final selected = <FactoryResetTable>{};
    var wiping = false;

    final wipedFullReset = await AppSheet.show<bool>(
      context,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final colors = ctx.enjazColors;
            final allSelected =
                selected.length == FactoryResetTable.values.length;

            void toggleAll(bool? value) {
              setModalState(() {
                if (value == true) {
                  selected.addAll(FactoryResetTable.values);
                } else {
                  selected.clear();
                }
              });
            }

            void toggleOne(FactoryResetTable table, bool? value) {
              setModalState(() {
                if (table == FactoryResetTable.organizations) {
                  if (value == true) {
                    selected.addAll(FactoryResetTable.values);
                  } else {
                    selected.remove(FactoryResetTable.organizations);
                  }
                } else {
                  if (value == true) {
                    selected.add(table);
                  } else {
                    selected.remove(table);
                    selected.remove(FactoryResetTable.organizations);
                  }
                }
              });
            }

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.82,
              ),
              child: Padding(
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
                        _badgeIcon(Icons.restart_alt_rounded, colors.danger),
                        const SizedBox(width: EnjazSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ضبط المصنع وتصفير البيانات',
                                style: Theme.of(ctx).textTheme.titleMedium,
                              ),
                              Text(
                                'حدد الجداول التي تريد مسح بياناتها نهائياً',
                                style: Theme.of(ctx).textTheme.bodySmall
                                    ?.copyWith(color: colors.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: EnjazSpacing.sm),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      activeColor: colors.danger,
                      title: Text(
                        'تحديد الكل',
                        style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      value: allSelected,
                      onChanged: wiping ? null : toggleAll,
                    ),
                    const Divider(height: 8),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: FactoryResetTable.values.map((table) {
                          final isChecked = selected.contains(table);
                          return CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            activeColor: colors.danger,
                            secondary: Icon(
                              table.icon,
                              size: 20,
                              color: isChecked ? colors.danger : colors.muted,
                            ),
                            title: Text(table.arabicLabel),
                            subtitle: Text(
                              table.subtitle,
                              style: Theme.of(ctx).textTheme.bodySmall
                                  ?.copyWith(color: colors.muted),
                            ),
                            value: isChecked,
                            onChanged: wiping
                                ? null
                                : (v) => toggleOne(table, v),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: EnjazSpacing.md),
                    DestructiveButton(
                      label: selected.isEmpty
                          ? 'اختر جدولاً واحداً على الأقل'
                          : 'تصفير البيانات (${selected.length})',
                      icon: Icons.delete_forever_rounded,
                      isLoading: wiping,
                      onPressed: selected.isEmpty
                          ? null
                          : () async {
                              final names = selected
                                  .map((t) => '• ${t.arabicLabel}')
                                  .join('\n');
                              final confirmed = await ConfirmDialog.show(
                                ctx,
                                title: 'التأكيد الأخير — تصفير البيانات',
                                message:
                                    'سيتم مسح البيانات التالية نهائياً ولا يمكن استرجاعها:\n\n$names\n\nهل تريد المتابعة؟',
                                confirmLabel: 'تصفير البيانات نهائياً',
                                isDestructive: true,
                              );
                              if (!confirmed || !ctx.mounted) return;

                              setModalState(() => wiping = true);
                              final res = await ref
                                  .read(factoryResetServiceProvider)
                                  .wipeTables(Set.of(selected));
                              if (!ctx.mounted) return;
                              res.when(
                                success: (fullReset) =>
                                    Navigator.of(ctx).pop(fullReset),
                                failure: (f) {
                                  setModalState(() => wiping = false);
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(content: Text(f.message)),
                                  );
                                },
                              );
                            },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (wipedFullReset == null || !mounted) return;
    ref.read(tasksRefreshTickProvider.notifier).state++;
    await ref.read(organizationContextProvider.notifier).refresh();
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تصفير البيانات المحددة بنجاح.')),
    );
    if (wipedFullReset) {
      context.go(AppRoutes.onboarding);
    }
  }

  Widget _badgeIcon(IconData icon, Color color) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // بانر الإعدادات الهادئ (مستوحى من شاشة الإعدادات في المرجع 01)
            const SettingsLandscapeBanner(height: 112),
            Padding(
              padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(title: 'المظهر'),
                  const SizedBox(height: EnjazSpacing.xs),
                  AppCard(
                    child: Row(
                      children: [
                        _badgeIcon(Icons.palette_outlined, colors.primary),
                        const SizedBox(width: EnjazSpacing.sm),
                        Expanded(
                          child: Wrap(
                            spacing: EnjazSpacing.xs,
                            runSpacing: EnjazSpacing.xs,
                            children: [
                              EnjazFilterChip(
                                label: 'حسب النظام',
                                selected: themeMode == ThemeMode.system,
                                onSelected: (_) =>
                                    _setThemeMode(ThemeMode.system),
                              ),
                              EnjazFilterChip(
                                label: 'فاتح',
                                selected: themeMode == ThemeMode.light,
                                onSelected: (_) =>
                                    _setThemeMode(ThemeMode.light),
                              ),
                              EnjazFilterChip(
                                label: 'داكن',
                                selected: themeMode == ThemeMode.dark,
                                onSelected: (_) =>
                                    _setThemeMode(ThemeMode.dark),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: EnjazSpacing.lg),
                  const SectionHeader(title: 'الأمان والخصوصية'),
                  const SizedBox(height: EnjazSpacing.xs),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        SwitchListTile(
                          secondary: _badgeIcon(
                            Icons.lock_outline_rounded,
                            colors.warning,
                          ),
                          title: const Text('الأمان (قفل التطبيق)'),
                          subtitle: const Text(
                            'حماية التطبيق برمز PIN عند الفتح.',
                          ),
                          value: _lockEnabled,
                          activeThumbColor: colors.primary,
                          onChanged: _togglePinLock,
                        ),
                        const Divider(),
                        SwitchListTile(
                          secondary: _badgeIcon(
                            Icons.visibility_off_outlined,
                            colors.accent,
                          ),
                          title: const Text('إخفاء تفاصيل الإشعار عند القفل'),
                          subtitle: const Text(
                            'يعرض تنبيهاً عاماً دون تفاصيل المهمة.',
                          ),
                          value: _hideNotifContent,
                          activeThumbColor: colors.primary,
                          onChanged: (v) async {
                            setState(() => _hideNotifContent = v);
                            await ref
                                .read(appSettingsDaoProvider)
                                .setValue(
                                  AppSettingKeys.hideNotificationContentOnLock,
                                  v,
                                );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: EnjazSpacing.lg),
                  const SectionHeader(title: 'التذكيرات والملخصات'),
                  const SizedBox(height: EnjazSpacing.xs),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        SwitchListTile(
                          secondary: _badgeIcon(
                            Icons.wb_sunny_outlined,
                            colors.warning,
                          ),
                          title: const Text('الملخص الصباحي (08:00)'),
                          subtitle: const Text(
                            'تذكير يومي بمراجعة مهام اليوم.',
                          ),
                          value: _morningSummary,
                          activeThumbColor: colors.primary,
                          onChanged: (v) async {
                            setState(() => _morningSummary = v);
                            await ref
                                .read(appSettingsDaoProvider)
                                .setValue('summary_morning_enabled', v);
                          },
                        ),
                        const Divider(),
                        SwitchListTile(
                          secondary: _badgeIcon(
                            Icons.nights_stay_outlined,
                            colors.secondary,
                          ),
                          title: const Text('الملخص المسائي (21:00)'),
                          subtitle: const Text(
                            'تذكير بمراجعة حصيلة إنجازات اليوم.',
                          ),
                          value: _eveningSummary,
                          activeThumbColor: colors.primary,
                          onChanged: (v) async {
                            setState(() => _eveningSummary = v);
                            await ref
                                .read(appSettingsDaoProvider)
                                .setValue('summary_evening_enabled', v);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: EnjazSpacing.lg),
                  const SectionHeader(title: 'إدارة البيانات'),
                  const SizedBox(height: EnjazSpacing.xs),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      leading: _badgeIcon(
                        Icons.restart_alt_rounded,
                        colors.danger,
                      ),
                      title: Text(
                        'ضبط المصنع',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: colors.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: const Text(
                        'تحديد جداول البيانات لتصفيرها ومسحها نهائياً.',
                      ),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: colors.danger,
                      ),
                      onTap: _openFactoryResetSheet,
                    ),
                  ),
                  const SizedBox(height: EnjazSpacing.lg),
                  const SectionHeader(title: 'حول التطبيق'),
                  const SizedBox(height: EnjazSpacing.xs),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _badgeIcon(
                              Icons.info_outline_rounded,
                              colors.primary,
                            ),
                            const SizedBox(width: EnjazSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'إنجاز — ENJAZ',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                  Text(
                                    'الإصدار 1.0.0',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(color: colors.muted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        Text(
                          'تم تطوير هذا التطبيق من خلال المطور هشام العارضي',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: EnjazSpacing.xs),
                        Row(
                          children: [
                            Icon(
                              Icons.email_outlined,
                              size: 18,
                              color: colors.primary,
                            ),
                            const SizedBox(width: EnjazSpacing.xs),
                            Expanded(
                              child: SelectableText(
                                'للتواصل: hosham.kufa.57@gmail.com',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: colors.primary),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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

class _PinPromptDialog extends StatefulWidget {
  const _PinPromptDialog({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  State<_PinPromptDialog> createState() => _PinPromptDialogState();
}

class _PinPromptDialogState extends State<_PinPromptDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.subtitle),
          const SizedBox(height: EnjazSpacing.sm),
          TextField(
            controller: _ctrl,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'رمز PIN'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: const Text('تأكيد'),
        ),
      ],
    );
  }
}
