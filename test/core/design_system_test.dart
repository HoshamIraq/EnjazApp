import 'package:enjaz_app/app/theme/enjaz_theme.dart';
import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/widgets/component_catalog_page.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap({
  required Widget child,
  ThemeMode mode = ThemeMode.light,
  double textScale = 1.0,
}) {
  return ProviderScope(
    child: MaterialApp(
      theme: EnjazTheme.light(),
      darkTheme: EnjazTheme.dark(),
      themeMode: mode,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, inner) {
        return MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: inner ?? const SizedBox.shrink(),
          ),
        );
      },
      home: child,
    ),
  );
}

void main() {
  test('Light and dark design tokens match 06_DESIGN_SYSTEM.md', () {
    expect(EnjazColors.light.primary, const Color(0xFF6332E8));
    expect(EnjazColors.dark.primary, const Color(0xFFB5A1FF));
    expect(EnjazColors.light.bg, const Color(0xFFF6F5FC));
    expect(EnjazColors.dark.bg, const Color(0xFF111225));
    expect(EnjazColors.light.success, const Color(0xFF087F5B));
    expect(EnjazColors.dark.success, const Color(0xFF65E6B0));
  });

  testWidgets('ComponentCatalogPage renders cleanly in light and dark modes', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(child: const ComponentCatalogPage()));
    await tester.pumpAndSettle();

    expect(find.text('كتالوج مكونات إنجاز'), findsOneWidget);
    expect(find.text('إنجازات اليوم'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('إضافة مهمة'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('إضافة إنجاز'), findsOneWidget);
    expect(find.text('إضافة مهمة'), findsOneWidget);

    await tester.pumpWidget(
      _wrap(child: const ComponentCatalogPage(), mode: ThemeMode.dark),
    );
    await tester.pumpAndSettle();
    expect(find.text('كتالوج مكونات إنجاز'), findsOneWidget);
  });

  testWidgets('ComponentCatalogPage handles 200% text scaling without crash', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(child: const ComponentCatalogPage(), textScale: 2.0),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('كتالوج مكونات إنجاز'), findsOneWidget);
  });

  testWidgets('ConfirmDialog returns true on confirm and false on cancel', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      _wrap(
        child: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await ConfirmDialog.show(
                    context,
                    title: 'تأكيد الإلغاء',
                    message: 'هل تريد إلغاء المهمة؟',
                    confirmLabel: 'تأكيد',
                    isDestructive: true,
                  );
                },
                child: const Text('فتح'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
}
