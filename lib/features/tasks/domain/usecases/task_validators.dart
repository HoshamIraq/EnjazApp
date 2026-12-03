import 'package:enjaz_app/core/errors/app_result.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';

/// قواعد التحقق وآلة حالات المهمة في طبقة Domain وفق 11_BUSINESS_RULES.md.
abstract final class TaskValidators {
  static final RegExp _isoDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static AppFailure? validateDescription(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return AppFailure.validation('يرجى إدخال وصف المهمة أو الإنجاز.');
    }
    if (trimmed.length > 5000) {
      return AppFailure.validation('وصف المهمة يجب ألا يتجاوز 5000 حرف.');
    }
    return null;
  }

  /// R03: جهة واحدة على الأقل إلزامياً (افتراض مؤقت D-61 قابل للتعديل من هنا).
  static AppFailure? validateBeneficiaries(List<int> ids) {
    if (ids.isEmpty) {
      return AppFailure.validation('يرجى اختيار جهة واحدة على الأقل.');
    }
    return null;
  }

  static AppFailure? validateLocalDate(String date) {
    if (!_isoDatePattern.hasMatch(date)) {
      return AppFailure.validation('صيغة التاريخ غير صالحة.');
    }
    return null;
  }

  /// R04: الإنجاز المباشر لا يقبل تاريخاً مستقبلياً.
  static AppFailure? validateAchievementDate(
    String taskDate,
    String todayLocalDate,
  ) {
    final fmtErr = validateLocalDate(taskDate);
    if (fmtErr != null) return fmtErr;
    if (taskDate.compareTo(todayLocalDate) > 0) {
      return AppFailure.validation(
        'لا يمكن تسجيل إنجاز مكتمل بتاريخ مستقبلي؛ أضفها كمهمة مستقبلية بدلاً من ذلك.',
      );
    }
    return null;
  }

  /// R07: نسبة الإنجاز لغير المكتملة 0..99 أو null؛ عند 100 اطلب إكمالاً صريحاً.
  static AppFailure? validateProgressForStatus({
    required TaskStatus status,
    required int? progress,
  }) {
    if (progress == null) {
      if (status == TaskStatus.completed) {
        return AppFailure.validation(
          'المهمة المكتملة يجب أن تكون نسبتها 100%.',
        );
      }
      return null;
    }
    if (progress < 0 || progress > 100) {
      return AppFailure.validation('نسبة الإنجاز يجب أن تكون بين 0 و 100.');
    }
    if (status != TaskStatus.completed &&
        status != TaskStatus.cancelled &&
        progress == 100) {
      return AppFailure.validation(
        'للوصول إلى 100% يرجى استخدام إجراء «تم الإنجاز» لإكمال المهمة رسمياً.',
      );
    }
    return null;
  }

  /// R06: آلة الحالات المعتمدة.
  static AppFailure? validateStatusTransition({
    required TaskStatus from,
    required TaskStatus to,
  }) {
    if (from == to) return null;
    final allowed = switch (from) {
      TaskStatus.pending => const {
        TaskStatus.inProgress,
        TaskStatus.completed,
        TaskStatus.cancelled,
      },
      TaskStatus.inProgress => const {
        TaskStatus.pending,
        TaskStatus.completed,
        TaskStatus.cancelled,
      },
      TaskStatus.cancelled => const {TaskStatus.pending},
      TaskStatus.completed => const <TaskStatus>{},
    };
    if (!allowed.contains(to)) {
      if (from == TaskStatus.completed) {
        return AppFailure.invalidTransition(
          'لا يمكن تغيير حالة مهمة مكتملة أو إعادة فتحها؛ يمكنك تعديل بياناتها فقط.',
        );
      }
      return AppFailure.invalidTransition(
        'لا يمكن الانتقال من «${from.arabicLabel}» إلى «${to.arabicLabel}».',
      );
    }
    return null;
  }
}
