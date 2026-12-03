# Architecture — Flutter Offline First
## المبادئ
Flutter/Dart، SQLite/Drift مقترح، Riverpod، go_router، Clean Architecture feature-first. لا Backend ولا HTTP client ولا حساب. Domain مستقل عن Flutter/Drift قدر الإمكان؛ UI لا يستدعي SQL ولا plugin مباشرة. Repository يعيد typed Result أو exceptions موحدة مترجمة عند العرض؛ dependency injection عبر providers. استخدام async/await دون حجب UI، isolate للمهام الثقيلة كالتصدير إذا احتاج القياس.
## الهيكل
```text
lib/
  main.dart
  app/{bootstrap,router,theme,localization}/
  core/{database,errors,security,clock,notifications,files,widgets,utils}/
  features/
    onboarding/ dashboard/ organizations/ beneficiaries/ employees/
    categories/ projects/ tasks/ reminders/ calendar/ statistics/
    reports/ audit/ settings/ app_lock/ speech/ home_widget/
      data/{datasources,models,repositories}/
      domain/{entities,repositories,usecases}/
      presentation/{providers,pages,widgets}/
test/
integration_test/
android/
ios/
docs/
```
## خدمات وعقود مقترحة
`TaskRepository.create/update/complete/cancel/reactivate/duplicate/get/watchPage`; `ReferenceRepository.listActive/upsert/deactivate`; `ReminderRepository.schedule/snooze/cancel/reconcile`; `ReportRepository.query/aggregate`; `ExcelExporter.export`; `AppLockService.authenticate/verifyPin`; `Clock.nowUtc/localDate`; `NotificationGateway.schedule/cancel/listPending`; `ImageStore.stage/commit/delete`; `WidgetSnapshotService.publish`. Use cases تطبق قواعد 11 وتكتب التدقيق داخل transaction.
## تدفق البيانات
Widget → Notifier → UseCase → Repository → Drift DAO → SQLite؛ النتائج streams أو invalidation صريحة. معاملة تكتب outbox ثم scheduler يطابق قاعدة البيانات مع OS. callbacks الخلفية تدخل entrypoint آمن وتهيئة DB، لا تعتمد على provider UI حي. إن تعذر تنفيذ خلفي، route عند الفتح. حقن Clock وGateway وهميين للاختبارات.
## الحزم المقترحة (غير مثبتة الإصدارات)
flutter_riverpod، drift/drift_dev، sqlite3_flutter_libs إذا تطلب توافق النسخة، build_runner، go_router، flutter_local_notifications، timezone، flutter_timezone أو بديل، image_picker، flutter_image_compress، path_provider، local_auth، flutter_secure_storage، fl_chart، table_calendar، speech_to_text، excel أو بديل XLSX موثوق، share_plus، home_widget، intl، flutter_localizations. راجع التوافق الحالي والـ license والمنصات قبل التثبيت؛ اختر أقل حزم لازمة. لا تضف SDK تحليلات.
## بناء المنصات
حدد minimum OS وفق الحزم المعتمدة والاختبارات، لا تخترع رقم إصدار. Android manifest للإشعار والأذونات الدقيقة عند الحاجة، receiver/boot وفق الوثائق. iOS entitlements وInfo.plist للكاميرا/الميكروفون/الصوت والبصمة بحسب الاستخدام، notification categories، App Group لـWidget. بناء iOS والتوقيع يتطلب macOS/Xcode وحساب توزيع عند النشر. لا تخزن مفاتيح توقيع في git.
## الأمان
PIN hash مع salt وKDF موثوقة، حفظ المواد الحساسة في secure storage؛ rate limit محلي؛ القفل ليس تشفير DB. ملفات وصور في sandbox؛ لا تسجيل محتوى المهمة في debug logs؛ مشاركة صريحة فقط؛ لا صلاحية تخزين عامة إن لم تلزم. سياسة استبعاد النسخ الاحتياطي السحابي للنظام حيث يدعم ذلك وفق نطاق المنتج، مع اختبار فعلي. لا تعد باستعادة PIN أو البيانات.
## استمرارية البيانات
migrations versioned واختبارات upgrade؛ لا destructive migration؛ إغلاق/فتح DB آمن؛ outbox retries؛ تنظيف الصور اليتيمة والتصديرات المؤقتة دون حذف صور مرتبطة. لا نسخ احتياطي للمستخدم في النطاق الحالي.
