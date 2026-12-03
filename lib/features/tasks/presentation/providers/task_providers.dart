import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/database_provider.dart';
import 'package:enjaz_app/features/tasks/data/repositories/sqlite_task_repository.dart';
import 'package:enjaz_app/features/tasks/domain/repositories/task_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return SqliteTaskRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(appClockProvider),
  );
});

/// عداد إشعار التحديث الصريح لقوائم المهام واللوحة والتقويم والإحصاءات.
final tasksRefreshTickProvider = StateProvider<int>((ref) => 0);
