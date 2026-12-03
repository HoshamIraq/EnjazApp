import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/core/database/reference_repository.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/core/widgets/reference_multi_picker_sheet.dart';
import 'package:enjaz_app/features/organizations/data/repositories/sqlite_organization_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late AppDatabase db;
  late FakeAppClock clock;
  late SqliteOrganizationRepository orgRepo;
  late SqliteReferenceRepository refRepo;

  setUp(() async {
    db = await AppDatabase.openInMemory(factory: databaseFactoryFfiNoIsolate);
    clock = FakeAppClock(utc: DateTime.utc(2026, 12, 3, 10, 0));
    orgRepo = SqliteOrganizationRepository(
      db,
      clock,
      AppSettingsDao(db, clock),
    );
    refRepo = SqliteReferenceRepository(db, clock);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'T07/T08: enforces organization isolation across all 4 reference types',
    () async {
      final orgA = (await orgRepo.create(name: 'مؤسسة أ')).dataOrNull!;
      final orgB = (await orgRepo.create(name: 'مؤسسة ب')).dataOrNull!;

      for (final type in ReferenceType.values) {
        final itemA = (await refRepo.create(
          type: type,
          organizationId: orgA.id,
          name: 'عنصر مشترك',
          description: type.supportsDescription ? 'وصف مشروع' : null,
        )).dataOrNull!;

        // Same name allowed in Org B because organizations are isolated
        final itemB = await refRepo.create(
          type: type,
          organizationId: orgB.id,
          name: 'عنصر مشترك',
        );
        expect(itemB.isSuccess, isTrue);

        // Duplicate in same org rejected
        final dupA = await refRepo.create(
          type: type,
          organizationId: orgA.id,
          name: 'عنصر مشترك',
        );
        expect(dupA.isFailure, isTrue);
        expect(dupA.failureOrNull?.code, AppErrorCode.conflict);

        // Updating Org A item with Org B context fails
        final crossUpdate = await refRepo.update(
          type: type,
          id: itemA.id,
          organizationId: orgB.id,
          name: 'تعديل متجاوز',
        );
        expect(crossUpdate.isFailure, isTrue);
        expect(crossUpdate.failureOrNull?.code, AppErrorCode.notFound);
      }
    },
  );

  test(
    'Q05: deactivating employee hides from active list but keeps historical lookup',
    () async {
      final org = (await orgRepo.create(name: 'مؤسسة العمل')).dataOrNull!;
      final emp = (await refRepo.create(
        type: ReferenceType.employee,
        organizationId: org.id,
        name: 'أحمد علي',
      )).dataOrNull!;

      final deactivated = await refRepo.setActive(
        type: ReferenceType.employee,
        id: emp.id,
        organizationId: org.id,
        isActive: false,
      );
      expect(deactivated.isSuccess, isTrue);
      expect(deactivated.dataOrNull?.isActive, isFalse);

      final activeOnly = await refRepo.list(
        type: ReferenceType.employee,
        organizationId: org.id,
        isActive: true,
      );
      expect(activeOnly.dataOrNull, isEmpty);

      final historical = await refRepo.listByIds(
        type: ReferenceType.employee,
        ids: [emp.id],
      );
      expect(historical.dataOrNull?.length, 1);
      expect(historical.dataOrNull?.first.name, 'أحمد علي');
      expect(historical.dataOrNull?.first.isActive, isFalse);
    },
  );

  testWidgets('T07: multi-picker inline add preserves existing selections', (
    tester,
  ) async {
    final org = (await orgRepo.create(name: 'مؤسسة أ')).dataOrNull!;
    final existing = (await refRepo.create(
      type: ReferenceType.beneficiary,
      organizationId: org.id,
      name: 'قسم الصيانة',
    )).dataOrNull!;

    List<int>? picked;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appClockProvider.overrideWithValue(clock),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  picked = await ReferenceMultiPickerSheet.show(
                    context,
                    type: ReferenceType.beneficiary,
                    organizationId: org.id,
                    initialSelectedIds: [existing.id],
                  );
                },
                child: const Text('اختيار'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('اختيار'));
    await tester.pumpAndSettle();

    // Add new beneficiary inline
    await tester.tap(find.text('إضافة جديد'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'قسم الجودة');
    await tester.tap(find.text('إضافة'));
    await tester.pumpAndSettle();

    // Both existing and newly created are selected -> تأكيد (2)
    expect(find.text('تأكيد (2)'), findsOneWidget);
    await tester.tap(find.text('تأكيد (2)'));
    await tester.pumpAndSettle();

    expect(picked?.length, 2);
    expect(picked, contains(existing.id));
  });
}
