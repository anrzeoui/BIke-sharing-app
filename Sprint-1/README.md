# Sprint 1 — Bike Sharing Flutter

## Ажиллуулах

1. Flutter SDK болон Android SDK-гаа суулгана.
2. Өөрийн Firebase project-д Android app бүртгэж, Firebase тохиргоог (`flutterfire configure` эсвэл Android/iOS config файл) холбоно. Auth-ийн Email/Password, Firestore, Functions-ийг идэвхжүүлнэ.
3. `flutter pub get`; `cd functions; npm ci; cd ..`.
4. `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET`-ийг Firebase Functions secret-ээр, `STRIPE_PUBLISHABLE_KEY`-ийг ажиллуулах орчинд тохируулна. Төлбөр бодитоор хийгдэхэд Stripe account болон webhook тохиргоо шаардлагатай.
5. `flutter run` эсвэл Windows-д `./run-android.ps1`.


## Sprint 2–3: нэмэгдсэн боломжууд

- **Идэвхтэй аялал**: секунд тутам шинэчлэгдэх цаг, тооцоолсон төлбөр, буцаах зогсоол сонгох.
- **Баримт ба түүх**: аялал бүрийн баримт (хугацаа, дүн, төлбөрийн төлөв), Stripe-ээр төлөх, бүх аяллын түүх ба нийт дүн.
- **Профайл**: нэр/утас засах (Firestore rules-ээр зөвхөн эдгээр талбар), нууц үг сэргээх, гарах.
- **Админ/оператор хэсэг**: дугуй нэмэх, `available ↔ maintenance` төлөв солих, зогсоол нэмэх/засах/идэвхгүй болгох. Эрхийг `admin` custom claim-ээр сервер талд шалгана.
- **Үнийн алгоритм**: эхэлсэн минут бүрийг тооцно (хамгийн багадаа 1 мин), 50¢/мин, доод дүн 50¢. Сервер (`functions/pricing.js`) эх үнэн, Dart (`lib/domain/pricing.dart`) түүнийг давтана; хоёр талд ижил тестийн утгатай.

## Архитектур (Lab 5)

```
lib/
  models/    Station, Bike, Rental, UserProfile — Firestore map-аас үүсгэнэ
  domain/    PricingPolicy, validators — цэвэр Dart, Flutter/Firebase хамааралгүй
  data/      repositories.dart (abstract) + firebase_repositories.dart (implementation)
  services/  RentalService, AppServices + AppScope (dependency injection, clock)
  screens/   UI — зөвхөн AppScope-оор service авна
```

UI нь Firebase-ийг шууд дууддаггүй тул тестэд repository-г mock-оор солино.

## Чанарын шалгалт (Lab 7, 10, 11, 12)

```powershell
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test --coverage
cd functions; node --test
```

- **Static analysis**: `analysis_options.yaml` — strict-casts/inference/raw-types болон нэмэлт lint дүрмүүд.
- **Тест**: unit (pricing, validators, models), service (mocktail mock, `verifyInOrder`), widget тест (auth, аялал, баримт, профайл, админ).
- **AI кодын баталгаажуулалт (Lab 12)**: оролт бүрийг `lib/domain/validators.dart`-аар шалгаж, хил хязгаарын утгуудыг тестэлсэн (нууц үг, утас, координат, QR, багтаамж).
- **CI**: `.github/workflows/ci.yml`-ийн `flutter-app` ба `cloud-functions` job.

## Deploy ба админ эрх

Шинэ callable функцууд (`setBikeStatus`, `addBike`, `saveStation`) болон шинэчлэгдсэн дүрмийг deploy хийнэ:

```powershell
firebase deploy --only functions,firestore:rules
```

Хэрэглэгчид админ эрх олгох (service account-тай орчинд):

```powershell
cd functions; node set-admin.js <uid>
```

Эрхийг цуцлах бол `--revoke` нэмнэ. Хэрэглэгч дахин нэвтэрсний дараа админ хэсэг харагдана.
