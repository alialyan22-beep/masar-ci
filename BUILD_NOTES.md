# Masar Flutter app — source snapshot

آخر نسخة من السورس: 1.5.11 (versionCode 52).

## الخطوات
1. Flutter SDK 3.x مثبّت (المشروع بيستخدم null safety).
2. `flutter pub get`
3. للتشغيل: `flutter run`
4. لبناء APK: `flutter build apk --release --split-per-abi`
5. لبناء AAB: `flutter build appbundle --release --target-platform android-arm,android-arm64`
6. الاختبارات: `flutter test`

## ملاحظات مهمة
- ملفات التوقيع (keystore و key.properties) **مش موجودة في الزيب** لأسباب أمنية. عشان تبني نسخة موقّعة، حطّ الـ keystore في `android/app/` واعمل `android/key.properties` فيه:
  ```
  storeFile=upload-keystore.jks
  storePassword=...
  keyAlias=upload
  keyPassword=...
  ```
- المجلدات المستثناة: `build/`, `.dart_tool/`, `.gradle/`, `.idea/`, `test/failures/` (صور فشل اختبارات فقط).
- المنصات الموجودة: android, ios, macos, windows.
- `android/app/google-services.json` موجود (إعدادات Firebase).
