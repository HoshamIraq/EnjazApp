import 'dart:math' as math;

import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/widgets/enjaz_artwork.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_chips.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:enjaz_app/features/reports/data/report_repository.dart';
import 'package:enjaz_app/features/reports/data/xlsx_exporter.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:enjaz_app/features/tasks/presentation/providers/task_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// شاشة التقارير والإحصاءات (شاشة 10 الإحصائيات + شاشة 11 منشئ وتصدير تقرير XLSX).
class ReportsHubPage extends ConsumerStatefulWidget {
  const ReportsHubPage({super.key});

  @override
  ConsumerState<ReportsHubPage> createState() => _ReportsHubPageState();
}

class _ReportsHubPageState extends ConsumerState<ReportsHubPage> {
  final _titleCtrl = TextEditingController(text: 'تقرير الإنجازات والمهام');
  ReportPeriod _period = ReportPeriod.currentMonth;
  ReportDateType _dateType = ReportDateType.taskDate;
  final Set<ReportColumn> _selectedColumns = {
    ReportColumn.serialNumber,
    ReportColumn.description,
    ReportColumn.beneficiaries,
    ReportColumn.employees,
    ReportColumn.taskDate,
    ReportColumn.completionDate,
    ReportColumn.status,
    ReportColumn.priority,
  };

  ReportStatistics? _stats;
  bool _loading = true;
  bool _exporting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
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

    final res = await ref
        .read(reportRepositoryProvider)
        .buildReport(
          ReportQuery(
            organizationId: orgId,
            period: _period,
            dateType: _dateType,
          ),
        );
    if (!mounted) return;
    res.when(
      success: (s) => setState(() {
        _stats = s;
        _loading = false;
      }),
      failure: (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
    );
  }

  Future<void> _exportXlsx() async {
    final stats = _stats;
    final org = ref.read(currentOrganizationProvider);
    if (stats == null || org == null) return;
    if (_selectedColumns.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى تحديد عمود واحد على الأقل.')),
      );
      return;
    }

    setState(() => _exporting = true);
    final exporter = XlsxExporter(ref.read(appClockProvider));
    final orderedCols = ReportColumn.values
        .where(_selectedColumns.contains)
        .toList();
    final res = await exporter.exportToTempFile(
      reportTitle: _titleCtrl.text.trim().isEmpty
          ? 'تقرير إنجاز'
          : _titleCtrl.text.trim(),
      organizationName: org.name,
      stats: stats,
      columns: orderedCols,
      dateType: _dateType,
    );

    if (!mounted) return;
    setState(() => _exporting = false);

    await res.when(
      success: (file) async {
        const shareChannel = MethodChannel('com.enjaz.enjaz_app/share');
        try {
          await shareChannel.invokeMethod<void>('shareFile', {
            'path': file.path,
            'subject': _titleCtrl.text.trim(),
          });
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('تم إنشاء ملف Excel بنجاح في التخزين المؤقت.'),
              ),
            );
          }
        }
      },
      failure: (f) async {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(f.message)));
      },
    );
  }

  /// بناء بيانات آخر 7 أيام الفعلية للرسم الخطي المساحي (مثل شاشة التقارير في المرجع).
  ({List<String> labels, List<int> values}) _buildLast7DaysSeries(
    List<TaskItem> tasks,
  ) {
    const weekdayShort = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
    final today = AppClock.parseLocalDate(
      ref.read(appClockProvider).todayLocalDate(),
    );
    final labels = <String>[];
    final values = <int>[];
    for (var offset = 6; offset >= 0; offset--) {
      final d = DateTime(today.year, today.month, today.day - offset);
      final key = AppClock.formatLocalDate(d);
      labels.add(weekdayShort[d.weekday - 1]);
      final count = tasks
          .where((t) => t.taskDate == key || t.completionDate == key)
          .length;
      values.add(count);
    }
    return (labels: labels, values: values);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentOrganizationIdProvider, (_, _) => _load());
    ref.listen(tasksRefreshTickProvider, (_, _) => _load());

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('التقارير والإحصائيات'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'الإحصائيات'),
              Tab(text: 'منشئ تقرير Excel'),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: EnjazSpacing.pagePadding,
                    vertical: EnjazSpacing.xxs,
                  ),
                  children:
                      [
                        ReportPeriod.today,
                        ReportPeriod.yesterday,
                        ReportPeriod.currentWeek,
                        ReportPeriod.currentMonth,
                        ReportPeriod.currentYear,
                      ].map((p) {
                        return Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: EnjazSpacing.xs,
                          ),
                          child: EnjazFilterChip(
                            label: p.arabicLabel,
                            selected: _period == p,
                            onSelected: (_) {
                              setState(() => _period = p);
                              _load();
                            },
                          ),
                        );
                      }).toList(),
                ),
              ),
              Expanded(
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.all(EnjazSpacing.pagePadding),
                        child: LoadingSkeleton(height: 160),
                      )
                    : _error != null
                    ? ErrorState(message: _error!, onRetry: _load)
                    : TabBarView(
                        children: [
                          _buildStatisticsTab(context),
                          _buildReportBuilderTab(context),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatisticsTab(BuildContext context) {
    final colors = context.enjazColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final stats = _stats;
    if (stats == null || stats.totalUniqueTasks == 0) {
      return const EmptyState(
        icon: Icons.bar_chart_rounded,
        title: 'لا توجد بيانات في هذه الفترة',
        description:
            'سجّل إنجازات أو مهام ضمن الفترة المحددة لعرض الإحصاءات والنسب.',
      );
    }

    final completionPct = stats.completionRate!.toStringAsFixed(0);
    final cancelPct = stats.cancellationRate!.toStringAsFixed(0);
    final trend = _buildLast7DaysSeries(stats.tasks);

    return ListView(
      padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
      children: [
        // بطاقتان باستيل علويتان (المكتملة أخضر + الإجمالية أزرق — مثل المرجع 01)
        BentoGrid(
          children: [
            AppCard(
              backgroundColor: colors.success.withValues(
                alpha: isDark ? 0.16 : 0.11,
              ),
              borderColor: colors.success.withValues(alpha: 0.28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'المكتملة',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const Spacer(),
                      Icon(Icons.check_circle_rounded, color: colors.success),
                    ],
                  ),
                  const SizedBox(height: EnjazSpacing.xs),
                  Text(
                    '${stats.completedCount}',
                    style: Theme.of(
                      context,
                    ).textTheme.displaySmall?.copyWith(color: colors.success),
                  ),
                  Text(
                    '↑ $completionPct%',
                    style: Theme.of(
                      context,
                    ).textTheme.labelMedium?.copyWith(color: colors.success),
                  ),
                ],
              ),
            ),
            AppCard(
              backgroundColor: colors.secondary.withValues(
                alpha: isDark ? 0.16 : 0.11,
              ),
              borderColor: colors.secondary.withValues(alpha: 0.28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'الإجمالية',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const Spacer(),
                      Icon(Icons.assignment_rounded, color: colors.secondary),
                    ],
                  ),
                  const SizedBox(height: EnjazSpacing.xs),
                  Text(
                    '${stats.totalUniqueTasks}',
                    style: Theme.of(
                      context,
                    ).textTheme.displaySmall?.copyWith(color: colors.secondary),
                  ),
                  Text(
                    _period.arabicLabel,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: EnjazSpacing.md),

        // مخطط تقدم المهام خلال آخر 7 أيام (مثل المرجع 01)
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'تقدم المهام (آخر 7 أيام)',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: EnjazSpacing.sm),
              SevenDayTrendChart(labels: trend.labels, values: trend.values),
            ],
          ),
        ),
        const SizedBox(height: EnjazSpacing.md),

        // مخطط Donut لتوزيع الحالات
        AppCard(
          child: Row(
            children: [
              SizedBox(
                width: 118,
                height: 118,
                child: CustomPaint(
                  painter: _DonutChartPainter(
                    completed: stats.completedCount,
                    active: stats.activeCount,
                    cancelled: stats.cancelledCount,
                    completedColor: colors.success,
                    activeColor: colors.secondary,
                    cancelledColor: colors.danger,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${stats.totalUniqueTasks}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          'مهمة',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: EnjazSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'توزيع المهام حسب الحالة',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: EnjazSpacing.xs),
                    _legendRow(
                      context,
                      colors.success,
                      'مكتملة (${stats.completedCount} • $completionPct%)',
                    ),
                    _legendRow(
                      context,
                      colors.secondary,
                      'قيد المتابعة (${stats.activeCount})',
                    ),
                    _legendRow(
                      context,
                      colors.danger,
                      'ملغاة (${stats.cancelledCount} • $cancelPct%)',
                    ),
                    const Divider(height: 16),
                    Text(
                      'المهام المؤجلة: ${stats.snoozedUniqueTasksCount} • المتأخرة: ${stats.overdueCount}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (stats.byBeneficiary.isNotEmpty) ...[
          const SizedBox(height: EnjazSpacing.lg),
          const SectionHeader(title: 'التفصيل حسب الجهات'),
          const SizedBox(height: EnjazSpacing.xs),
          AppCard(
            child: Column(
              children: stats.byBeneficiary
                  .take(8)
                  .map(
                    (b) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              b.isActive ? b.name : '${b.name} (موقوف)',
                            ),
                          ),
                          Text(
                            '${b.count}',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(color: colors.primary),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
        if (stats.byEmployee.isNotEmpty) ...[
          const SizedBox(height: EnjazSpacing.lg),
          const SectionHeader(title: 'التفصيل حسب الكادر'),
          const SizedBox(height: EnjazSpacing.xs),
          AppCard(
            child: Column(
              children: stats.byEmployee
                  .take(8)
                  .map(
                    (e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              e.isActive ? e.name : '${e.name} (موقوف)',
                            ),
                          ),
                          Text(
                            '${e.count}',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(color: colors.secondary),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReportBuilderTab(BuildContext context) {
    final colors = context.enjazColors;
    final stats = _stats;
    final count = stats?.totalUniqueTasks ?? 0;

    return ListView(
      padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
      children: [
        TextField(
          controller: _titleCtrl,
          decoration: const InputDecoration(
            labelText: 'عنوان التقرير (بدون شعار)',
          ),
        ),
        const SizedBox(height: EnjazSpacing.md),
        DropdownButtonFormField<ReportDateType>(
          initialValue: _dateType,
          decoration: const InputDecoration(labelText: 'نوع التاريخ المعتمد'),
          items: ReportDateType.values
              .map(
                (t) => DropdownMenuItem(value: t, child: Text(t.arabicLabel)),
              )
              .toList(),
          onChanged: (v) {
            if (v == null) return;
            setState(() => _dateType = v);
            _load();
          },
        ),
        const SizedBox(height: EnjazSpacing.md),
        SectionHeader(
          title: 'الأعمدة المختارة (${_selectedColumns.length})',
          actionLabel: _selectedColumns.length == ReportColumn.values.length
              ? 'إلغاء الكل'
              : 'تحديد الكل',
          onAction: () {
            setState(() {
              if (_selectedColumns.length == ReportColumn.values.length) {
                _selectedColumns.clear();
              } else {
                _selectedColumns.addAll(ReportColumn.values);
              }
            });
          },
        ),
        Wrap(
          spacing: EnjazSpacing.xs,
          runSpacing: EnjazSpacing.xs,
          children: ReportColumn.values.map((col) {
            final selected = _selectedColumns.contains(col);
            return EnjazFilterChip(
              label: col.arabicHeader,
              selected: selected,
              onSelected: (v) {
                setState(() {
                  if (v) {
                    _selectedColumns.add(col);
                  } else {
                    _selectedColumns.remove(col);
                  }
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: EnjazSpacing.md),
        AppCard(
          child: Row(
            children: [
              Icon(Icons.table_chart_outlined, color: colors.primary),
              const SizedBox(width: EnjazSpacing.sm),
              Expanded(
                child: Text(
                  'عدد السجلات المطابقة: $count مهمة (لا تُضمَّن الصور في التقرير).',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: EnjazSpacing.lg),
        PrimaryButton(
          label: 'تصدير ومشاركة Excel (.xlsx)',
          icon: Icons.file_download_outlined,
          isLoading: _exporting,
          onPressed: count == 0 ? null : _exportXlsx,
        ),
      ],
    );
  }

  Widget _legendRow(BuildContext context, Color color, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  _DonutChartPainter({
    required this.completed,
    required this.active,
    required this.cancelled,
    required this.completedColor,
    required this.activeColor,
    required this.cancelledColor,
  });

  final int completed;
  final int active;
  final int cancelled;
  final Color completedColor;
  final Color activeColor;
  final Color cancelledColor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = completed + active + cancelled;
    if (total == 0) return;

    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: math.min(size.width, size.height) / 2 - 10,
    );
    const strokeWidth = 16.0;
    var startAngle = -math.pi / 2;

    void drawSlice(int value, Color color) {
      if (value == 0) return;
      final sweep = (value / total) * 2 * math.pi;
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += sweep;
    }

    drawSlice(completed, completedColor);
    drawSlice(active, activeColor);
    drawSlice(cancelled, cancelledColor);
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.completed != completed ||
        oldDelegate.active != active ||
        oldDelegate.cancelled != cancelled;
  }
}
