"""Prometheus metrics: request count, latency, in-flight requests and business counters."""

import time

from flask import Response, g, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Gauge, Histogram, generate_latest

REQUEST_COUNT = Counter(
    "http_requests_total",
    "Total HTTP requests handled by the app.",
    ["method", "endpoint", "status"],
)
REQUEST_LATENCY = Histogram(
    "http_request_duration_seconds",
    "HTTP request latency in seconds.",
    ["method", "endpoint"],
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1.0, 2.5, 5.0),
)
REQUESTS_IN_PROGRESS = Gauge(
    "http_requests_in_progress",
    "HTTP requests currently being processed.",
)
REGISTRATIONS = Counter("bike_sharing_registrations_total", "Successful user registrations.")
LOGINS = Counter("bike_sharing_logins_total", "Login attempts.", ["result"])

METRICS_PATH = "/metrics"


def _endpoint_label():
    # Use the route template, not the raw URL, so label cardinality stays small.
    return request.url_rule.rule if request.url_rule else "unmatched"


def init_metrics(app):
    """Attach request instrumentation and the /metrics endpoint to the app."""

    @app.before_request
    def start_timer():
        if request.path == METRICS_PATH:
            return
        g.metrics_start = time.perf_counter()
        REQUESTS_IN_PROGRESS.inc()

    @app.after_request
    def record_request(response):
        start = g.pop("metrics_start", None)
        if start is not None:
            endpoint = _endpoint_label()
            REQUEST_COUNT.labels(request.method, endpoint, str(response.status_code)).inc()
            REQUEST_LATENCY.labels(request.method, endpoint).observe(time.perf_counter() - start)
            REQUESTS_IN_PROGRESS.dec()
        return response

    @app.get(METRICS_PATH)
    def metrics():
        return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)
