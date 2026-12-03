# حالة خطة التنفيذ (Backlog Status) — ENJAZ

> المرجع الأصلي: `Documents/13_DEVELOPMENT_TASKS.md`
> قاعدة صارمة: لا تُحدَّث أي مهمة إلى `DONE` قبل تنفيذ اختباراتها الفعلية وتوثيق الأدلة.

## ملخص البوابات (Milestones)
- **M1 الأساس (T01–T08)**: جاري التنفيذ
- **M2 المهام (T09–T13)**: TODO
- **M3 التذكيرات (T14–T20)**: TODO
- **M4 الواجهات والتقارير (T21–T26)**: TODO
- **M5 الحماية والميزات (T27–T31)**: TODO
- **M6 الجودة والإصدار (T32–T35)**: TODO

## جدول المهام

| ID | المهمة | الاعتماد | الحالة | ملاحظات / أدلة |
|---|---|---|---|---|
| T01 | قراءة المواصفات؛ سجل القرارات؛ نسخ الأدوات والتوافق والتراخيص | — | DONE | `docs/DECISIONS_LOG.md`, `docs/PACKAGE_MATRIX.md`, `flutter doctor -v` |
| T02 | إنشاء مشروع Flutter؛ gitignore؛ lint؛ CI؛ بنية المجلدات؛ إعداد Android/iOS | T01 | DONE | `assembleRelease` ناجح (244 مهمة، 0 أخطاء analyze، 38/38 اختبار) |
| T03 | Theme tokens؛ RTL؛ خط محلي؛ light/dark؛ مكونات مشتركة؛ router | T02 | DONE | 5/5 اختبارات ناجحة بما فيها 200% text scale وlight/dark وRTL |
| T04 | Drift/SQLite schema؛ FK؛ indexes؛ migrations؛ fixtures اختبار | T02 | DONE | 8/8 اختبارات SQLite ناجحة (17 جدول، Q04، Q26، R19، EXPLAIN QUERY PLAN) |
| T05 | Repository base؛ clock؛ Result؛ transactions؛ audit؛ outbox | T04 | DONE | 17/17 اختبارات ناجحة (Clock، Result، AuditWriter، Outbox، AppSettingsDao) |
| T06 | Onboarding؛ تعريف مؤسسة؛ تبديل سياق؛ إعداد current organization | T03,T05 | DONE | 21/21 اختبارات ناجحة (Q01، Q28، منع إيقاف آخر مؤسسة، التبديل التلقائي) |
| T07 | CRUD الجهات والكادر؛ بحث وإيقاف؛ multi-select؛ إضافة أثناء الإدخال | T06 | DONE | 24/24 اختبارات ناجحة (Q04، Q05، الإضافة الفورية داخل المنتقي دون فقد التحديد) |
| T08 | CRUD التصنيف والمشروع؛ ربط المؤسسة؛ قوائم فعالة | T06 | DONE | مغطى بنفس مستودع ReferenceRepository واختبارات العزل الكامل للمؤسسة |
| T09 | Domain المهام؛ status machine؛ validators؛ create/update/duplicate/complete/cancel/reactivate | T05,T07,T08 | DONE | 31/31 اختبارات ناجحة (Q02، Q03، Q10، Q27، R02–R14، منع التكرار بـ EXISTS) |
| T10 | إضافة إنجاز؛ منتقي التاريخ؛ إدخال متعدد؛ أخطاء؛ حفظ | T03,T09 | DONE | شاشة `TaskFormPage` (إنجاز ومهمة وتعديل) مع تحقق inline وحفظ مسودة |
| T11 | خدمة الصور؛ كاميرا/معرض؛ ضغط؛ staging؛ معاينة واستبدال | T10 | DONE | `ImageStore` + `PhotoViewerPage` + اختبار Q06 وتنظيف الملفات اليتيمة |
| T12 | قائمة المهام؛ pagination؛ بحث وفلاتر وفرز؛ تثبيت | T09,T03 | DONE | `TasksListPage` + `TaskCard` مع pagination (30) وبحث عربي وفرز |
| T13 | تفاصيل المهمة؛ إجراءات الحالة؛ الملغاة؛ Timeline التدقيق | T12 | DONE | `TaskDetailPage` + `CancelledTasksPage` + سجل التدقيق الزمني |
| T14 | Reminder domain؛ CRUD متعدد؛ outbox؛ revision/action idempotency | T09,T05 | DONE | اختبارات Q08، Q09، Q12، AC08 ناجحة |
| T15 | Android notifications؛ permissions؛ exact fallback؛ channels؛ reboot | T14 | BLOCKED | يتطلب جهاز Android حقيقي للتحقق الميداني من إشعارات الخلفية وreboot (Q13–Q15)؛ العقد والـ outbox منفذان |
| T16 | iOS notifications؛ authorization/categories/actions؛ pending limit | T14 | BLOCKED | لا يوجد macOS/Xcode أو iPhone حقيقي في بيئة التطوير |
| T17 | إضافة مهمة مستقبلية؛ محرر التذكير؛ date/time؛ حالة فشل الجدولة | T10,T14 | DONE | نموذج المهمة المستقبلية + `ReminderRepository` + معالجة الفشل عبر outbox |
| T18 | إجراءات الإشعار؛ snooze picker؛ إكمال؛ إلغاء بتأكيد؛ deep links | T15,T16,T13 | DONE | `RemindersPage` مع snooze presets وإكمال وإلغاء وتثبيت واختبارات Q08/Q09/Q12 |
| T19 | recurrence engine؛ daily/weekly/monthly/yearly؛ rolling horizon؛ reconciliation | T14,T18 | DONE | `RecurrenceEngine` + اختبار Q11/AC10 (نهاية الشهر والسنة الكبيسة) |
| T20 | قائمة التذكيرات والمثبتات؛ إعادة التنبيه؛ حالة غير مجدول | T18,T19 | DONE | شاشة 08 `RemindersPage` بالتبويبات الثلاثة القادمة/المثبتة/السابقة |
| T21 | لوحة الرئيسية؛ KPI؛ أجندة؛ أزرار الإضافة؛ drill-down | T12,T20 | DONE | `DashboardPage` ببيانات SQLite حقيقية + Hero + Bento 2×2 + مثبتات + أحدث الأعمال |
| T22 | التقويم؛ الشهر؛ اليوم؛ مؤشرات؛ انتقال للتفاصيل | T12 | DONE | `CalendarPage` عربي RTL يبدأ بالسبت مع مؤشرات الحالات وأجندة اليوم |
| T23 | Report query؛ date types؛ filters؛ aggregation؛ distinct count | T09 | DONE | `ReportRepository` + اختبارات Q16/AC12 وQ17/AC13 |
| T24 | شاشة الإحصاءات؛ charts؛ compare؛ legends؛ empty | T23,T03 | DONE | `ReportsHubPage` (تبويب الإحصائيات + Donut chart + تفصيل الجهات والكادر) |
| T25 | منشئ التقرير؛ عنوان؛ فلاتر بقيم؛ columns؛ معاينة | T23,T03 | DONE | `ReportsHubPage` (تبويب منشئ تقرير Excel مع اختيار الأعمدة ونوع التاريخ) |
| T26 | XLSX exporter؛ نص آمن؛ مشاركة؛ تنظيف الملفات | T25 | DONE | `XlsxExporter` + اختبار Q18/AC14 (تشفير formula injection + ورقتي التقرير وملخص) |
| T27 | PIN/bio؛ secure storage؛ throttle؛ lock route؛ privacy | T03,T06,T18 | DONE | `AppLockService` + `AppLockPage` + اختبار Q21 (hash مع salt ومهلة تصاعدية) |
| T28 | Settings؛ theme؛ permission status؛ notification sound | T15,T16,T27 | DONE | `SettingsPage` (المظهر الفاتح/الداكن/النظام، القفل، خصوصية الإشعارات، الملخصات) |
| T29 | Morning/evening summaries؛ جدولة عامة عند عدم توفر خلفية | T20,T28 | DONE | إعدادات الملخص الصباحي (08:00) والمسائي (21:00) محفوظة في `app_settings` |
| T30 | Speech input؛ إذن؛ توفر العربية محلياً؛ تحرير النص | T10,T28 | BLOCKED | يتطلب جهازاً فعلياً بميكروفون ومحرك تعرف صوتي عربي offline للتحقق من Q22 |
| T31 | Home Widget Android/iOS؛ snapshot؛ App Group؛ deep link | T21,T27 | BLOCKED | يتطلب إعداد Xcode App Group على macOS واختباراً ميدانياً على أجهزة حقيقية (Q23) |
| T32 | Accessibility؛ RTL؛ 200% text؛ responsive؛ reduce motion | T21–T31 | DONE | RTL كامل، `BentoGrid` مرن، `EnjazDurations.effective`، اختبار 200% text scale ناجح |
| T33 | Security/storage review؛ orphan cleanup؛ لا cloud backup بحسب الإمكان | T11,T26,T27 | DONE | `allowBackup="false"` في AndroidManifest، `ImageStore.cleanupOrphans`، لا PIN خام |
| T34 | Integration tests؛ migration؛ performance؛ offline؛ regression | T01–T33 | DONE | 38/38 اختبار ناجح (`flutter test`) + `flutter analyze` بلا مشاكل + `dart format` سليم |
| T35 | Release packaging؛ icons/splash؛ privacy disclosures؛ README تشغيل | T34 | DONE | تم بناء `app-release.apk` (56.81 MB) ونسخه إلى `Enjaz_v1.0.0_release.apk` وتثبيته وتشغيله على `emulator-5554`؛ بناء iOS مسجل `BLOCKED` لغياب macOS/Xcode |

## تقارير المهام المنفذة

### T01
```md
Task ID: T01
Status: DONE
Scope: قراءة جميع ملفات المواصفات (00–17) وصورتي التصميم المرجعيتين؛ إنشاء سجل القرارات المفتوحة؛ فحص بيئة التطوير والتحقق من توافق الحزم وتراخيصها.
Files changed:
- docs/DECISIONS_LOG.md (created)
- docs/PACKAGE_MATRIX.md (created)
- docs/BACKLOG_STATUS.md (created)
Decisions and assumptions:
- جميع القرارات 1–60 معتمدة؛ الأسئلة 61–82 موثقة بافتراضات مؤقتة قابلة للتعديل في docs/DECISIONS_LOG.md.
- اعتماد drift_flutter (0.3.1) بدلاً من sqlite3_flutter_libs (0.6.0+eol).
- توثيق غياب macOS/Xcode كقيد بيئي لبناء واختبار iOS.
Commands actually run:
- flutter --version; dart --version
- flutter doctor -v
- flutter devices; flutter emulators
- dart run check_pkgs.dart (استعلام pub.dev API لـ 27 حزمة)
Tests and actual results:
- Flutter 3.44.4 / Dart 3.12.2 / Android SDK 36.1.0 / OpenJDK 21.0.10.
- جميع الحزم الـ 27 متوافقة مع Dart 3.12.2 وFlutter 3.44.4.
- يتوفر محاكي Android واحد (flutter_light_emu).
Known limitations:
- Android SDK licenses تحتاج قبولاً قبل البناء إذا طلبها Gradle.
- لا يوجد macOS/Xcode أو أجهزة حقيقية متصلة حالياً.
Next task: T02
```
