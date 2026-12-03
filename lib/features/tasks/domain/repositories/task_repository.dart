import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';

/// عقد مستودع المهام والإنجازات وفق 08_ARCHITECTURE و11_BUSINESS_RULES.
abstract class TaskRepository {
  Future<Result<TaskItem>> createAchievement(CreateAchievementInput input);

  Future<Result<TaskItem>> createFutureTask(CreateFutureTaskInput input);

  Future<Result<TaskItem>> updateTask(UpdateTaskInput input);

  Future<Result<TaskItem>> changeStatus({
    required int taskId,
    required int organizationId,
    required TaskStatus newStatus,
    String source = 'ui',
  });

  Future<Result<TaskItem>> completeTask({
    required int taskId,
    required int organizationId,
    String source = 'ui',
  });

  Future<Result<TaskItem>> cancelTask({
    required int taskId,
    required int organizationId,
    String? reason,
    String source = 'ui',
  });

  Future<Result<TaskItem>> reactivateTask({
    required int taskId,
    required int organizationId,
    String source = 'ui',
  });

  Future<Result<DuplicateTaskResult>> duplicateTask({
    required int taskId,
    required int organizationId,
    String source = 'ui',
  });

  Future<Result<TaskItem>> togglePin({
    required int taskId,
    required int organizationId,
    required bool isPinned,
    String source = 'ui',
  });

  Future<Result<TaskItem?>> getById(int taskId, {required int organizationId});

  Future<Result<List<TaskItem>>> listPage(TaskQueryFilter filter);

  Future<Result<List<TaskAuditEntry>>> listAuditLogs(int taskId);

  Future<Result<List<TaskStatusHistoryEntry>>> listStatusHistory(int taskId);
}
