import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/database/reference_repository.dart';
import 'package:enjaz_app/features/organizations/data/repositories/sqlite_organization_repository.dart';
import 'package:enjaz_app/features/reports/data/report_repository.dart';
import 'package:enjaz_app/features/reports/data/xlsx_exporter.dart';
import 'package:enjaz_app/features/tasks/data/repositories/sqlite_task_repository.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late AppDatabase db;
  late FakeAppClock clock;
  late SqliteTaskRepository taskRepo;
  late ReportRepository reportRepo;
  late int orgId;
  late int ben1;
  late int ben2;
  late int emp1;
  late int emp2;

  setUp(() async {
    db = await AppDatabase.openInMemory(factory: databaseFactoryFfiNoIsolate);
    clock = FakeAppClock(
      utc: DateTime.utc(2026, 12, 3, 9, 0),
      local: DateTime(2026, 12, 3, 12, 0),
    );
    final orgRepo = SqliteOrganizationRepository(
      db,
      clock,
      AppSettingsDao(db, clock),
    );
    final refRepo = SqliteReferenceRepository(db, clock);
    taskRepo = SqliteTaskRepository(db, clock);
    reportRepo = ReportRepository(db, clock);

    orgId = (await orgRepo.create(name: 'مؤسسة التقارير')).dataOrNull!.id;
    ben1 = (await refRepo.create(
      type: ReferenceType.beneficiary,
      organizationId: orgId,
      name: 'الجهة الأولى',
    )).dataOrNull!.id;
    ben2 = (await refRepo.create(
      type: ReferenceType.beneficiary,
      organizationId: orgId,
      name: 'الجهة الثانية',
    )).dataOrNull!.id;
    emp1 = (await refRepo.create(
      type: ReferenceType.employee,
      organizationId: orgId,
      name: 'خالد',
    )).dataOrNull!.id;
    emp2 = (await refRepo.create(
      type: ReferenceType.employee,
      organizationId: orgId,
      name: 'ليلى',
    )).dataOrNull!.id;
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'Q17 / AC13: empty period returns zero total and null rates (no division by zero)',
    () async {
      final res = await reportRepo.buildReport(
        ReportQuery(organizationId: orgId, period: ReportPeriod.currentMonth),
      );
      final stats = res.dataOrNull!;
      expect(stats.totalUniqueTasks, 0);
      expect(stats.completionRate, isNull);
      expect(stats.cancellationRate, isNull);
      expect(stats.snoozeRate, isNull);
    },
  );

  test(
    'Q16 / AC12: multi-beneficiary & multi-employee task counts uniquely as 1 total',
    () async {
      await taskRepo.createAchievement(
        CreateAchievementInput(
          organizationId: orgId,
          description: '=SUM(1,2) مراجعة شاملة',
          taskDate: '2026-12-03',
          beneficiaryIds: [ben1, ben2],
          employeeIds: [emp1, emp2],
        ),
      );

      final stats = (await reportRepo.buildReport(
        ReportQuery(organizationId: orgId, period: ReportPeriod.currentMonth),
      )).dataOrNull!;

      expect(stats.totalUniqueTasks, 1);
      expect(stats.completedCount, 1);
      expect(stats.completionRate, 100.0);
      // Breakdown counts per linked entity (sum = 2 > total 1, per R16)
      expect(stats.byBeneficiary.length, 2);
      expect(stats.byEmployee.length, 2);

      // Q18 / AC14: XLSX export sanitizes =SUM(1,2) and includes only selected columns
      final exporter = XlsxExporter(clock);
      final bytes = exporter.buildBytes(
        reportTitle: 'تقرير ديسمبر',
        organizationName: 'مؤسسة التقارير',
        stats: stats,
        columns: const [
          ReportColumn.serialNumber,
          ReportColumn.description,
          ReportColumn.beneficiaries,
        ],
        dateType: ReportDateType.taskDate,
      );
      expect(bytes, isNotEmpty);

      final decoded = Excel.decodeBytes(bytes);
      expect(decoded.tables.keys, containsAll(['التقرير', 'ملخص']));
      final reportSheet = decoded.tables['التقرير']!;
      // Row 2 is headers (0-based), Row 3 is first task
      final headerRow = reportSheet.rows[2];
      expect(headerRow.length, 3);
      expect(headerRow[1]?.value.toString(), 'مضمون المهمة');

      final dataRow = reportSheet.rows[3];
      expect(dataRow[1]?.value.toString(), "'=SUM(1,2) مراجعة شاملة");
      expect(dataRow[2]?.value.toString(), contains('الجهة الأولى'));
    },
  );
}
