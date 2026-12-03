# Design System — ENJAZ
## الهوية
اسم عربي إنجاز، لاتيني ENJAZ مبدئي. شعار بسيط check داخل مربع مستدير مع لمعة؛ لا يستخدم شعار مؤسسة. استخدم أصولاً أصلية أو مرخصة. خط عربي مقترح Cairo أو Tajawal مع ملفات محلية مرخصة، fallback نظامي؛ لا تحميل خطوط عن بعد.
## Design tokens
| Token | Light | Dark | الاستخدام |
|---|---|---|---|
| primary | #6332E8 | #B5A1FF | الأزرار والاختيار |
| secondary | #2563EB | #8CB5FF | مهام ومعلومات |
| accent | #EC4899 | #F9A8D4 | لمسات بصرية |
| success | #087F5B | #65E6B0 | الإنجاز |
| warning | #A85A00 | #FFC36A | تأجيل وتنبيه |
| danger | #B91C3B | #FF91A5 | إلغاء وخطأ |
| bg | #F6F5FC | #111225 | خلفية |
| surface | #FFFFFF | #1D2036 | بطاقات |
| text | #17182E | #F4F3FF | نص أساسي |
| muted | #555D77 | #B7BDD6 | نص ثانوي |
| border | #E4E3F0 | #393C55 | حدود |
| hero gradient | #5424DB → #2468D9 | #39218A → #24438F | hero |
## مقياس التصميم
Spacing 4/8/12/16/20/24/32/40؛ radius 12 حقول، 16 بطاقات، 24 hero، 999 شرائح؛ padding الصفحة 16–20؛ grid gap 12؛ ارتفاع زر أساسي 52؛ target لمس 48؛ icon 20/24/28؛ ظلال light: 0 6 20 #17182E12؛ dark: حدود سطحية بدلاً من ظلال كثيفة.
## Typography
Display 28/1.35 bold، H1 24/1.4 bold، H2 20/1.4 semibold، title 16/1.5 semibold، body 14–16/1.6، caption 12/1.5؛ حجم النص الأساسي لا يقل 14؛ لا حروف عربية متباعدة اصطناعياً. الأرقام متسقة tabular عند الإمكان.
## المكونات
PrimaryButton, SecondaryButton, DestructiveButton, IconAction, AppCard, StatCard, TaskCard, ReminderCard, StatusChip, PriorityChip, FilterChip, MultiSelectField, DateTimeField, ImageField, EmptyState, ErrorState, LoadingSkeleton, SectionHeader, BottomNav, AppSheet, ConfirmDialog, ProgressBar, ChartLegend, ReportColumnPicker. لكل مكون default/pressed/focused/disabled/loading/error حسب النوع؛ semantics label وإتاحة لوحة المفاتيح. لا ألوان وحدها للدلالة.
## الحركة
انتقال 180–260ms؛ spring بسيط للبطاقة، نجاح 300ms، تقليل الحركة حسب النظام؛ لا رسوم ثقيلة أو مستمرة. Lottie اختياري فقط إذا أصول مرخصة ولا تكلفة أداء.
## مثال Flutter
```dart
const primary = Color(0xFF6332E8);
final scheme = ColorScheme.fromSeed(seedColor: primary, brightness: Brightness.light);
final theme = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Cairo');
```
هذا مثال بداية؛ override tokens والـ dark scheme واختبر التباين لكل تركيب حقيقي. استخدم ThemeExtension للألوان الدلالية لا hex متناثر. لا تعتمد تباين النص الأبيض على درجات برتقالية فاتحة. اجعل directional padding وAlignmentDirectional قياسيين. الصور المرجعية داخل design_reference.
