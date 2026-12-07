# Lab 13 image: the main app with the Lab 13 metrics overlay.
# Build context is the repository root (see compose.yaml):
#   docker build -f lab13/Lab13/Dockerfile -t bike-sharing-lab13:1.0 .
# The root Dockerfile copies only ./bike_sharing, which has no /metrics
# endpoint, so Prometheus would see the target as DOWN.
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

COPY lab13/requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt

COPY bike_sharing/ ./bike_sharing/
# Overlay: metrics.py plus the instrumented __init__.py and views.py.
COPY lab13/bike_sharing/ ./bike_sharing/
COPY wsgi.py ./

RUN groupadd --gid 10001 app && \
    useradd --uid 10001 --gid app --no-create-home app && \
    mkdir -p /app/instance && chown -R app:app /app/instance

USER app
EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:3000/healthz', timeout=2)" || exit 1

# One worker keeps prometheus_client's in-memory counters consistent.
CMD ["gunicorn", "--workers", "1", "--access-logfile", "-", "--error-logfile", "-", "--bind", "0.0.0.0:3000", "wsgi:app"]
