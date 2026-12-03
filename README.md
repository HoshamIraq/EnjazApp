# إنجاز — ENJAZ

تطبيق Flutter محلي بالكامل (Offline-first) لإدارة وتوثيق الأعمال والمهام والتذكيرات والتقارير على Android وiOS باستخدام SQLite دون خادم أو حساب.

## التشغيل والاختبار
```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

## بناء نسخة Android APK
```bash
flutter build apk --release
```
أو عبر Gradle مباشرة:
```bash
.\android\gradlew.bat -p android :app:assembleRelease
```

## الوثائق التنفيذية
- سجل القرارات والافتراضات: `docs/DECISIONS_LOG.md`
- مصفوفة الحزم والبيئة: `docs/PACKAGE_MATRIX.md`
- حالة خطة التنفيذ: `docs/BACKLOG_STATUS.md`
