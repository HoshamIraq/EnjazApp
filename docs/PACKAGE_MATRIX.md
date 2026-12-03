# مصفوفة الحزم وتقرير البيئة — ENJAZ (T01)

تاريخ التحقق: 2026-12-03

## 1. بيئة التطوير الفعلية (`flutter doctor -v`)
- **نظام التشغيل**: Microsoft Windows 11 (26H2, 2009, x64)
- **Flutter**: `3.44.4` (channel `stable`, revision `ad70ec4617`)
- **Dart**: `3.12.2` (stable, `windows_x64`)
- **Android Toolchain**: Android SDK `36.1.0`, Platform `android-36.1`, Build-Tools `36.1.0`, OpenJDK `21.0.10`, Android Emulator `36.6.11.0`
- **المحاكي المتاح**: `flutter_light_emu` (Android)
- **ملاحظة Android**: `! Some Android licenses not accepted` (يتطلب قبول التراخيص عند الحاجة).
- **ملاحظة iOS**: لا يوجد macOS/Xcode على جهاز التطوير؛ ملفات iOS تُعدّ وتُراجع، بينما البناء والاختبار الفعلي على iOS يبقيان `BLOCKED` للتحقق الميداني.

## 2. مصفوفة الحزم المعتمدة تقنياً (تم التحقق عبر pub.dev API)
> القاعدة: إضافة أقل حزم لازمة لكل مرحلة فقط، وعدم إضافة أي SDK تحليلات أو شبكة.

| الحزمة | الإصدار الأحدث المتحقق منه | توافق Dart SDK | توافق Flutter | الترخيص المعروف | الدور والمرحلة |
|---|---|---|---|---|---|
| `flutter_riverpod` | `2.6.1` (مثبت مستقراً ومتوافق مع Flutter 3.44) | `>=3.0.0 <4.0.0` | `>=3.0.0` | MIT | إدارة الحالة وDI (T02+) |
| `go_router` | `14.8.1` (مثبت مستقراً دون تبعية `material_ui` التجريبية) | `>=3.3.0 <4.0.0` | `>=3.19.0` | BSD-3-Clause | التوجيه والـ Deep Links (T03+) |
| `drift` | `2.35.4` | `>=3.10.0 <4.0.0` | — | MIT | SQLite ORM وMigrations (T04+) |
| `drift_flutter` | `0.3.1` | `>=3.10.0 <4.0.0` | — | MIT | فتح قاعدة SQLite على Android/iOS (بدلاً من `sqlite3_flutter_libs` التي أصبحت `0.6.0+eol`) (T04+) |
| `sqlite3` | `3.9.2` | `>=3.10.0 <4.0.0` | — | MIT | اختبارات SQLite في الذاكرة `NativeDatabase.memory()` (T04+) |
| `drift_dev` | `2.35.3` | `>=3.10.0 <4.0.0` | — | MIT | dev_dependency لتوليد كود Drift (T04+) |
| `build_runner` | `2.17.1` | `^3.11.0` | — | BSD-3-Clause | dev_dependency لتوليد الكود (T04+) |
| `intl` | `0.20.2` (مثبت عبر `flutter_localizations`) | `^3.9.0` | — | BSD-3-Clause | تنسيق التواريخ والأرقام العربية (T03+) |
| `flutter_localizations` | SDK | SDK | SDK | BSD-3-Clause | دعم العربية RTL الرسمي (T02+) |
| `path` | `1.9.1` | `^3.4.0` | — | BSD-3-Clause | معالجة مسارات الملفات النسبية (T04+) |
| `path_provider` | `2.1.6` | `^3.10.0` | `>=3.38.0` | BSD-3-Clause | مسار التخزين الخاص بالتطبيق للصور والتصدير المؤقت (T11, T26) |
| `image_picker` | `1.2.4` | `^3.11.0` | `>=3.41.0` | Apache-2.0 | التقاط/اختيار صورة واحدة (T11) |
| `flutter_image_compress` | `2.5.1` | `>=2.12.0 <4.0.0` | `>=2.0.0` | MIT | ضغط الصورة المرفقة ≤2MB تقريباً (T11) |
| `flutter_local_notifications` | `23.0.4` | `^3.12.0` | `>=3.44.0` | BSD-3-Clause | الإشعارات المحلية وجدولتها (T15, T16) |
| `timezone` | `0.11.2` | `^3.10.0` | — | BSD-2-Clause | تحويلات UTC وDST والمناطق الزمنية (T14+) |
| `flutter_timezone` | `5.1.1` | `>=3.4.0 <4.0.0` | `>=3.22.0` | MIT | قراءة المنطقة الزمنية المحلية للجهاز (T14+) |
| `table_calendar` | `3.3.0` | `>=3.0.0 <4.0.0` | — | Apache-2.0 | شاشة التقويم الشهري (T22) |
| `fl_chart` | `1.3.2` | `>=3.6.2 <4.0.0` | `>=3.27.4` | MIT | رسوم الإحصاءات (Donut / Bar) (T24) |
| `excel` | `4.0.6` | `>=3.0.0 <4.0.0` | — | MIT | تصدير تقارير XLSX محلياً (T26) |
| `share_plus` | `13.3.1` | `^3.10.0` | `>=3.38.1` | BSD-3-Clause | مشاركة ملف XLSX عبر نظام التشغيل (T26) |
| `local_auth` | `3.0.2` | `^3.10.0` | `>=3.38.0` | BSD-3-Clause | المصادقة بالبصمة/الوجه الاختيارية (T27) |
| `flutter_secure_storage` | `11.2.0` | `>=3.8.0 <4.0.0` | `>=3.19.0` | BSD-3-Clause | تخزين hash/salt لـ PIN في Keystore/Keychain (T27) |
| `cryptography` | `2.9.0` | `>=3.3.0 <4.0.0` | — | Apache-2.0 | PBKDF2-HMAC-SHA256 لتشفير PIN مع salt (T27) |
| `speech_to_text` | `7.5.0` | `^3.12.0` | `>=3.44.0` | BSD-3-Clause | الإدخال الصوتي العربي المحلي (T30) |
| `home_widget` | `0.10.0` | `^3.10.0` | `>=3.38.1` | BSD-3-Clause | Home Screen Widget على Android/iOS (T31) |
| `flutter_lints` | `6.0.0` | `^3.8.0` | — | BSD-3-Clause | قواعد التحليل الثابت (T02+) |
| `mocktail` | `1.0.5` | `>=2.12.0 <4.0.0` | — | MIT | dev_dependency للاختبارات (T05+) |

## 3. الخط العربي المحلي
- الخط المقترح في `06_DESIGN_SYSTEM.md`: **Cairo** (مرخص SIL Open Font License 1.1)، ملفات TTF محلية داخل `assets/fonts/` دون تحميل شبكي، مع fallback خط النظام العربي.
