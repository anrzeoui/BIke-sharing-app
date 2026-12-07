"""Semester burndown for the Lab 16 defense: planned vs. actual lab deliverables.

Planned: each lab is due in its week of the 16-week schedule (Lab N in week N,
Lab 14 in week 15, Lab 16 in week 16; week 1 starts 2026-09-07).
Actual: the date the lab first landed on `main` (from `git log`).

Usage: python Lab16/burndown.py  -> writes Lab16/burndown.png and burndown.csv
"""

import csv
from datetime import date, timedelta
from pathlib import Path

HERE = Path(__file__).parent
WEEK1 = date(2026, 9, 7)

# lab -> (planned week, date it first landed on main, or None if not yet done)
LABS = {
    "Lab2 Backlog": (2, date(2026, 9, 18)),
    "Lab3 Sprint Planning": (3, date(2026, 9, 21)),
    "Lab4 Kanban/CFD": (4, date(2026, 10, 19)),
    "Lab5 UML": (5, date(2026, 10, 12)),
    "Lab6 Branch/Review": (6, date(2026, 11, 3)),
    "Lab7 CI": (7, date(2026, 11, 3)),
    "Lab8 Docker": (9, date(2026, 11, 8)),
    "Lab9 Minikube": (10, date(2026, 11, 8)),
    "Lab10 Tests": (11, date(2026, 11, 23)),
    "Lab11 Static analysis": (12, date(2026, 11, 23)),
    "Lab12 AI review": (13, date(2026, 12, 3)),
    "Lab13 Monitoring": (14, date(2026, 12, 4)),
    "Lab14 DORA/Retro": (15, date(2026, 12, 8)),
    "Lab16 Defense": (16, None),
}


def week_end(week):
    return WEEK1 + timedelta(weeks=week) - timedelta(days=1)


def series(today):
    total = len(LABS)
    rows = []
    for week in range(1, 17):
        end = week_end(week)
        planned = total - sum(1 for w, _ in LABS.values() if w <= week)
        actual = None
        if end - timedelta(days=6) <= today:
            cutoff = min(end, today)
            actual = total - sum(1 for _, d in LABS.values() if d and d <= cutoff)
        rows.append((week, end, planned, actual))
    return rows


def main(today=date(2026, 12, 8)):
    rows = series(today)
    with (HERE / "burndown.csv").open("w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle)
        writer.writerow(["week", "week_end", "planned_remaining", "actual_remaining"])
        writer.writerows(rows)

    import matplotlib  # pylint: disable=import-outside-toplevel

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt  # pylint: disable=import-outside-toplevel

    weeks = [r[0] for r in rows]
    fig, ax = plt.subplots(figsize=(9, 5), dpi=150)
    ax.plot(weeks, [r[2] for r in rows], "--", color="#8a8a8a", label="Төлөвлөсөн")
    done = [r for r in rows if r[3] is not None]
    ax.plot([r[0] for r in done], [r[3] for r in done], "-o", color="#1f6f50", label="Бодит")
    ax.set_xticks(weeks)
    ax.set_xlabel("Долоо хоног")
    ax.set_ylabel("Үлдсэн лаборатори")
    ax.set_title("Баг 17 — улирлын burndown (Lab 2–16)")
    ax.grid(alpha=0.3)
    ax.legend()
    fig.tight_layout()
    fig.savefig(HERE / "burndown.png")
    print("Wrote burndown.csv and burndown.png")


if __name__ == "__main__":
    main()
