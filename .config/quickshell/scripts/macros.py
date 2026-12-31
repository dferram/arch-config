#!/usr/bin/env python3
"""
macros.py
Calories and macros per day behind the Macros widget.

State lives in ~/.local/share/desktop-widgets/macros.json, never in the repo.

  macros.py get
  macros.py set <YYYY-MM-DD> <kcal> <protein> <carbs> <fat>    total of that day
  macros.py add <kcal> <protein> <carbs> <fat>                 on top of today's
                  "" counts as 0; without calories, they come from the grams
  macros.py goal <kcal> <protein> <carbs> <fat>   daily targets
  macros.py goal off
"""

import fcntl
import json
import math
import sys
from contextlib import contextmanager
from datetime import date, timedelta
from pathlib import Path

DATA_DIR = Path.home() / ".local" / "share" / "desktop-widgets"
MACROS_FILE = DATA_DIR / "macros.json"
LOCK_FILE = DATA_DIR / "macros.lock"

FIELDS = ("kcal", "protein", "carbs", "fat")
DAYS_SHOWN = 7 * 26


def load_state():
    # A damaged file must raise: starting over would erase the log on the next save.
    state = json.loads(MACROS_FILE.read_text(encoding="utf-8")) if MACROS_FILE.exists() else {}
    return {"goal": None, "log": {}, **state}


@contextmanager
def edit_state():
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    with open(LOCK_FILE, "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        state = load_state()
        yield state
        tmp = MACROS_FILE.with_suffix(".tmp")
        tmp.write_text(json.dumps(state, indent=2, ensure_ascii=False), encoding="utf-8")
        tmp.chmod(0o600)
        tmp.replace(MACROS_FILE)


def figures(args):
    if len(args) != len(FIELDS):
        sys.exit(__doc__)
    try:
        values = [float(a.strip() or 0) for a in args]
    except ValueError:
        sys.exit("Only numbers")
    if not all(math.isfinite(v) and v >= 0 for v in values):
        sys.exit("Only positive numbers")
    entry = dict(zip(FIELDS, values))
    if not args[0].strip():
        entry["kcal"] = entry["protein"] * 4 + entry["carbs"] * 4 + entry["fat"] * 9
        entry["estimated"] = True
    return entry


def total(entries):
    return {
        **{k: max(0, round(sum(e[k] for e in entries))) for k in FIELDS},
        "estimated": bool(entries) and all(e.get("estimated") for e in entries),
    }


def status(state, today):
    first = (today - timedelta(days=DAYS_SHOWN)).isoformat()
    return {
        "today": today.isoformat(),
        "total": total(state["log"].get(today.isoformat(), [])),
        "goal": state["goal"],
        "days": {day: total(entries) for day, entries in sorted(state["log"].items()) if entries and day >= first},
    }


def main(args):
    command = args[0] if args else "get"
    today = date.today()
    if command == "add":
        entry = figures(args[1:])
        if any(entry[k] for k in FIELDS):
            with edit_state() as state:
                state["log"].setdefault(today.isoformat(), []).append(entry)
    elif command == "set" and len(args) > 1:
        try:
            day = date.fromisoformat(args[1])
        except ValueError:
            sys.exit("The day goes as YYYY-MM-DD")
        entry = figures(args[2:])
        if day > today:
            sys.exit("That day has not happened yet")
        with edit_state() as state:
            state["log"].pop(day.isoformat(), None)
            if any(entry[k] for k in FIELDS):
                state["log"][day.isoformat()] = [entry]
    elif command == "goal":
        goal = None if args[1:] == ["off"] else figures(args[1:])
        if goal and goal["kcal"] <= 0:
            sys.exit("The calories must be more than 0")
        with edit_state() as state:
            state["goal"] = goal
    elif command != "get":
        sys.exit(__doc__)
    print(json.dumps(status(load_state(), today)))


if __name__ == "__main__":
    main(sys.argv[1:])
