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
  goals.py toggle-month <YYYY-MM>    count the current month before it ends
  goals.py savings-set <amount per month> <percent of pay>
  goals.py savings-period <YYYY-MM> <YYYY-MM>
  goals.py savings-month <YYYY-MM> <amount>     for a month that differs
  goals.py savings-adjust <amount>          correction added to the saved total
  goals.py milestone <id> <name> <YYYY-MM-DD> [note] [icon] [chip]
  goals.py milestone-remove <id>
"""

import fcntl
import json
import math
import re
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
        {"id": "aws", "name": "AWS", "title": "AWS Cloud Architect", "category": "Course",
         "per_week": 7},
        {"id": "read", "name": "Reading", "title": "Read 15 minutes", "category": "Personal", "per_week": 7},
        {"id": "workout", "name": "Workouts", "title": "Workout", "category": "Sport", "per_week": 4},
        {"id": "basketball", "name": "Basketball", "title": "Basketball", "category": "Sport", "per_week": 1},
    ],
    # Monday to Sunday; a workout in the calendar replaces the one planned for that day
    "plan": ["Upper A", "Basketball", "Cindy", "Basketball", "Upper B", "Lower", "Basketball"],
    "optional": [6],  # days of the plan that are fine to skip, Monday is 0
    "evening": [
        {"time": "06:00", "name": "Wake up", "icon": "wake"},
        {"time": "19:00", "name": "Stop working", "icon": "work"},
        {"time": "20:00", "name": "Be present", "icon": "heart"},
        {"time": "21:30", "name": "Phone off", "note": "read", "icon": "phone"},
        {"time": "22:00", "name": "In bed", "icon": "bed"},
    ],
    "log": {},
    "milestones": [],
    # "amounts" holds the months that got something other than "monthly"
    "savings": {"monthly": 0, "percent": 0, "start": "2027-01", "end": "2027-12", "months": [], "amounts": {}, "adjust": 0},
}


def load_state():
    # A damaged file must raise: falling back to the defaults would erase the log on the next save.
    if not GOALS_FILE.exists():
        return json.loads(json.dumps(DEFAULTS))
    defaults = json.loads(json.dumps(DEFAULTS))
    state = {**defaults, **json.loads(GOALS_FILE.read_text(encoding="utf-8"))}
    state["savings"] = {**defaults["savings"], **state["savings"]}
    return state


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
    amount = lambda key: savings["amounts"].get(key, savings["monthly"])
    months = [{
        "key": key,
        # A month counts once it ends; "months" lists the ones logged before that
        "done": key in savings["months"] or key < today.isoformat()[:7],
    } for key in month_range(savings["start"], savings["end"])]
    return {
        "year": year,
        "habits": habits,
        "plan": state["plan"],
        "optional": state["optional"],
        "evening": sorted(state["evening"], key=lambda e: e["time"]),
        "savings": {
            "monthly": savings["monthly"],
            "percent": savings["percent"],
            "months": months,
            "saved": savings.get("adjust", 0) + sum(amount(m["key"]) for m in months if m["done"]),
            "goal": sum(amount(m["key"]) for m in months),
        },
        "milestones": [
            {"icon": None, "chip": None, **m, "days": (date.fromisoformat(m["date"]) - today).days}
            for m in sorted(state["milestones"], key=lambda m: m["date"])
        ],
    }


def month_range(start, end):
    first, last = (int(k[:4]) * 12 + int(k[5:]) - 1 for k in (start, end))
    return [f"{m // 12}-{m % 12 + 1:02d}" for m in range(first, last + 1)]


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
    elif command == "toggle-month":
        month = date.fromisoformat(args[1] + "-01")
        if month > date.today():
            sys.exit("That month has not started yet")
        with edit_state() as state:
            if args[1] not in month_range(state["savings"]["start"], state["savings"]["end"]):
                sys.exit("That month is outside the savings period")
            toggle(state["savings"]["months"], args[1])
    elif command == "savings-set":
        monthly, percent = float(args[1]), float(args[2])
        if not (math.isfinite(monthly) and math.isfinite(percent)):
            sys.exit("Amount and percent must be numbers")
        with edit_state() as state:
            state["savings"].update(monthly=monthly, percent=percent)
    elif command == "savings-period":
        start, end = (date.fromisoformat(a + "-01").isoformat()[:7] for a in args[1:3])
        if start > end:
            sys.exit("The period ends before it starts")
        with edit_state() as state:
            state["savings"].update(start=start, end=end)
    elif command == "savings-month":
        key, value = date.fromisoformat(args[1] + "-01").isoformat()[:7], float(args[2])
        if not math.isfinite(value):
            sys.exit("Amount must be a number")
        with edit_state() as state:
            state["savings"]["amounts"][key] = value
    elif command == "savings-adjust":
        delta = float(args[1])
        if not math.isfinite(delta):
            sys.exit("Amount must be a number")
        with edit_state() as state:
            state["savings"]["adjust"] = delta
    elif command == "milestone":
        milestone_id = args[1]
        if not re.fullmatch(r"[a-z0-9-]+", milestone_id):
            sys.exit("The id goes in lowercase-kebab")
        day = date.fromisoformat(args[3])
        if day < date.today():
            sys.exit("That date already passed")
        if len(args) > 6 and not re.fullmatch(r"#[0-9a-fA-F]{6}", args[6]):
            sys.exit("The chip goes as #RRGGBB")
        with edit_state() as state:
            entry = {"id": milestone_id, "name": args[2], "date": day.isoformat(),
                     "note": args[4] if len(args) > 4 else "",
                     "icon": args[5] if len(args) > 5 else None,
                     "chip": args[6] if len(args) > 6 else None}
            state["milestones"] = [m for m in state["milestones"] if m["id"] != milestone_id] + [entry]
    elif command == "milestone-remove":
        with edit_state() as state:
            remaining = [m for m in state["milestones"] if m["id"] != args[1]]
            if len(remaining) == len(state["milestones"]):
                sys.exit(f"No milestone {args[1]}")
            state["milestones"] = remaining
    elif command != "get":
        sys.exit(__doc__)
    print(json.dumps(status(load_state(), date.today()), ensure_ascii=False))


if __name__ == "__main__":
    main(sys.argv[1:])
