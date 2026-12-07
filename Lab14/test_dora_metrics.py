"""Unit tests for the Lab 14 DORA calculator (AAA style)."""

from datetime import datetime, timedelta, timezone
from pathlib import Path

import dora_metrics as dm

T0 = datetime(2026, 11, 1, tzinfo=timezone.utc)


def run(day, ok=True, commit_hours_before=(1,)):
    finished = T0 + timedelta(days=day)
    commits = tuple(finished - timedelta(hours=h) for h in commit_hours_before)
    return dm.Run(head_sha=f"s{day}", succeeded=ok, finished_at=finished, commit_times=commits)


def test_frequency_counts_only_successful_runs_per_week():
    runs = [run(0), run(7, ok=False), run(14)]

    assert dm.deployment_frequency(runs) == 1.0


def test_lead_time_ignores_failed_runs():
    runs = [run(0, commit_hours_before=(2,)), run(1, ok=False, commit_hours_before=(5,))]

    assert dm.lead_times(runs) == [timedelta(hours=2)]


def test_change_failure_rate():
    runs = [run(0), run(1, ok=False), run(2), run(3)]

    assert dm.change_failure_rate(runs) == 0.25


def test_restore_time_measures_failure_streak_to_next_success():
    runs = [run(0), run(1, ok=False), run(2, ok=False), run(4)]

    assert dm.restore_times(runs) == [timedelta(days=3)]


def test_unrecovered_failure_has_no_restore_time():
    runs = [run(0), run(1, ok=False)]

    assert dm.restore_times(runs) == []


def test_empty_history_is_safe():
    assert dm.deployment_frequency([]) == 0.0
    assert dm.change_failure_rate([]) == 0.0


def test_classification_bands():
    assert dm.classify_frequency(10) == "Elite"
    assert dm.classify_frequency(3) == "High"
    assert dm.classify_lead_time(timedelta(hours=3)) == "Elite"
    assert dm.classify_failure_rate(0.0625) == "Elite"
    assert dm.classify_failure_rate(0.5) == "Low"
    assert dm.classify_restore(timedelta(days=10)) == "Low"


def test_real_snapshot_loads_and_reports():
    runs = dm.load_runs(Path(__file__).parent / "data" / "deployments.csv")

    text = dm.report(runs)

    assert len(runs) == 16
    assert "Change Failure Rate | 6.2%" in text
