import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/core/security/app_lock_service.dart';
import 'package:enjaz_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  testWidgets(
    'Q01: First run opens onboarding in Arabic RTL then reaches 5-tab shell',
    (tester) async {
      final db = await AppDatabase.openInMemory(
        factory: databaseFactoryFfiNoIsolate,
      );
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            secretKeyStoreProvider.overrideWithValue(InMemorySecretKeyStore()),
          ],
          child: const EnjazApp(),
        ),
      );
      await tester.pumpAndSettle();

      final directionality = tester.widget<Directionality>(
        find.byType(Directionality).first,
      );
      expect(directionality.textDirection, TextDirection.rtl);

      // Step 1: Welcome
      expect(find.text('كل إنجاز يستحق التوثيق'), findsOneWidget);
      await tester.tap(find.text('ابدأ الآن'));
      await tester.pumpAndSettle();

      // Step 2: Create first organization
      await tester.enterText(
        find.byType(TextFormField).first,
        'إدارة العمليات',
      );
      await tester.tap(find.text('حفظ والمتابعة'));
      await tester.pumpAndSettle();

      // Step 3: Notifications intro -> finish
      expect(find.text('تفعيل التنبيهات والتذكيرات'), findsOneWidget);
      await tester.tap(find.text('البدء باستخدام إنجاز'));
      await tester.pumpAndSettle();

      // Reached main shell with 5 tabs
      final navBar = find.byType(NavigationBar);
      expect(navBar, findsOneWidget);
      expect(
        find.descendant(of: navBar, matching: find.text('الرئيسية')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('المهام')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('التقويم')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('التقارير')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('المزيد')),
        findsOneWidget,
      );
    },
  );
}
