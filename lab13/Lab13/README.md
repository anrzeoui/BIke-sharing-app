# Лаборатори 13 — Prometheus, Grafana хяналтын самбар

Апп (`web`), Prometheus, Grafana гурвыг Docker Compose-оор нэг дор ажиллуулж, аппын metrics-ийг dashboard дээр харуулна.

## Бүтэц

| Файл | Үүрэг |
|---|---|
| `bike_sharing/metrics.py` | `/metrics` endpoint ба metrics (Lab 13-ын шинэ код) |
| `Lab13/compose.yaml` | web + prometheus + grafana |
| `Lab13/Dockerfile` | Үндсэн аппыг Lab 13-ын metrics кодтой хамт бүтээнэ (үндсэн `Dockerfile` нь `/metrics`-гүй тул Prometheus target `DOWN` болдог байсныг Lab 14-т зассан) |
| `Lab13/prometheus/prometheus.yml` | `web:3000/metrics`-ийг scrape target болгоно |
| `Lab13/grafana/provisioning/` | data source, dashboard, alert автоматаар бүртгэгдэнэ |
| `Lab13/grafana/dashboards/bike-sharing.json` | 4 panel-тай dashboard |
| `Lab13/load_test.py` | хиймэл ачаалал үүсгэнэ |

## Цуглуулдаг metrics

- `http_requests_total{method,endpoint,status}` — хүсэлтийн тоо
- `http_request_duration_seconds` — хариу үйлдлийн хугацаа (histogram)
- `http_requests_in_progress` — боловсруулагдаж буй хүсэлт
- `bike_sharing_registrations_total`, `bike_sharing_logins_total{result}` — бизнесийн metrics

## Ажиллуулах (репогийн үндсэн хавтсанд)

```powershell
docker compose -f Lab13/compose.yaml up --build -d
docker compose -f Lab13/compose.yaml ps
```

1. Апп: http://localhost:3000, metrics: http://localhost:3000/metrics
2. Prometheus: http://localhost:9090 → **Status → Targets** дээр `bike-sharing` нь `UP` байх ёстой. Query: `sum(rate(http_requests_total[1m]))`
3. Grafana: http://localhost:3001 (`admin` / `admin`) → **Dashboards → Bike Sharing → Bike Sharing - Overview**
   (Prometheus data source автоматаар нэмэгдсэн байна.)

## Хиймэл ачаалал

```powershell
python Lab13/load_test.py http://localhost:3000 60
```

Dashboard 5 секунд тутам шинэчлэгдэнэ. Ачаалал өгөх үед "Requests per second" өсч, p95 хугацаа өөрчлөгдөхийг screenshot авна.

## Alert

`High request rate` дүрэм нь `sum(rate(http_requests_total[30s])) > 5` болоход 10 секундийн дараа идэвхжинэ. Шалгах: Grafana → **Alerting → Alert rules**. `load_test.py` ажиллуулахад `Firing` болно.

## Зогсоох

```powershell
docker compose -f Lab13/compose.yaml down
```

## Тайлбар

- `/metrics` нь `endpoint` шошгонд URL-ийн бүтэн замыг биш route загварыг ашигладаг тул шошгын тоо хязгаартай хэвээр байна.
- Dockerfile нь `--workers 1` ашигладаг тул `prometheus_client`-ийн санах ойн metrics зөв ажиллана. Олон worker болговол multiprocess горим хэрэгтэй.


## Ажлуулах

sudo docker compose -f lab13/Lab13/compose.yaml up --build -d

sudo docker compose -f lab13/Lab13/compose.yaml ps

python3 /home/debain13/BIke-sharing-app/lab13/Lab13/load_test.py http://localhost:3000 60
