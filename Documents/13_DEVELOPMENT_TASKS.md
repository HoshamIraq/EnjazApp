# Development backlog — خطة التنفيذ
## آلية العمل
كل مهمة مستقلة قدر الإمكان، مع اعتماديات محددة ومعيار قبول. الحالة الأولية لجميع المهام TODO. لا تعد المهمة DONE قبل تحقق الاختبار وتوثيق الأدلة. التقديرات غير مدرجة لأن حجم الفريق والبيئة غير محددين. لا تنتقل من بوابة مرحلة قبل نجاحها.
| ID | المهمة الرئيسية والفرعية | الاعتماد | المخرج / معيار القبول |
|---|---|---|---|
| T01 | قراءة المواصفات؛ إنشاء سجل القرارات المفتوحة؛ تحديد نسخ الأدوات والتوافق والتراخيص | — | قائمة قرارات، flutter doctor، مصفوفة الحزم |
| T02 | إنشاء مشروع Flutter؛ gitignore؛ lint؛ CI؛ بنية المجلدات؛ إعداد Android/iOS | T01 | build debug أولي وanalyze ناجح |
| T03 | Theme tokens؛ RTL؛ خط محلي؛ light/dark؛ مكونات مشتركة؛ router | T02 | شاشة كتالوج مكونات وwidget tests |
| T04 | Drift schema؛ FK؛ indexes؛ migrations؛ fixtures اختبار | T02 | اختبارات قيود وترقية |
| T05 | Repository base؛ clock؛ Result؛ transactions؛ audit؛ outbox | T04 | unit/integration قابلة للتكرار |
| T06 | Onboarding؛ تعريف مؤسسة؛ تبديل سياق؛ إعداد current organization | T03,T05 | Q01,Q28 |
| T07 | CRUD الجهات والكادر؛ بحث وإيقاف؛ multi-select؛ إضافة أثناء الإدخال | T06 | Q04,Q05؛ حفظ المسودة |
| T08 | CRUD التصنيف والمشروع؛ ربط المؤسسة؛ قوائم فعالة | T06 | منع ربط مؤسسة أخرى |
| T09 | Domain المهام؛ status machine؛ validators؛ create/update/duplicate/complete/cancel/reactivate | T05,T07,T08 | Q02,Q03,Q10,Q27 |
| T10 | إضافة إنجاز؛ منتقي التاريخ؛ إدخال متعدد؛ أخطاء؛ حفظ | T03,T09 | إنشاء مكتملة بتاريخ سابق |
| T11 | خدمة الصور؛ كاميرا/معرض؛ ضغط؛ staging؛ معاينة واستبدال | T10 | Q06,Q07,Q25 |
| T12 | قائمة المهام؛ pagination؛ بحث وفلاتر وفرز؛ تثبيت | T09,T03 | Q19؛ لا تكرار أو اختلاط |
| T13 | تفاصيل المهمة؛ إجراءات الحالة؛ الملغاة؛ Timeline التدقيق | T12 | Q10,Q27؛ transitions صحيحة |
| T14 | Reminder domain؛ CRUD متعدد؛ outbox؛ revision/action idempotency | T09,T05 | unit لمواعيد وتكرار الإجراءات |
| T15 | Android notifications؛ permissions؛ exact fallback؛ channels؛ reboot | T14 | Q13–Q15 على Android حقيقي |
| T16 | iOS notifications؛ authorization/categories/actions؛ pending limit | T14 | Q13,Q14 على iPhone حقيقي |
| T17 | إضافة مهمة مستقبلية؛ محرر التذكير؛ date/time؛ حالة فشل الجدولة | T10,T14 | حفظ مع رفض إذن دون فقد |
| T18 | إجراءات الإشعار؛ snooze picker؛ إكمال؛ إلغاء بتأكيد؛ deep links | T15,T16,T13 | Q08,Q09,Q12 |
| T19 | recurrence engine؛ daily/weekly/monthly/yearly؛ rolling horizon؛ reconciliation | T14,T18 | Q11,Q15؛ عدم تكرار الوقوع |
| T20 | قائمة التذكيرات والمثبتات؛ إعادة التنبيه؛ حالة غير مجدول | T18,T19 | Q29؛ سجل التأجيل |
| T21 | لوحة الرئيسية؛ KPI؛ أجندة؛ أزرار الإضافة؛ drill-down | T12,T20 | بطاقات تعمل ببيانات SQLite حقيقية |
| T22 | التقويم؛ الشهر؛ اليوم؛ مؤشرات؛ انتقال للتفاصيل | T12 | اليوم المحلي وتغيير الشهر صحيحان |
| T23 | Report query؛ date types؛ filters؛ aggregation؛ distinct count | T09 | Q16,Q17؛ اختبار cohort |
| T24 | شاشة الإحصاءات؛ charts؛ compare؛ legends؛ empty | T23,T03 | قيم من DB وليست وهمية |
| T25 | منشئ التقرير؛ عنوان؛ فلاتر بقيم؛ columns؛ معاينة | T23,T03 | تغير الخيارات يغير النتائج |
| T26 | XLSX exporter؛ نص آمن؛ مشاركة؛ تنظيف الملفات | T25 | Q18,Q19,Q25؛ فتح الملف الحقيقي |
| T27 | PIN/bio؛ secure storage؛ throttle؛ lock route؛ privacy | T03,T06,T18 | Q20,Q21؛ لا تجاوز القفل |
| T28 | Settings؛ theme؛ permission status؛ notification sound | T15,T16,T27 | الوضع الداكن واستمرار الخيارات |
| T29 | Morning/evening summaries؛ جدولة عامة عند عدم توفر خلفية | T20,T28 | Q29؛ إمكانية تعطيل كل ملخص |
| T30 | Speech input؛ إذن؛ توفر العربية محلياً؛ تحرير النص | T10,T28 | Q22؛ لا نقل للشبكة عن قصد |
| T31 | Home Widget Android/iOS؛ snapshot؛ App Group؛ deep link | T21,T27 | Q23؛ اختبار الجهاز |
| T32 | Accessibility؛ RTL؛ 200% text؛ responsive؛ reduce motion | T21–T31 | Q24؛ مراجعة جميع الشاشات |
| T33 | Security/storage review؛ orphan cleanup؛ لا cloud backup بحسب الإمكان | T11,T26,T27 | فحص تسرب البيانات والأذونات |
| T34 | Integration tests؛ migration؛ performance؛ offline؛ regression | T01–T33 | Q01–Q30 بنتائج موثقة |
| T35 | Release packaging؛ icons/splash؛ privacy disclosures؛ README تشغيل | T34 | APK/AAB إن البيئة تسمح، iOS build على macOS، لا نشر دون طلب |
## بوابات التنفيذ
M1 الأساس T01–T08؛ M2 المهام T09–T13؛ M3 التذكيرات T14–T20؛ M4 الواجهات والتقارير T21–T26؛ M5 الحماية والميزات T27–T31؛ M6 الجودة والإصدار T32–T35. يمكن تطوير تقارير بالتوازي بعد ثبات domain.
## قالب تقرير المهمة
```md
Task ID:
Status: TODO / IN_PROGRESS / BLOCKED / DONE
Scope:
Files changed:
Decisions and assumptions:
Commands actually run:
Tests and actual results:
Known limitations:
Next task:
```
## تعريف Done
توافق المتطلبات، لا placeholders في الوظيفة، لا بيانات وهمية في production، اختبارات ناجحة ذات صلة، لا أخطاء تحليل جديدة، واجهة عربية فاتحة/داكنة، تعامل مع الفشل، توثيق التغييرات وmigration عند الحاجة. الأجهزة غير المتاحة تسجل BLOCKED للتحقق الميداني ولا تعتبر مختبرة.
