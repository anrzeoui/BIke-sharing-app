# 🚲 Нийтийн дугуй түрээсийн систем

> Хотын богино зайн зорчилтыг хурдан, хямд, байгальд ээлтэй болгох дугуй түрээсийн платформ.

**Баг 17** · Программ хангамжийн хөгжүүлэлтийн процесс · Scrum

| Гишүүн | Оюутны код |
|---|---|
| Ө. Анар | B242270129 |
| О. Хүслэн | B242270073 |
| Н. Мөнхбаяр | B242270058 |
| Г. Номин-Эрдэнэ | B210910836 |

---

## 1. Асуудал

Хот дотор хэдхэн километр зорчиход:

- замын түгжрэлд цаг их алдана,
- авто зогсоол хүрэлцдэггүй,
- нийтийн тээвэр тэр чиглэлд байхгүй эсвэл удаан байдаг,
- богино аялалд такси үнэтэй.

## 2. Шийдэл

Хэрэглэгч гар утсаараа ойролцоох зогсоолоо олж, QR кодоор дугуйгаа түрээсэлнэ. Аяллаа дуусгаад дурын зогсоолд буцааж, цахимаар төлнө.

| Хэрэглэгчийн хувьд | Операторын хувьд |
|---|---|
| Газрын зураг дээрээс зогсоол, сул дугуй харах | Дугуй нэмэх, засварт оруулах |
| QR кодоор нэг товшилтоор түрээслэх | Зогсоол нэмэх, засах, идэвхгүй болгох |
| Аяллын цаг, тооцоолсон төлбөрийг шууд харах | Эрхийг сервер тал шалгадаг (`admin` claim) |
| Баримт авах, Stripe-ээр төлөх | |
| Аяллын түүх, нийт зардлаа харах | |

**Үнийн бодлого:** эхэлсэн минут бүрийг тооцно (хамгийн багадаа 1 минут), минут нь **50¢**, доод дүн **50¢**.

## 3. Системийн бүрэлдэхүүн

```
┌──────────────────────┐      ┌──────────────────────────────┐
│ Flutter мобайл апп   │─────▶│ Firebase                     │
│ (Sprint-1/)          │      │ Auth · Firestore · Functions │──▶ Stripe
└──────────────────────┘      └──────────────────────────────┘

┌──────────────────────┐      ┌──────────────┐      ┌─────────────────────┐
│ Flask веб апп        │─────▶│ Docker image │─────▶│ Minikube (3 replica)│
│ (bike_sharing/)      │      └──────────────┘      └─────────────────────┘
└──────────────────────┘                 │
                                         ▼
                              Prometheus + Grafana (хяналт)
```

| Хэсэг | Технологи | Архитектур |
|---|---|---|
| Мобайл апп | Flutter / Dart, flutter_map | models → domain → data → services → screens (DI: `AppScope`) |
| Сервер | Firebase Cloud Functions (Node.js), Firestore rules | Үнийг сервер тооцдог (`functions/pricing.js`) |
| Веб апп | Python 3.12, Flask, SQLite | Presentation → Service → Data |
| Хүргэлт | GitHub Actions, Docker, Kubernetes (Minikube) | CI → image → rolling update |
| Хяналт | Prometheus, Grafana | `/metrics`, alert |

## 4. Чанарын баталгаа

- **Автомат тест:** Flutter-ийн 76 тест (unit, widget, mocktail mock), Node-ийн 11 тест, Python тестүүд (pytest).
- **Статик шинжилгээ:** `flutter analyze --fatal-infos` (strict дүрэмтэй), `dart format`, pylint, pip-audit.
- **CI/CD:** `main`/`develop` руу push болон PR бүр дээр тест, lint ажиллаж, Docker image бүтээгээд `/healthz`, `/metrics`-ийг smoke test хийнэ.
- **AI-тай ажиллах:** AI-ийн бичсэн кодыг review хийж, оролтын validation-ийг хил хязгаарын тестээр баталгаажуулсан (Lab 12).

## 5. DORA хэмжүүр (Lab 14)

| Үзүүлэлт | Утга | Түвшин |
|---|---|---|
| Deployment Frequency | 7 хоногт 3.3 | High |
| Lead Time for Changes | медиан 0.6 мин | Elite |
| Change Failure Rate | 6.2% | Elite |
| Time to Restore | 10 өдөр | Low |

**Сургамж:** хүргэлт хурдан байсан ч улаан CI-г 10 хоног засаагүй. Цаашид PR review болон "build captain" ээлж нэвтрүүлнэ.

## 6. Scrum явц

| Үе шат | Гүйцэтгэсэн ажил |
|---|---|
| Төлөвлөлт | User story, Product Backlog, Planning Poker, Kanban (Lab 2–4) |
| Дизайн | UML, давхаргатай архитектур (Lab 5) |
| Sprint 1 | Нэвтрэх, газрын зураг, QR түрээс, Stripe төлбөр |
| Sprint 2–3 | Идэвхтэй аялал, баримт ба түүх, профайл, админ хэсэг, үнийн алгоритм |
| DevOps | Git урсгал, CI, Docker, Kubernetes, мониторинг (Lab 6–13) |
| Дүгнэлт | DORA, ретроспектив, burndown, хамгаалалт (Lab 14–16) |
| Production (v1.0.0) | Release signing, тохиргоо, бүртгэл устгах, алдааны мессеж, QR/GPS edge case — [Sprint-1/README.md](Sprint-1/README.md#production-бэлэн-байдал-v100) |

## 7. Лабораторийн ажлууд

| Лаб | Сэдэв | Хаана |
|---|---|---|
| 2 | User story, Product Backlog | [Lab2](Lab2/readme.md) |
| 3 | Sprint Planning, Planning Poker | [Lab3](Lab3/Lab3.md) |
| 4 | Kanban, Cycle Time, CFD | [Lab4](Lab4/README.md) |
| 5 | UML, архитектур | [Lab5](Lab5/README.md) |
| 6 | Branching, merge conflict, code review | [Lab6](Lab6/README.md) |
| 7 | GitHub Actions CI | [ci.yml](.github/workflows/ci.yml) |
| 8 | Dockerfile, image, Compose | [Lab8](Lab8/README.md) |
| 9 | Minikube Deployment, Service | [Lab9](Lab9/README.md) |
| 10 | Автомат тест (AAA, mock) | [lab10](lab10/), [Sprint-1/test](Sprint-1/test/) |
| 11 | Статик шинжилгээ, аюулгүй байдал | [lab11](lab11/), [analysis_options.yaml](Sprint-1/analysis_options.yaml) |
| 12 | AI-тай код бичих, review | [lab12](lab12/), [validators.dart](Sprint-1/lib/domain/validators.dart) |
| 13 | Prometheus, Grafana | [lab13/Lab13](lab13/Lab13/README.md) |
| 14 | DORA metrics, Retrospective | [Lab14](Lab14/README.md) |
| 16 | Хамгаалалт, демо бэлтгэл | [Lab16](Lab16/README.md) |

## 8. Ажиллуулах

**Мобайл апп** (дэлгэрэнгүйг [Sprint-1/README.md](Sprint-1/README.md)-ээс харна уу):

```powershell
cd Sprint-1
flutter pub get
flutter test
flutter run
```

**Веб апп:**

```powershell
python -m venv .venv; .venv\Scripts\activate
pip install -r requirements-dev.txt
flask --app wsgi run --port 3000              # http://localhost:3000

docker compose up --build -d                  # Docker

# Мониторинг: апп + Prometheus :9090 + Grafana :3001
docker compose -f lab13/Lab13/compose.yaml up --build -d
```

Kubernetes (Minikube) дээр гаргах алхам: [Lab9/README.md](Lab9/README.md).

## 9. Хавтасны бүтэц

| Хавтас / файл | Агуулга |
|---|---|
| `Sprint-1/` | Flutter мобайл апп, Firebase функц, Firestore дүрэм |
| `bike_sharing/`, `wsgi.py`, `tests/` | Flask веб апп ба түүний тест |
| `Dockerfile`, `compose.yaml` | Контейнер |
| `.github/workflows/ci.yml` | CI/CD pipeline |
| `Lab2/` … `Lab16/` | Лаборатори тус бүрийн тайлан |
