"""Collect real DORA input data for Lab 14.

Reads GitHub Actions runs of the "Python CI" workflow on `main` (public REST
API, no token needed) and the local git history, then writes
`data/deployments.csv`: one row per CI run on a push to `main`, with the
commits that run shipped and their author timestamps.

Usage (from the repository root, with network access):
    python Lab14/collect_data.py
"""

import csv
import json
import subprocess
import sys
import urllib.request
from pathlib import Path

REPO = "anrzeoui/BIke-sharing-app"
API = f"https://api.github.com/repos/{REPO}/actions/runs?branch=main&event=push&per_page=100"
OUT = Path(__file__).parent / "data" / "deployments.csv"


def fetch_runs():
    request = urllib.request.Request(API, headers={"Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(request, timeout=30) as response:
        runs = json.load(response)["workflow_runs"]
    runs = [r for r in runs if r["status"] == "completed"]
    return sorted(runs, key=lambda r: r["created_at"])


def git(*args):
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout.strip()


def shipped_commits(previous_sha, sha):
    """Commits a run delivers: everything since the last successful run's head.

    The first run has no earlier CI baseline, so only its own head commit counts
    (older history predates the pipeline and would distort lead time).
    """
    spec = f"{previous_sha}..{sha}" if previous_sha else f"{sha}^!"
    lines = git("log", "--format=%H %aI", spec).splitlines()
    return [line.split(" ", 1) for line in lines if line]


def main():
    runs = fetch_runs()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    previous_sha = None
    with OUT.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle)
        writer.writerow(
            [
                "run_id", "head_sha", "conclusion", "started_at",
                "finished_at", "commit_shas", "commit_times",
            ]
        )
        for run in runs:
            commits = shipped_commits(previous_sha, run["head_sha"])
            writer.writerow(
                [
                    run["id"],
                    run["head_sha"][:7],
                    run["conclusion"],
                    run["run_started_at"],
                    run["updated_at"],
                    " ".join(sha[:7] for sha, _ in commits),
                    " ".join(time for _, time in commits),
                ]
            )
            # A failed run ships nothing, so its commits are counted again by the
            # next successful run, which is when they really reach `main` users.
            if run["conclusion"] == "success":
                previous_sha = run["head_sha"]
    print(f"Wrote {len(runs)} runs to {OUT}")


if __name__ == "__main__":
    sys.exit(main())
