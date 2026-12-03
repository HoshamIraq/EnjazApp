import 'package:enjaz_app/app/router/app_router.dart';
import 'package:enjaz_app/app/theme/enjaz_theme.dart';
import 'package:enjaz_app/app/theme/theme_provider.dart';
import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/app_database.dart';
import 'package:enjaz_app/core/database/app_settings_dao.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/core/notifications/notification_gateway.dart';
import 'package:enjaz_app/core/security/app_lock_service.dart';
import 'package:enjaz_app/features/app_lock/presentation/pages/app_lock_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = await AppDatabase.open();
  final settingsDao = AppSettingsDao(database, SystemAppClock());
  final savedTheme = await settingsDao.getString(AppSettingKeys.themeMode);
  final initialThemeMode = switch (savedTheme) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        themeModeProvider.overrideWith((ref) => initialThemeMode),
      ],
      child: const EnjazApp(),
    ),
  );
}

class EnjazApp extends ConsumerStatefulWidget {
  const EnjazApp({super.key});

  @override
  ConsumerState<EnjazApp> createState() => _EnjazAppState();
}

class _EnjazAppState extends ConsumerState<EnjazApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkLockOnResume();
    Future<void>.microtask(() async {
      try {
        await ref.read(outboxReconcilerProvider).reconcile();
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkLockOnResume();
    }
  }

  Future<void> _checkLockOnResume() async {
    final enabled = await ref.read(appLockServiceProvider).isLockEnabled();
    if (enabled && mounted) {
      ref.read(isAppLockedProvider.notifier).state = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final isLocked = ref.watch(isAppLockedProvider);

    return MaterialApp.router(
      title: 'إنجاز',
      debugShowCheckedModeBanner: false,
      theme: EnjazTheme.light(),
      darkTheme: EnjazTheme.dark(),
      themeMode: themeMode,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) {
        final content = isLocked
            ? AppLockPage(
                onUnlocked: () {
                  ref.read(isAppLockedProvider.notifier).state = false;
                },
              )
            : (child ?? const SizedBox.shrink());
        return Directionality(textDirection: TextDirection.rtl, child: content);
      },
    );
  }
}
