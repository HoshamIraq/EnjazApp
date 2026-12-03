# دليل النشر الرسمي — Google Play Store & Apple App Store

**المطور:** Hosham Al-Aridhi  
**المعرّف الموحد (Android & iOS):** `com.hoshamalaridhi.enjaz`  
**الإصدار الحالي:** `1.0.0+1`

---

## 1) النشر على Google Play Store (Android App Bundle — AAB)

### أ) الملفات الجاهزة محلياً
- ملف الحزمة الموقّع رسمياً: `Enjaz_v1.0.0_release.aab` (والمسار الأصلي `build/app/outputs/bundle/release/app-release.aab`).
- مفتاح الرفع المحلي (محمي بـ `.gitignore` ولا يُرفع لـ GitHub):
  - `android/upload-keystore.jks`
  - `android/key.properties`
  > **مهم جداً:** احتفظ بنسخة احتياطية آمنة من `android/upload-keystore.jks` و`android/key.properties` خارج جهازك (مثلاً على قرص مشفّر أو خزنة كلمات مرور) لأن فقدانه يمنع تحديث التطبيق دون طلب إعادة تعيين المفتاح من Google Play.
- أيقونة المتجر `512×512 PNG`: `assets/icons/play_store_512.png`.

### ب) خطوات الرفع على Google Play Console
1. أنشئ تطبيقاً جديداً باسم **إنجاز** واللغة الافتراضية **العربية**.
2. فعّل **Play App Signing** (الافتراضي في Google Play).
3. في قسم **App content**:
   - أضف رابط سياسة الخصوصية (`PRIVACY_POLICY.md` عبر GitHub Pages أو رابط عام).
   - في **Data safety**: اختر **No, this app does not collect or share any user data**.
   - أكمل استبيان **Content rating** و**Target audience**.
4. ارفع ملف **`Enjaz_v1.0.0_release.aab`** في مسار **Internal Testing / Production**.
5. أضف لقطات الشاشة وبانر `1024×500` وأرسل للمراجعة.

### ج) أمر إعادة بناء AAB مستقبلاً
```powershell
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
.\android\gradlew.bat -p android :app:bundleRelease --console=plain
```

---

## 2) البناء والنشر على Apple App Store (iOS IPA على جهاز Mac)

تم تجهيز جميع ملفات iOS الأصلية بالكامل داخل المستودع:
- `ios/Runner/AppDelegate.swift`: تنفيذ كامل للقنوات الثلاث (`Keychain`، `UIActivityViewController`، `UNUserNotificationCenter`).
- `ios/Runner/Info.plist`: أذونات الكاميرا والمعرض والتشفير (`ITSAppUsesNonExemptEncryption = false`).
- `ios/Runner/PrivacyInfo.xcprivacy`: بيان خصوصية Apple الرسمي.
- `ios/Runner/Assets.xcassets/AppIcon.appiconset`: جميع مقاسات أيقونة iOS (15 مقاساً).
- `PRODUCT_BUNDLE_IDENTIFIER = com.hoshamalaridhi.enjaz`.

### خطوات البناء على جهاز Mac
1. اسحب آخر نسخة من المستودع:
   ```bash
   git clone https://github.com/HoshamIraq/EnjazApp.git
   cd EnjazApp
   flutter pub get
   ```
2. ثبّت CocoaPods:
   ```bash
   cd ios && pod install && cd ..
   ```
3. افتح `ios/Runner.xcworkspace` في **Xcode**:
   - في تبويب **Signing & Capabilities** لهدف `Runner`: اختر **Team** الخاص بحساب Apple Developer وتأكد أن Bundle Identifier هو `com.hoshamalaridhi.enjaz`.
   - تأكد أن ملف `ios/Runner/PrivacyInfo.xcprivacy` مضاف داخل **Runner → Build Phases → Copy Bundle Resources** (إن لم يظهر، اسحبه إلى مجلد `Runner` مع تفعيل Target `Runner`).
4. ابنِ ملف **IPA** الرسمي:
   ```bash
   flutter build ipa --release
   ```
   أو من Xcode: **Product → Archive → Distribute App → App Store Connect**.
5. ارفع النسخة وأكمل بطاقة المتجر في **App Store Connect** (بما فيها رابط سياسة الخصوصية ولقطات الشاشة) ثم أرسلها للمراجعة.
