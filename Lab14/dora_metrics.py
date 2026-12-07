"""Compute the four DORA metrics from `data/deployments.csv` (Lab 14).

A "deployment" is a CI run of the `Python CI` workflow on a push to `main`:
`main` is the branch the team releases and builds its Docker image from.
A failed run is a failed change; the time to restore is the time until the
next successful run on `main`.

Usage:
    python Lab14/dora_metrics.py [path/to/deployments.csv]
"""

import csv
import sys
from dataclasses import dataclass
from datetime import datetime, timedelta
from pathlib import Path
from statistics import mean, median

DEFAULT_DATA = Path(__file__).parent / "data" / "deployments.csv"


@dataclass(frozen=True)
class Run:
    """One CI run on main: outcome, finish time and the commits it shipped."""

    head_sha: str
    succeeded: bool
    finished_at: datetime
    commit_times: tuple


def parse_time(value):
    return datetime.fromisoformat(value.replace("Z", "+00:00"))


def load_runs(path):
    with open(path, newline="", encoding="utf-8") as handle:
        rows = list(csv.DictReader(handle))
    runs = [
        Run(
            head_sha=row["head_sha"],
            succeeded=row["conclusion"] == "success",
            finished_at=parse_time(row["finished_at"]),
            commit_times=tuple(parse_time(t) for t in row["commit_times"].split()),
        )
        for row in rows
    ]
    return sorted(runs, key=lambda r: r.finished_at)


def deployment_frequency(runs):
    """Successful deployments per week over the observed period."""
    deploys = [r for r in runs if r.succeeded]
    if not deploys:
        return 0.0
    days = (runs[-1].finished_at - runs[0].finished_at).total_seconds() / 86400
    weeks = max(days, 1) / 7
    return len(deploys) / weeks


def lead_times(runs):
    """Commit-to-deploy durations for every commit a successful run shipped."""
    return [r.finished_at - t for r in runs if r.succeeded for t in r.commit_times]


def change_failure_rate(runs):
    if not runs:
        return 0.0
    return sum(not r.succeeded for r in runs) / len(runs)


def restore_times(runs):
    """For each failure streak: time from the first failure to the next success."""
    durations = []
    failed_at = None
    for run in runs:
        if not run.succeeded and failed_at is None:
            failed_at = run.finished_at
        elif run.succeeded and failed_at is not None:
            durations.append(run.finished_at - failed_at)
            failed_at = None
    return durations


# Thresholds as taught in Lecture 15 (simplified DORA / State of DevOps bands).
def classify_frequency(per_week):
    if per_week >= 7:
        return "Elite"
    if per_week >= 1:
        return "High"
    if per_week >= 0.25:
        return "Medium"
    return "Low"


def classify_lead_time(duration):
    if duration < timedelta(days=1):
        return "Elite"
    if duration < timedelta(weeks=1):
        return "High"
    if duration < timedelta(days=30):
        return "Medium"
    return "Low"


def classify_failure_rate(rate):
    if rate <= 0.15:
        return "Elite"
    if rate <= 0.30:
        return "High"
    if rate <= 0.45:
        return "Medium"
    return "Low"


def classify_restore(duration):
    if duration < timedelta(hours=1):
        return "Elite"
    if duration < timedelta(days=1):
        return "High"
    if duration < timedelta(weeks=1):
        return "Medium"
    return "Low"


def human(duration):
    minutes = duration.total_seconds() / 60
    if minutes < 120:
        return f"{minutes:.1f} мин"
    hours = minutes / 60
    if hours < 48:
        return f"{hours:.1f} цаг"
    return f"{hours / 24:.1f} өдөр"


def report(runs):
    freq = deployment_frequency(runs)
    leads = lead_times(runs)
    cfr = change_failure_rate(runs)
    restores = restore_times(runs)
    lead_median = timedelta(seconds=median(d.total_seconds() for d in leads)) if leads else timedelta(0)
    lead_mean = timedelta(seconds=mean(d.total_seconds() for d in leads)) if leads else timedelta(0)
    restore_mean = timedelta(seconds=mean(d.total_seconds() for d in restores)) if restores else timedelta(0)
    deploys = sum(r.succeeded for r in runs)
    first, last = runs[0].finished_at.date(), runs[-1].finished_at.date()
    lines = [
        f"Хугацаа: {first} – {last}, нийт run: {len(runs)}, амжилттай deploy: {deploys}",
        "",
        "| Үзүүлэлт | Утга | Ангилал |",
        "|---|---|---|",
        f"| Deployment Frequency | {freq:.2f} / долоо хоног ({freq / 7:.2f} / өдөр) "
        f"| {classify_frequency(freq)} |",
        f"| Lead Time for Changes | медиан {human(lead_median)}, дундаж {human(lead_mean)} "
        f"({len(leads)} commit) | {classify_lead_time(lead_median)} |",
        f"| Change Failure Rate | {cfr:.1%} ({len(runs) - deploys}/{len(runs)}) | {classify_failure_rate(cfr)} |",
        f"| Time to Restore | дундаж {human(restore_mean)} ({len(restores)} тохиолдол) | "
        f"{classify_restore(restore_mean) if restores else 'n/a'} |",
    ]
    return "\n".join(lines)


def main(argv):
    path = Path(argv[1]) if len(argv) > 1 else DEFAULT_DATA
    print(report(load_runs(path)))
    return 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main(sys.argv))
