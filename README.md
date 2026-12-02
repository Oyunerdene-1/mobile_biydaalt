# Ухаалаг хэтэвч

Flutter апп нь орлого, зарлагын гүйлгээ бүртгэж, банкны CSV хуулга импортолж, огноогоор шүүсэн CSV тайлан гаргана.

## Android дээр ажиллуулах

```powershell
flutter pub get
flutter run
```

Windows дээр Flutter symlink-ийн алдаа гарвал Android build ажиллуулах терминалдаа эхлээд `$env:FLUTTER_WINDOWS = 'false'` гэж тохируулна. Android эмулятор эсвэл USB-ээр холбогдсон төхөөрөмж ашиглана.

## Firebase холбох

1. [Firebase Console](https://console.firebase.google.com/)-д Google бүртгэлээрээ нэвтэрч төсөл үүсгэнэ.
2. **Authentication → Sign-in method** хэсэгт **Email/Password**-г асаана. **Firestore Database** хэсэгт default database үүсгэнэ.
3. Төслийн хавтсаас доорх командуудыг ажиллуулна. `PROJECT_ID`-г Firebase төслийн ID-аар солино.

```powershell
npm.cmd install --global firebase-tools
firebase.cmd login
dart pub global activate flutterfire_cli
dart pub global run flutterfire_cli:flutterfire configure --project=PROJECT_ID --platforms=android,web --android-package-name=com.example.biydaalt
firebase.cmd deploy --only firestore:rules --project PROJECT_ID
flutter run
```

FlutterFire нь `lib/firebase_options.dart`-г платформ тус бүрийн тохиргоогоор шинэчилнэ. Firebase бүртгэлийн гүйлгээ, зорилго хэрэглэгчийн UID-аар тусгаарлагдана. Firebase тохиргоогүй үед локал бүртгэл болон Demo өгөгдөл төхөөрөмж дээр хадгалагдана.

## Банкны хуулга, тайлан

**Гүйлгээ → Хуулга импортлох** хэсэгт UTF-8 CSV сонгоно. Хуулгад огноо, гүйлгээний утга, дүн эсвэл орлого, зарлагын тусдаа багана байна. Жишээ файл:

```csv
Огноо,Гүйлгээний утга,Дүн
2026-12-01,Цалин,1200000
2026-12-02,Дэлгүүр,-25000
```

**Тайлан** хэсэгт хугацааг сонгоод **CSV татах** товчоор гүйлгээ болон нийт дүнг файл болгоно.

[FlutterFire албан ёсны заавар](https://firebase.google.com/docs/flutter/setup)
