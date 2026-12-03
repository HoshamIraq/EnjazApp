import 'package:sqflite/sqflite.dart';

/// رموز الأخطاء الموحدة عبر طبقتي Domain وData.
enum AppErrorCode {
  validation,
  notFound,
  conflict,
  crossOrganization,
  invalidTransition,
  storage,
  permissionDenied,
  unexpected,
}

/// خطأ مهيكَل برسالة عربية واضحة قابلة للعرض للمستخدم دون تسريب تفاصيل تقنية.
class AppFailure implements Exception {
  const AppFailure({required this.code, required this.message});

  final AppErrorCode code;
  final String message;

  factory AppFailure.validation(String message) =>
      AppFailure(code: AppErrorCode.validation, message: message);

  factory AppFailure.notFound(String message) =>
      AppFailure(code: AppErrorCode.notFound, message: message);

  factory AppFailure.conflict(String message) =>
      AppFailure(code: AppErrorCode.conflict, message: message);

  factory AppFailure.crossOrganization([
    String message = 'لا يمكن ربط بيانات من مؤسسة أخرى.',
  ]) => AppFailure(code: AppErrorCode.crossOrganization, message: message);

  factory AppFailure.invalidTransition(String message) =>
      AppFailure(code: AppErrorCode.invalidTransition, message: message);

  factory AppFailure.storage([
    String message = 'تعذر حفظ البيانات في التخزين المحلي.',
  ]) => AppFailure(code: AppErrorCode.storage, message: message);

  factory AppFailure.permissionDenied(String message) =>
      AppFailure(code: AppErrorCode.permissionDenied, message: message);

  factory AppFailure.fromDatabaseException(DatabaseException e) {
    final text = e.toString();
    if (text.contains('CROSS_ORG_BENEFICIARY') ||
        text.contains('CROSS_ORG_EMPLOYEE') ||
        text.contains('TASK_ORG_IMMUTABLE')) {
      return AppFailure.crossOrganization();
    }
    if (e.isUniqueConstraintError()) {
      return AppFailure.conflict('هذا السجل موجود مسبقاً بنفس الاسم.');
    }
    if (text.contains('FOREIGN KEY constraint failed')) {
      return AppFailure.conflict(
        'لا يمكن إتمام العملية لوجود ارتباطات أو عدم تطابق المؤسسة.',
      );
    }
    if (text.contains('SQLITE_FULL') ||
        text.contains('database or disk is full')) {
      return AppFailure.storage(
        'مساحة التخزين ممتلئة؛ يرجى تفريغ مساحة وإعادة المحاولة.',
      );
    }
    return const AppFailure(
      code: AppErrorCode.storage,
      message: 'حدث خطأ أثناء الوصول إلى قاعدة البيانات المحلية.',
    );
  }

  @override
  String toString() => 'AppFailure($code: $message)';
}

/// نتيجة موحدة (Success / Failure) بدلاً من رمي استثناءات غير متوقعة في الواجهة.
sealed class Result<T> {
  const Result();

  bool get isSuccess => this is Success<T>;
  bool get isFailure => this is Failure<T>;

  T? get dataOrNull => switch (this) {
    Success<T>(:final data) => data,
    Failure<T>() => null,
  };

  AppFailure? get failureOrNull => switch (this) {
    Success<T>() => null,
    Failure<T>(:final failure) => failure,
  };

  R when<R>({
    required R Function(T data) success,
    required R Function(AppFailure failure) failure,
  }) {
    return switch (this) {
      Success<T>(:final data) => success(data),
      Failure<T>(failure: final f) => failure(f),
    };
  }
}

final class Success<T> extends Result<T> {
  const Success(this.data);
  final T data;
}

final class Failure<T> extends Result<T> {
  const Failure(this.failure);
  final AppFailure failure;
}
