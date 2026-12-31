#!/usr/bin/env python3
"""
macros.py
Calories and macros per day behind the Macros widget.

State lives in ~/.local/share/desktop-widgets/macros.json, never in the repo.

  macros.py get
  macros.py add <kcal> <protein> <carbs> <fat>    "" counts as 0; without calories,
                                                  they come from the grams. A negative
                                                  number corrects the day.
  macros.py undo                                  drop the last entry of today
  macros.py goal <kcal> <protein> <carbs> <fat>   daily targets
  macros.py goal off
"""

import fcntl
import json
import math
import sys
from contextlib import contextmanager
from datetime import date
from pathlib import Path

DATA_DIR = Path.home() / ".local" / "share" / "desktop-widgets"
MACROS_FILE = DATA_DIR / "macros.json"
LOCK_FILE = DATA_DIR / "macros.lock"

FIELDS = ("kcal", "protein", "carbs", "fat")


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
    if not all(map(math.isfinite, values)):
        sys.exit("Only numbers")
    entry = dict(zip(FIELDS, values))
    if not args[0].strip():
        entry["kcal"] = entry["protein"] * 4 + entry["carbs"] * 4 + entry["fat"] * 9
    return entry


def status(state, today):
    entries = state["log"].get(today.isoformat(), [])
    return {
        "total": {k: max(0, round(sum(e[k] for e in entries))) for k in FIELDS},
        "goal": state["goal"],
    }


def main(args):
    command = args[0] if args else "get"
    today = date.today()
    if command == "add":
        entry = figures(args[1:])
        if any(entry.values()):
            with edit_state() as state:
                state["log"].setdefault(today.isoformat(), []).append(entry)
    elif command == "undo":
        with edit_state() as state:
            if state["log"].get(today.isoformat()):
                state["log"][today.isoformat()].pop()
    elif command == "goal":
        goal = None if args[1:] == ["off"] else figures(args[1:])
        if goal and (goal["kcal"] <= 0 or min(goal.values()) < 0):
            sys.exit("Targets must be positive")
        with edit_state() as state:
            state["goal"] = goal
    elif command != "get":
        sys.exit(__doc__)
    print(json.dumps(status(load_state(), today)))


if __name__ == "__main__":
    main(sys.argv[1:])
