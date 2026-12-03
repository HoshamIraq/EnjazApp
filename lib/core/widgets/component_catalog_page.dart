import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/app/theme/theme_provider.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_chips.dart';
import 'package:enjaz_app/core/widgets/enjaz_logo.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// شاشة كتالوج المكونات للتحقق من نظام التصميم (T03) بالوضعين الفاتح والداكن.
class ComponentCatalogPage extends ConsumerStatefulWidget {
  const ComponentCatalogPage({super.key});

  @override
  ConsumerState<ComponentCatalogPage> createState() =>
      _ComponentCatalogPageState();
}

class _ComponentCatalogPageState extends ConsumerState<ComponentCatalogPage> {
  int _selectedFilter = 0;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final themeMode = ref.watch(themeModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('كتالوج مكونات إنجاز'),
        actions: [
          IconAction(
            icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            tooltip: isDark ? 'تبديل للوضع الفاتح' : 'تبديل للوضع الداكن',
            onPressed: () {
              ref
                  .read(themeModeProvider.notifier)
                  .state = themeMode == ThemeMode.dark
                  ? ThemeMode.light
                  : ThemeMode.dark;
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
          children: [
            Container(
              padding: const EdgeInsets.all(EnjazSpacing.lg),
              decoration: BoxDecoration(
                gradient: colors.heroGradient,
                borderRadius: BorderRadius.circular(EnjazRadius.hero),
              ),
              child: Row(
                children: [
                  const EnjazLogo(size: 52),
                  const SizedBox(width: EnjazSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'خطوة اليوم تصنع إنجاز الغد',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(color: Colors.white),
                        ),
                        const SizedBox(height: EnjazSpacing.xxs),
                        Text(
                          'نظام التصميم الموحد لتطبيق إنجاز (RTL)',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Colors.white.withValues(alpha: 0.9),
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: EnjazSpacing.lg),
            const SectionHeader(title: 'بطاقات المؤشرات'),
            const SizedBox(height: EnjazSpacing.xs),
            BentoGrid(
              children: [
                StatCard(
                  label: 'إنجازات اليوم',
                  value: '0',
                  icon: Icons.check_circle_rounded,
                  accentColor: colors.success,
                ),
                StatCard(
                  label: 'مهام اليوم',
                  value: '0',
                  icon: Icons.today_rounded,
                  accentColor: colors.secondary,
                ),
                StatCard(
                  label: 'متأخرة',
                  value: '0',
                  icon: Icons.warning_amber_rounded,
                  accentColor: colors.warning,
                ),
                StatCard(
                  label: 'تذكيرات قادمة',
                  value: '0',
                  icon: Icons.notifications_active_rounded,
                  accentColor: colors.primary,
                ),
              ],
            ),
            const SizedBox(height: EnjazSpacing.lg),
            const SectionHeader(title: 'الأزرار'),
            const SizedBox(height: EnjazSpacing.xs),
            PrimaryButton(
              label: 'إضافة إنجاز',
              icon: Icons.add_task_rounded,
              onPressed: () {},
            ),
            const SizedBox(height: EnjazSpacing.sm),
            SecondaryButton(
              label: 'إضافة مهمة',
              icon: Icons.event_note_rounded,
              onPressed: () {},
            ),
            const SizedBox(height: EnjazSpacing.sm),
            DestructiveButton(
              label: 'إلغاء المهمة',
              icon: Icons.cancel_outlined,
              onPressed: () {},
            ),
            const SizedBox(height: EnjazSpacing.lg),
            const SectionHeader(title: 'الشارات والفلاتر'),
            const SizedBox(height: EnjazSpacing.xs),
            const Wrap(
              spacing: EnjazSpacing.xs,
              runSpacing: EnjazSpacing.xs,
              children: [
                StatusChip(status: TaskStatusUi.pending),
                StatusChip(status: TaskStatusUi.inProgress),
                StatusChip(status: TaskStatusUi.completed),
                StatusChip(status: TaskStatusUi.cancelled),
                StatusChip(status: TaskStatusUi.pending, isOverdue: true),
              ],
            ),
            const SizedBox(height: EnjazSpacing.sm),
            const Wrap(
              spacing: EnjazSpacing.xs,
              runSpacing: EnjazSpacing.xs,
              children: [
                PriorityChip(priority: TaskPriorityUi.low),
                PriorityChip(priority: TaskPriorityUi.normal),
                PriorityChip(priority: TaskPriorityUi.high),
                PriorityChip(priority: TaskPriorityUi.urgent),
              ],
            ),
            const SizedBox(height: EnjazSpacing.sm),
            Wrap(
              spacing: EnjazSpacing.xs,
              runSpacing: EnjazSpacing.xs,
              children: [
                EnjazFilterChip(
                  label: 'الكل',
                  selected: _selectedFilter == 0,
                  onSelected: (_) => setState(() => _selectedFilter = 0),
                ),
                EnjazFilterChip(
                  label: 'اليوم',
                  selected: _selectedFilter == 1,
                  onSelected: (_) => setState(() => _selectedFilter = 1),
                ),
                EnjazFilterChip(
                  label: 'المكتملة',
                  selected: _selectedFilter == 2,
                  onSelected: (_) => setState(() => _selectedFilter = 2),
                ),
              ],
            ),
            const SizedBox(height: EnjazSpacing.lg),
            const SectionHeader(title: 'شريط التقدم وهياكل التحميل'),
            const SizedBox(height: EnjazSpacing.xs),
            const AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  EnjazProgressBar(progress: 65),
                  SizedBox(height: EnjazSpacing.md),
                  LoadingSkeleton(height: 16),
                  SizedBox(height: EnjazSpacing.xs),
                  LoadingSkeleton(height: 14, width: 180),
                ],
              ),
            ),
            const SizedBox(height: EnjazSpacing.lg),
            EmptyState(
              icon: Icons.inbox_outlined,
              title: 'لا توجد عناصر بعد',
              description: 'ابدأ بإضافة أول سجل ليظهر هنا.',
              actionLabel: 'إضافة جديد',
              onAction: () {},
            ),
          ],
        ),
      ),
    );
  }
}
