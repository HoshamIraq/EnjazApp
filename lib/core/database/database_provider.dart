import 'package:enjaz_app/core/database/app_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// مزود قاعدة البيانات المركزية؛ يتم تهيئته في bootstrap قبل تشغيل التطبيق.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError(
    'يجب تجاوز appDatabaseProvider داخل ProviderScope عند التهيئة.',
  );
});
