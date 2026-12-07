# 🚲 Нийтийн дугуй түрээсийн систем (Bike Sharing App)

**Баг 17** · Программ хангамжийн хөгжүүлэлтийн процесс, 7-р улирал

| Гишүүн | Оюутны код |
|---|---|
| Ө. Анар | B242270129 |
| О. Хүслэн | B242270073 |
| Н. Мөнхбаяр | B242270058 |
| Г. Номин-Эрдэнэ | B210910836 |

Хотын оршин суугчид дугуй хайж олох, бүртгүүлж нэвтрэх, түрээслэх, төлбөрөө харах боломжтой систем. Улирлын 16 лабораторийн ажлыг энэ нэг төсөл дээр Scrum аргаар гүйцэтгэсэн.

## Бүтэц

| Хавтас / файл | Агуулга |
|---|---|
| `bike_sharing/`, `wsgi.py` | Flask веб апп: Presentation (templates) → Service (`auth.py`) → Data (`repository.py`, SQLite) |
| `tests/` | Аппын unit, web тест (29) |
| `Sprint-1/` | Flutter мобайл клиент + Firebase (Sprint 1 хөгжүүлэлт) |
| `Dockerfile`, `compose.yaml` | Контейнер (Lab 8) |
| `.github/workflows/ci.yml` | CI/CD pipeline (Lab 7, 10, 11, 14) |

## Лабораторийн ажлууд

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
| 10 | Автомат тест (AAA, mock) | [lab10](lab10/) |
| 11 | Pylint, pip-audit | [lab11](lab11/) |
| 12 | AI-тай код бичих, review | [lab12](lab12/) |
| 13 | Prometheus, Grafana | [lab13/Lab13](lab13/Lab13/README.md) |
| 14 | DORA metrics, Retrospective | [Lab14](Lab14/README.md) |
| 16 | Хамгаалалт, демо бэлтгэл | [Lab16](Lab16/README.md) |

## Ажиллуулах

```powershell
# Локал (Python 3.12)
python -m venv .venv; .venv\Scripts\activate
pip install -r requirements-dev.txt
flask --app wsgi run --port 3000

# Docker
docker compose up --build -d          # http://localhost:3000

# Monitoring (апп + Prometheus :9090 + Grafana :3001)
docker compose -f lab13/Lab13/compose.yaml up --build -d
```

Kubernetes (Minikube) дээр гаргах алхам: [Lab9/README.md](Lab9/README.md).

## Тест

```powershell
python -m pytest -q tests
cd lab10; $env:PYTHONPATH="."; python -m pytest -q; cd ..
cd Lab14; python -m pytest -q; python dora_metrics.py; cd ..
```

CI нь `main`/`develop` руу push болон PR бүр дээр бүх тест, pylint, pip-audit-ыг ажиллуулж, дараа нь Docker image бүтээж `/healthz`, `/metrics`-ийг smoke test хийнэ.
