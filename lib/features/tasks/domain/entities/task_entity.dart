import 'package:enjaz_app/core/database/reference_repository.dart';
import 'package:enjaz_app/core/widgets/enjaz_chips.dart';
import 'package:flutter/foundation.dart';

enum TaskStatus {
  pending('pending', 'قيد الانتظار'),
  inProgress('in_progress', 'قيد التنفيذ'),
  completed('completed', 'مكتملة'),
  cancelled('cancelled', 'ملغاة');

  const TaskStatus(this.dbValue, this.arabicLabel);

  final String dbValue;
  final String arabicLabel;

  TaskStatusUi get ui => switch (this) {
    TaskStatus.pending => TaskStatusUi.pending,
    TaskStatus.inProgress => TaskStatusUi.inProgress,
    TaskStatus.completed => TaskStatusUi.completed,
    TaskStatus.cancelled => TaskStatusUi.cancelled,
  };

  static TaskStatus fromDb(String value) =>
      TaskStatus.values.firstWhere((e) => e.dbValue == value);
}

enum TaskPriority {
  low('low', 'منخفضة', 1),
  normal('normal', 'عادية', 2),
  high('high', 'مرتفعة', 3),
  urgent('urgent', 'عاجلة', 4);

  const TaskPriority(this.dbValue, this.arabicLabel, this.weight);

  final String dbValue;
  final String arabicLabel;
  final int weight;

  TaskPriorityUi get ui => switch (this) {
    TaskPriority.low => TaskPriorityUi.low,
    TaskPriority.normal => TaskPriorityUi.normal,
    TaskPriority.high => TaskPriorityUi.high,
    TaskPriority.urgent => TaskPriorityUi.urgent,
  };

  static TaskPriority fromDb(String value) =>
      TaskPriority.values.firstWhere((e) => e.dbValue == value);
}

enum TaskSort { newest, oldest, priorityHighToLow }

enum TaskQuickFilter {
  all,
  today,
  upcoming,
  inProgress,
  completed,
  cancelled,
  overdue,
  pinned,
}

@immutable
class TaskAttachmentInfo {
  const TaskAttachmentInfo({
    required this.taskId,
    required this.relativePath,
    required this.mimeType,
    required this.bytes,
    required this.createdAt,
  });

  final int taskId;
  final String relativePath;
  final String mimeType;
  final int bytes;
  final String createdAt;
}

@immutable
class TaskItem {
  const TaskItem({
    required this.id,
    required this.organizationId,
    required this.description,
    this.categoryId,
    this.categoryName,
    this.projectId,
    this.projectName,
    required this.taskDate,
    required this.status,
    required this.priority,
    this.progress,
    required this.isPinned,
    this.completionDate,
    this.completedAt,
    this.cancelledAt,
    this.cancellationReason,
    required this.createdAt,
    required this.updatedAt,
    this.recurrenceRuleId,
    this.occurrenceKey,
    this.beneficiaries = const [],
    this.employees = const [],
    this.attachment,
    this.activeReminderCount = 0,
  });

  final int id;
  final int organizationId;
  final String description;
  final int? categoryId;
  final String? categoryName;
  final int? projectId;
  final String? projectName;
  final String taskDate;
  final TaskStatus status;
  final TaskPriority priority;
  final int? progress;
  final bool isPinned;
  final String? completionDate;
  final String? completedAt;
  final String? cancelledAt;
  final String? cancellationReason;
  final String createdAt;
  final String updatedAt;
  final int? recurrenceRuleId;
  final String? occurrenceKey;
  final List<ReferenceItem> beneficiaries;
  final List<ReferenceItem> employees;
  final TaskAttachmentInfo? attachment;
  final int activeReminderCount;

  /// R08: التأخر صفة محسوبة للحالة النشطة عندما يكون تاريخ المهمة قبل اليوم المحلي.
  bool isOverdue(String todayLocalDate) {
    final isActive =
        status == TaskStatus.pending || status == TaskStatus.inProgress;
    return isActive && taskDate.compareTo(todayLocalDate) < 0;
  }

  Map<String, Object?> toAuditMap() => {
    'description': description,
    'category_id': categoryId,
    'project_id': projectId,
    'task_date': taskDate,
    'status': status.dbValue,
    'priority': priority.dbValue,
    'progress': progress,
    'is_pinned': isPinned,
    'completion_date': completionDate,
    'cancellation_reason': cancellationReason,
    'beneficiary_ids': beneficiaries.map((b) => b.id).toList(),
    'employee_ids': employees.map((e) => e.id).toList(),
  };
}

@immutable
class TaskAuditEntry {
  const TaskAuditEntry({
    required this.id,
    required this.taskId,
    required this.action,
    this.beforeJson,
    this.afterJson,
    required this.eventAt,
    required this.source,
  });

  final int id;
  final int taskId;
  final String action;
  final String? beforeJson;
  final String? afterJson;
  final String eventAt;
  final String source;
}

@immutable
class TaskStatusHistoryEntry {
  const TaskStatusHistoryEntry({
    required this.id,
    required this.taskId,
    this.fromStatus,
    required this.toStatus,
    required this.eventAt,
    this.reason,
    required this.source,
  });

  final int id;
  final int taskId;
  final String? fromStatus;
  final String toStatus;
  final String eventAt;
  final String? reason;
  final String source;
}

@immutable
class TaskQueryFilter {
  const TaskQueryFilter({
    required this.organizationId,
    this.quickFilter = TaskQuickFilter.all,
    this.searchQuery,
    this.beneficiaryIds = const [],
    this.employeeIds = const [],
    this.categoryId,
    this.projectId,
    this.status,
    this.priority,
    this.dateFrom,
    this.dateTo,
    this.pinnedOnly = false,
    this.sort = TaskSort.newest,
    this.page = 0,
    this.pageSize = 30,
  });

  final int organizationId;
  final TaskQuickFilter quickFilter;
  final String? searchQuery;
  final List<int> beneficiaryIds;
  final List<int> employeeIds;
  final int? categoryId;
  final int? projectId;
  final TaskStatus? status;
  final TaskPriority? priority;
  final String? dateFrom;
  final String? dateTo;
  final bool pinnedOnly;
  final TaskSort sort;
  final int page;
  final int pageSize;

  TaskQueryFilter copyWith({
    TaskQuickFilter? quickFilter,
    String? searchQuery,
    List<int>? beneficiaryIds,
    List<int>? employeeIds,
    int? categoryId,
    bool clearCategory = false,
    int? projectId,
    bool clearProject = false,
    TaskStatus? status,
    bool clearStatus = false,
    TaskPriority? priority,
    bool clearPriority = false,
    String? dateFrom,
    bool clearDateFrom = false,
    String? dateTo,
    bool clearDateTo = false,
    bool? pinnedOnly,
    TaskSort? sort,
    int? page,
    int? pageSize,
  }) {
    return TaskQueryFilter(
      organizationId: organizationId,
      quickFilter: quickFilter ?? this.quickFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      beneficiaryIds: beneficiaryIds ?? this.beneficiaryIds,
      employeeIds: employeeIds ?? this.employeeIds,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      projectId: clearProject ? null : (projectId ?? this.projectId),
      status: clearStatus ? null : (status ?? this.status),
      priority: clearPriority ? null : (priority ?? this.priority),
      dateFrom: clearDateFrom ? null : (dateFrom ?? this.dateFrom),
      dateTo: clearDateTo ? null : (dateTo ?? this.dateTo),
      pinnedOnly: pinnedOnly ?? this.pinnedOnly,
      sort: sort ?? this.sort,
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
    );
  }
}

@immutable
class CreateAchievementInput {
  const CreateAchievementInput({
    required this.organizationId,
    required this.description,
    required this.taskDate,
    required this.beneficiaryIds,
    this.employeeIds = const [],
    this.categoryId,
    this.projectId,
    this.priority = TaskPriority.normal,
    this.isPinned = false,
    this.source = 'ui',
  });

  final int organizationId;
  final String description;
  final String taskDate;
  final List<int> beneficiaryIds;
  final List<int> employeeIds;
  final int? categoryId;
  final int? projectId;
  final TaskPriority priority;
  final bool isPinned;
  final String source;
}

@immutable
class CreateFutureTaskInput {
  const CreateFutureTaskInput({
    required this.organizationId,
    required this.description,
    required this.taskDate,
    required this.beneficiaryIds,
    this.employeeIds = const [],
    this.categoryId,
    this.projectId,
    this.priority = TaskPriority.normal,
    this.progress,
    this.isPinned = false,
    this.source = 'ui',
  });

  final int organizationId;
  final String description;
  final String taskDate;
  final List<int> beneficiaryIds;
  final List<int> employeeIds;
  final int? categoryId;
  final int? projectId;
  final TaskPriority priority;
  final int? progress;
  final bool isPinned;
  final String source;
}

@immutable
class UpdateTaskInput {
  const UpdateTaskInput({
    required this.taskId,
    required this.organizationId,
    required this.description,
    required this.taskDate,
    required this.beneficiaryIds,
    this.employeeIds = const [],
    this.categoryId,
    this.projectId,
    this.priority = TaskPriority.normal,
    this.progress,
    this.isPinned = false,
    this.source = 'ui',
  });

  final int taskId;
  final int organizationId;
  final String description;
  final String taskDate;
  final List<int> beneficiaryIds;
  final List<int> employeeIds;
  final int? categoryId;
  final int? projectId;
  final TaskPriority priority;
  final int? progress;
  final bool isPinned;
  final String source;
}

@immutable
class DuplicateTaskResult {
  const DuplicateTaskResult({
    required this.task,
    required this.skippedInactiveNames,
  });

  final TaskItem task;
  final List<String> skippedInactiveNames;
}
