"""Generate synthetic traffic so the Grafana dashboard visibly changes.

Usage: python Lab13/load_test.py [base_url] [seconds]
"""

import sys
import time
import urllib.error
import urllib.request

BASE = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:3000"
SECONDS = int(sys.argv[2]) if len(sys.argv) > 2 else 60
PATHS = ["/", "/healthz", "/login", "/register", "/account", "/does-not-exist"]


def hit(path):
    try:
        with urllib.request.urlopen(BASE + path, timeout=5) as response:
            return response.status
    except urllib.error.HTTPError as error:
        return error.code


def main():
    deadline = time.time() + SECONDS
    sent = 0
    while time.time() < deadline:
        for path in PATHS:
            hit(path)
            sent += 1
        time.sleep(0.05)
    print(f"Sent {sent} requests in {SECONDS}s")


if __name__ == "__main__":
    main()
