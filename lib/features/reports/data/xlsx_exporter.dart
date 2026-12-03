import 'dart:io';

import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/features/reports/data/report_repository.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// الأعمدة القابلة للاختيار في تقرير Excel (10_REPORTS_ANALYTICS.md).
enum ReportColumn {
  serialNumber('تسلسل'),
  description('مضمون المهمة'),
  organization('المؤسسة'),
  beneficiaries('الجهات'),
  employees('المنفذون'),
  category('التصنيف'),
  project('المشروع'),
  taskDate('تاريخ المهمة'),
  completionDate('تاريخ الإنجاز'),
  status('الحالة'),
  priority('الأولوية'),
  progress('نسبة الإنجاز'),
  cancellationReason('سبب الإلغاء'),
  createdAt('تاريخ التسجيل');

  const ReportColumn(this.arabicHeader);
  final String arabicHeader;
}

/// مصدر تقارير XLSX محلي آمن ضد Formula Injection ودون صور أو شعار (T26 / Q18 / AC14).
class XlsxExporter {
  const XlsxExporter(this._clock);

  final AppClock _clock;

  /// تحييد أي نص يبدأ بمحرف صيغة لمنع Formula Injection في Excel/LibreOffice (Q18).
  static String sanitizeCellText(String raw) {
    if (raw.isEmpty) return '';
    final first = raw[0];
    if (first == '=' ||
        first == '+' ||
        first == '-' ||
        first == '@' ||
        first == '\t' ||
        first == '\r') {
      return "'$raw";
    }
    return raw;
  }

  String buildSafeFileName() {
    final now = _clock.nowLocal();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    return 'Enjaz_$y$m${d}_$hh$mm.xlsx';
  }

  /// توليد بايتات ملف XLSX مباشرة (مناسب للاختبارات والتصدير).
  List<int> buildBytes({
    required String reportTitle,
    required String organizationName,
    required ReportStatistics stats,
    required List<ReportColumn> columns,
    required ReportDateType dateType,
  }) {
    final excel = Excel.createExcel();
    const reportSheetName = 'التقرير';
    const summarySheetName = 'ملخص';

    final defaultSheet = excel.getDefaultSheet();
    if (defaultSheet != null && defaultSheet != reportSheetName) {
      excel.rename(defaultSheet, reportSheetName);
    }

    final sheet = excel[reportSheetName];
    sheet.isRTL = true;

    // صف العنوان
    sheet.appendRow([TextCellValue(sanitizeCellText(reportTitle))]);
    sheet.appendRow([
      TextCellValue(
        'المؤسسة: ${sanitizeCellText(organizationName)} | الفترة: ${stats.dateFrom} إلى ${stats.dateTo} | نوع التاريخ: ${dateType.arabicLabel}',
      ),
    ]);
    sheet.appendRow([]);

    // ترويسة الأعمدة المحددة فقط
    sheet.appendRow(columns.map((c) => TextCellValue(c.arabicHeader)).toList());

    // صفوف البيانات
    for (var i = 0; i < stats.tasks.length; i++) {
      final t = stats.tasks[i];
      sheet.appendRow(
        columns
            .map(
              (col) => _cellFor(
                col,
                index: i + 1,
                task: t,
                organizationName: organizationName,
              ),
            )
            .toList(),
      );
    }

    // ورقة الملخص
    final summary = excel[summarySheetName];
    summary.isRTL = true;
    summary.appendRow([TextCellValue('ملخص التقرير')]);
    summary.appendRow([
      TextCellValue('عنوان التقرير'),
      TextCellValue(sanitizeCellText(reportTitle)),
    ]);
    summary.appendRow([
      TextCellValue('المؤسسة'),
      TextCellValue(sanitizeCellText(organizationName)),
    ]);
    summary.appendRow([
      TextCellValue('الفترة'),
      TextCellValue('${stats.dateFrom} — ${stats.dateTo}'),
    ]);
    summary.appendRow([
      TextCellValue('إجمالي المهام الفريدة'),
      IntCellValue(stats.totalUniqueTasks),
    ]);
    summary.appendRow([
      TextCellValue('المكتملة'),
      IntCellValue(stats.completedCount),
    ]);
    summary.appendRow([
      TextCellValue('قيد المتابعة'),
      IntCellValue(stats.activeCount),
    ]);
    summary.appendRow([
      TextCellValue('الملغاة'),
      IntCellValue(stats.cancelledCount),
    ]);
    summary.appendRow([
      TextCellValue('المتأخرة'),
      IntCellValue(stats.overdueCount),
    ]);

    return excel.encode() ?? <int>[];
  }

  CellValue _cellFor(
    ReportColumn col, {
    required int index,
    required TaskItem task,
    required String organizationName,
  }) {
    return switch (col) {
      ReportColumn.serialNumber => IntCellValue(index),
      ReportColumn.description => TextCellValue(
        sanitizeCellText(task.description),
      ),
      ReportColumn.organization => TextCellValue(
        sanitizeCellText(organizationName),
      ),
      ReportColumn.beneficiaries => TextCellValue(
        sanitizeCellText(task.beneficiaries.map((b) => b.name).join('، ')),
      ),
      ReportColumn.employees => TextCellValue(
        sanitizeCellText(task.employees.map((e) => e.name).join('، ')),
      ),
      ReportColumn.category => TextCellValue(
        sanitizeCellText(task.categoryName ?? ''),
      ),
      ReportColumn.project => TextCellValue(
        sanitizeCellText(task.projectName ?? ''),
      ),
      ReportColumn.taskDate => TextCellValue(task.taskDate),
      ReportColumn.completionDate => TextCellValue(task.completionDate ?? ''),
      ReportColumn.status => TextCellValue(task.status.arabicLabel),
      ReportColumn.priority => TextCellValue(task.priority.arabicLabel),
      ReportColumn.progress =>
        task.progress == null
            ? TextCellValue('')
            : IntCellValue(task.progress!),
      ReportColumn.cancellationReason => TextCellValue(
        sanitizeCellText(task.cancellationReason ?? ''),
      ),
      ReportColumn.createdAt => TextCellValue(task.createdAt.substring(0, 10)),
    };
  }

  Future<Result<File>> exportToTempFile({
    required String reportTitle,
    required String organizationName,
    required ReportStatistics stats,
    required List<ReportColumn> columns,
    required ReportDateType dateType,
    Directory? directoryOverride,
  }) async {
    if (columns.isEmpty) {
      return Failure(
        AppFailure.validation('يرجى تحديد عمود واحد على الأقل للتصدير.'),
      );
    }
    try {
      final bytes = buildBytes(
        reportTitle: reportTitle,
        organizationName: organizationName,
        stats: stats,
        columns: columns,
        dateType: dateType,
      );
      final dir = directoryOverride ?? await getTemporaryDirectory();
      final outFile = File(p.join(dir.path, buildSafeFileName()));
      await outFile.writeAsBytes(bytes, flush: true);
      return Success(outFile);
    } on FileSystemException {
      return Failure(
        AppFailure.storage(
          'تعذر إنشاء ملف التقرير؛ يرجى التحقق من توفر مساحة تخزين كافية.',
        ),
      );
    } catch (_) {
      return Failure(
        AppFailure.storage('حدث خطأ غير متوقع أثناء تصدير ملف Excel.'),
      );
    }
  }
}
