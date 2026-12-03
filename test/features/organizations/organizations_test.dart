import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/features/organizations/data/repositories/sqlite_organization_repository.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:enjaz_app/features/organizations/presentation/widgets/organization_switcher_sheet.dart';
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
  late SqliteOrganizationRepository repo;

  setUp(() async {
    db = await AppDatabase.openInMemory(factory: databaseFactoryFfiNoIsolate);
    clock = FakeAppClock(utc: DateTime.utc(2026, 12, 3, 10, 0));
    final settings = AppSettingsDao(db, clock);
    repo = SqliteOrganizationRepository(db, clock, settings);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'creates first organization and auto-sets it as current context',
    () async {
      final created = await repo.create(name: 'مؤسسة النور');
      expect(created.isSuccess, isTrue);
      final org = created.dataOrNull!;

      final cur = await repo.getCurrentOrganizationId();
      expect(cur.dataOrNull, org.id);
    },
  );

  test('rejects duplicate normalized Arabic organization names', () async {
    await repo.create(name: 'إدارة الأعمال');
    final dup = await repo.create(name: 'ادارة الاعمال');
    expect(dup.isFailure, isTrue);
    expect(dup.failureOrNull?.code, AppErrorCode.conflict);
  });

  test(
    'prevents deactivating last active org and auto-switches when multiple exist',
    () async {
      final first = (await repo.create(name: 'مؤسسة أ')).dataOrNull!;

      final blocked = await repo.setActive(id: first.id, isActive: false);
      expect(blocked.isFailure, isTrue);
      expect(blocked.failureOrNull?.code, AppErrorCode.validation);

      final second = (await repo.create(name: 'مؤسسة ب')).dataOrNull!;
      final deactivated = await repo.setActive(id: first.id, isActive: false);
      expect(deactivated.isSuccess, isTrue);
      expect(deactivated.dataOrNull?.isActive, isFalse);

      final cur = await repo.getCurrentOrganizationId();
      expect(cur.dataOrNull, second.id);
    },
  );

  testWidgets(
    'Q28: switching organization with unsaved draft prompts confirmation',
    (tester) async {
      final org1 = (await repo.create(name: 'مؤسسة أ')).dataOrNull!;
      await repo.create(name: 'مؤسسة ب');
      await repo.setCurrentOrganizationId(org1.id);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appClockProvider.overrideWithValue(clock),
        ],
      );
      addTearDown(container.dispose);

      container.read(hasUnsavedDraftProvider.notifier).state = true;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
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
                  onPressed: () => OrganizationSwitcherSheet.show(context),
                  child: const Text('تبديل'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('تبديل'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('مؤسسة ب'));
      await tester.pumpAndSettle();

      // Confirmation dialog appears because hasUnsavedDraftProvider == true
      expect(find.text('تبديل المؤسسة'), findsOneWidget);
      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();

      // Still on org1
      expect(container.read(currentOrganizationIdProvider), org1.id);
    },
  );
}
