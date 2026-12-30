#!/usr/bin/env python3
"""
goals.py
Habit log and monthly savings behind the goal widgets.

State lives in ~/.local/share/desktop-widgets/goals.json, never in the repo.
Habits are logged per date, apart from hypr-reminders, whose "done" flag
would end a recurring reminder.

  goals.py get
  goals.py sync                       log accepted LeetCode problems, then get
  goals.py toggle <habit> <date|today|yesterday>
  goals.py log-week <habit>          log today, or an earlier day of this week if today is logged
  goals.py toggle-month <YYYY-MM>
  goals.py rest                       turn today's workout blocks off or back on
  goals.py savings-set <amount per month> <percent of pay>
"""

import calendar
import fcntl
import json
import math
import sys
import urllib.request
from contextlib import contextmanager
from datetime import date, datetime, timedelta
from pathlib import Path

DATA_DIR = Path.home() / ".local" / "share" / "desktop-widgets"
GOALS_FILE = DATA_DIR / "goals.json"
LOCK_FILE = DATA_DIR / "goals.lock"

# "title" and "category" pick the logo, with the same rules as the reminders.
DEFAULTS = {
    "year": 2027,
    "habits": [
        {"id": "leetcode", "name": "LeetCode", "title": "LeetCode practice", "category": "Course",
         "per_week": 7, "leetcode_user": "dferram"},
        {"id": "aws", "name": "AWS Cloud Architect", "title": "AWS Cloud Architect", "category": "Course",
         "per_week": 7},
        {"id": "workout", "name": "Workout", "title": "Workout", "category": "Sport", "per_week": 3},
    ],
    "evening": [
        {"time": "18:30", "name": "Stop working", "icon": "work"},
        {"time": "22:00", "name": "Phone off", "icon": "phone"},
        {"time": "23:00", "name": "In bed", "icon": "bed"},
    ],
    "log": {},
    "rest_days": [],
    "savings": {"monthly": 0, "percent": 0, "months": []},
}


def load_state():
    # A damaged file must raise: falling back to the defaults would erase the log on the next save.
    if not GOALS_FILE.exists():
        return json.loads(json.dumps(DEFAULTS))
    return {**json.loads(json.dumps(DEFAULTS)), **json.loads(GOALS_FILE.read_text(encoding="utf-8"))}


@contextmanager
def edit_state():
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    with open(LOCK_FILE, "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        state = load_state()
        before = json.dumps(state)
        yield state
        if json.dumps(state) != before or not GOALS_FILE.exists():
            tmp = GOALS_FILE.with_suffix(".tmp")
            tmp.write_text(json.dumps(state, indent=2, ensure_ascii=False), encoding="utf-8")
            tmp.chmod(0o600)  # it holds the savings
            tmp.replace(GOALS_FILE)


def monday(day):
    return day - timedelta(days=day.weekday())


def this_week(today):
    return [monday(today) + timedelta(days=i) for i in range(today.weekday() + 1)]


def week_count(done, start):
    return sum((start + timedelta(days=i)).isoformat() in done for i in range(7))


def streak(done, per_week, today):
    """Days in a row for a daily habit, weeks in a row for a weekly one.

    Today, or this week, only adds to the streak: it cannot break it before it ends.
    """
    if per_week >= 7:
        day = today if today.isoformat() in done else today - timedelta(days=1)
        count = 0
        while day.isoformat() in done:
            count += 1
            day -= timedelta(days=1)
        return count
    week = monday(today)
    count = int(week_count(done, week) >= per_week)
    week -= timedelta(days=7)
    while week_count(done, week) >= per_week:
        count += 1
        week -= timedelta(days=7)
    return count


def status(state, today):
    year = state["year"]
    yesterday = today - timedelta(days=1)
    habits = []
    for habit in state["habits"]:
        done = set(state["log"].get(habit["id"], []))
        habits.append({
            "id": habit["id"],
            "name": habit["name"],
            "title": habit["title"],
            "category": habit["category"],
            "per_week": habit["per_week"],
            "streak": streak(done, habit["per_week"], today),
            "week": [{"date": d.isoformat(), "label": d.strftime("%a")} for d in this_week(today) if d.isoformat() in done],
            "done_today": today.isoformat() in done,
            # Forgot to log yesterday: the streak that one tap would bring back
            "lost_streak": 0 if yesterday.isoformat() in done else streak(done, 7, yesterday),
        })

    savings = state["savings"]
    months = [{
        "key": f"{year}-{m:02d}",
        "label": calendar.month_abbr[m],
        "name": calendar.month_name[m],
        "done": f"{year}-{m:02d}" in savings["months"],
        "open": date(year, m, 1) <= today,
    } for m in range(1, 13)]
    saved = sum(m["done"] for m in months)
    return {
        "year": year,
        "habits": habits,
        "evening": sorted(state["evening"], key=lambda e: e["time"]),
        "rest_today": today.isoformat() in state["rest_days"],
        "savings": {
            "monthly": savings["monthly"],
            "percent": savings["percent"],
            "months": months,
            "months_saved": saved,
            "saved": saved * savings["monthly"],
            "goal": 12 * savings["monthly"],
        },
    }


def toggle(items, value):
    if value in items:
        items.remove(value)
    else:
        items.append(value)
        items.sort()


def check_habit(state, habit_id):
    if habit_id not in [h["id"] for h in state["habits"]]:
        sys.exit(f"Unknown habit: {habit_id}")


def solved_dates(username):
    """Local dates of the latest accepted problems. LeetCode's own calendar uses UTC days,
    which puts an evening in Mexico on the next day."""
    body = json.dumps({
        "query": "query($u: String!) { recentAcSubmissionList(username: $u, limit: 20) { timestamp } }",
        "variables": {"u": username},
    }).encode()
    request = urllib.request.Request("https://leetcode.com/graphql", data=body, headers={
        "Content-Type": "application/json",
        "User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36",
        "Referer": f"https://leetcode.com/u/{username}/",
    })
    with urllib.request.urlopen(request, timeout=20) as response:
        data = json.load(response)
    submissions = (data.get("data") or {}).get("recentAcSubmissionList") or []
    return {datetime.fromtimestamp(int(s["timestamp"])).date().isoformat() for s in submissions}


def sync():
    found = {}
    for habit in load_state()["habits"]:
        if habit.get("leetcode_user"):
            try:
                found[habit["id"]] = solved_dates(habit["leetcode_user"])
            except Exception as error:  # offline, or LeetCode changed its answer
                print(f"LeetCode: {error}", file=sys.stderr)
    with edit_state() as state:
        for habit_id, dates in found.items():
            state["log"][habit_id] = sorted(dates | set(state["log"].get(habit_id, [])))


def main(args):
    command = args[0] if args else "get"
    if command == "sync":
        sync()
    elif command == "toggle":
        habit_id = args[1]
        # The widgets send the word: their own date can be a minute old at midnight
        day = {"today": date.today(), "yesterday": date.today() - timedelta(days=1)}.get(args[2])
        day = day or date.fromisoformat(args[2])
        with edit_state() as state:
            check_habit(state, habit_id)
            if day > date.today():
                sys.exit("That day has not happened yet")
            toggle(state["log"].setdefault(habit_id, []), day.isoformat())
    elif command == "log-week":
        with edit_state() as state:
            check_habit(state, args[1])
            log = state["log"].setdefault(args[1], [])
            free = [d.isoformat() for d in this_week(date.today()) if d.isoformat() not in log]
            if free:
                toggle(log, free[-1])
    elif command == "rest":
        with edit_state() as state:
            toggle(state["rest_days"], date.today().isoformat())
    elif command == "toggle-month":
        month = date.fromisoformat(args[1] + "-01")
        if month > date.today():
            sys.exit("That month has not started yet")
        with edit_state() as state:
            if month.year != state["year"]:
                sys.exit(f"Not a month of {state['year']}")
            toggle(state["savings"]["months"], args[1])
    elif command == "savings-set":
        monthly, percent = float(args[1]), float(args[2])
        if not (math.isfinite(monthly) and math.isfinite(percent)):
            sys.exit("Amount and percent must be numbers")
        with edit_state() as state:
            state["savings"].update(monthly=monthly, percent=percent)
    elif command != "get":
        sys.exit(__doc__)
    print(json.dumps(status(load_state(), date.today()), ensure_ascii=False))


if __name__ == "__main__":
    main(sys.argv[1:])
