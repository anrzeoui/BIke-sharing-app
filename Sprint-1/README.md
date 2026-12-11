# Bike Sharing — Flutter мобайл апп (v1.0.0)

## Ажиллуулах

1. Flutter SDK болон Android SDK-гаа суулгана.
2. `flutter pub get`; `cd functions; npm ci; cd ..`.
3. Firebase-ийг дараах хоёрын аль нэгээр холбоно:
   - **Native файл:** `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist` (байвал google-services plugin автоматаар идэвхжинэ), эсвэл
   - **dart-define файл:** `config/app.example.json`-ийг `config/prod.json` болгон хуулж утгуудаа бөглөөд `--dart-define-from-file=config/prod.json`-оор ажиллуулна.
4. `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET`-ийг Firebase Functions secret-ээр (`firebase functions:secrets:set ...`), `STRIPE_PUBLISHABLE_KEY`-ийг config файлд тохируулна.
5. Ажиллуулах:

```powershell
flutter run --dart-define-from-file=config/prod.json
./run-android.ps1 -Config config/emulator.json     # Firebase emulator
firebase emulators:start                           # тусдаа терминалд
```

> `config/*.json`, `google-services.json`, `key.properties`, `*.jks` нь git-д орохгүй (`.gitignore`).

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
- **Тест** (76 Flutter + 11 Node): unit (pricing, validators, models, config, алдааны mapping), service (mocktail mock, `verifyInOrder`), widget тест (auth, QR/кодоор түрээслэх, аялал, баримт, профайл, бүртгэл устгах, админ).
- **AI кодын баталгаажуулалт (Lab 12)**: оролт бүрийг `lib/domain/validators.dart`-аар шалгаж, хил хязгаарын утгуудыг тестэлсэн (нууц үг, утас, координат, QR, багтаамж).
- **CI**: `.github/workflows/ci.yml`-ийн `flutter-app` ба `cloud-functions` job.

## Deploy ба админ эрх

Callable функцууд (`setBikeStatus`, `addBike`, `saveStation`, `deleteAccount`) болон шинэчлэгдсэн дүрмийг deploy хийнэ:

```powershell
firebase deploy --only functions,firestore:rules
```

Хэрэглэгчид админ эрх олгох (service account-тай орчинд):

```powershell
cd functions; node set-admin.js <uid>
```

Эрхийг цуцлах бол `--revoke` нэмнэ. Хэрэглэгч дахин нэвтэрсний дараа админ хэсэг харагдана.

## Production бэлэн байдал (v1.0.0)

### Нэмэгдсэн / засагдсан

| Хэсэг | Өөрчлөлт |
|---|---|
| Тохиргоо | `lib/config.dart`: Firebase, Stripe, газрын зургийн tile-ыг `--dart-define`-оор өгнө. Release build-д emulator горим ажиллахгүй, буруу тохиргоог log-д анхааруулна. |
| Алдаа | Хэрэглэгчид түүхий exception биш, ойлгомжтой монгол мессеж (`friendlyError`): сүлжээ тасрах, эрхгүй, серверийн алдаа гэх мэт. Гэнэтийн алдаа `ErrorReporter`-оор log-д бичигдэнэ (Crashlytics холбоход бэлэн). Stream алдаа дээр "Дахин ачаалах" товч. |
| QR уншуулах | Нэг кодыг секундэд олон удаа илрүүлж сервер рүү давтан хүсэлт явуулдаг байсныг зогсоосон; түрээслэхээс өмнө тарифтай баталгаажуулалт; гэмтсэн QR-д **кодоор оруулах**; гэрэл (torch); камерын зөвшөөрөлгүй үед заавар. |
| GPS | GPS унтарсан / зөвшөөрөл хаалттай үед тохиргоо руу оруулах товч, 15 сек timeout, сүүлийн мэдэгдэж буй байршил. Газрын зургийг дахин үүсгэхгүйгээр `MapController`-оор төвлөрүүлнэ. Маркер дээр сул дугуйн тоо. |
| Гүйцэтгэл | Firestore stream-үүдийг `build` бүрт дахин subscribe хийдэг байсныг state-д кэшлэв (уншилтын зардал, анивчилт багасна). |
| Бүртгэл | **Бүртгэл устгах** (`deleteAccount` функц; Google Play/App Store-ийн шаардлага). Профайл бичигдээгүй үлдсэн бүртгэлийг нэвтрэх үед автоматаар засна. Нууц үг харах товч, autofill. Гарахаас өмнө баталгаажуулалт. Session дуусахад бүх дэлгэц хаагдана. |
| Төлбөр | Төлбөрийн цонхыг хаавал "цуцаллаа" гэж зөөлөн мэдэгдэнэ. Сервер нээлттэй PaymentIntent-ийг дахин ашиглана (24 цагийн idempotency хугацаанаас хамаарахгүй, давхар intent үүсэхгүй). |
| Сервер | Буцаах зогсоолын багтаамжийг засварт байгаа дугуйг оруулан тоолж шалгана (өмнө нь дүүрсэн зогсоолд буцаах боломжтой байсан). `maxInstances` хязгаар, оролтын шалгалт `validation.js`-д (node тесттэй). |
| Firestore rules | Профайл үүсгэх үед нэр, `createdAt == request.time` шалгана; бусад бүх зам хаалттай. |
| Android | `applicationId = mn.bikesharing.app` (`com.example` Play Store-д хүлээн авагддаггүй), `key.properties`-оор release signing, R8 minify + Stripe-ийн proguard дүрэм, Stripe payment sheet-д шаардлагатай MaterialComponents theme, `allowBackup=false`, cleartext зөвхөн debug-д. |
| UI | Монгол locale (`flutter_localizations`), dark theme, босоо чиглэл. |

### Release build хийх

```powershell
# 1. Upload key (нэг удаа) — файлаа git-д бүү оруул
keytool -genkey -v -keystore $HOME/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
# android/key.properties:
#   storeFile=C:/Users/<you>/upload-keystore.jks
#   storePassword=...
#   keyAlias=upload
#   keyPassword=...

# 2. Firebase-д Android app-ыг `mn.bikesharing.app` нэрээр бүртгэнэ.

# 3. Build
flutter build appbundle --release --dart-define-from-file=config/prod.json --obfuscate --split-debug-info=build/symbols

# 4. Сервер
firebase deploy --only functions,firestore:rules
```

### Гаргахаас өмнөх шалгах жагсаалт

- [ ] `config/prod.json`-д `pk_live_...` Stripe түлхүүр; Functions-д live `STRIPE_SECRET_KEY`, webhook secret
- [ ] Stripe Dashboard-д webhook: `https://<region>-<project>.cloudfunctions.net/stripeWebhook`, event `payment_intent.succeeded`
- [ ] Ачаалал ихтэй бол `MAP_TILE_URL`-д арилжааны tile provider (OSM-ийн нийтийн сервер их ачаалалд зориулагдаагүй)
- [ ] Нууцлалын бодлогын холбоос (Play Console / App Store Connect)
- [ ] Firebase App Check (callable функцуудыг хамгаалах) ба Crashlytics-ийг `ErrorReporter`-т холбох — сонголттой
- [ ] Бодит төхөөрөмж дээр: QR, GPS унтраах, нислэгийн горим (сүлжээ тасрах), төлбөр цуцлах сценари
