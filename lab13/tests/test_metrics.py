"""The /metrics endpoint must expose request count and latency metrics for Prometheus."""

import tempfile
import unittest
from pathlib import Path

from bike_sharing import create_app


class MetricsTest(unittest.TestCase):
    def test_metrics_endpoint_exposes_request_metrics(self):
        with tempfile.TemporaryDirectory() as directory:
            app = create_app(
                {"TESTING": True, "SECRET_KEY": "test-only", "DATABASE": str(Path(directory) / "test.db")}
            )
            client = app.test_client()
            client.get("/healthz")
            response = client.get("/metrics")
            body = response.get_data(as_text=True)
            self.assertEqual(response.status_code, 200)
            self.assertIn("text/plain", response.content_type)
            self.assertIn('http_requests_total{endpoint="/healthz",method="GET",status="200"}', body)
            self.assertIn("http_request_duration_seconds_bucket", body)
            self.assertIn("http_requests_in_progress", body)
