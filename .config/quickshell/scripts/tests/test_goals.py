import io
import json
import os
import tempfile
import unittest
from contextlib import redirect_stdout
from datetime import date
from pathlib import Path
from unittest import mock

from _load import load


class GoalsTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        with mock.patch.dict(os.environ, {"HOME": tmp.name}):
            self.goals = load("goals.py")
        self.assertEqual(self.goals.GOALS_FILE.parents[3], Path(tmp.name))

    def run_command(self, *args):
        out = io.StringIO()
        with redirect_stdout(out):
            self.goals.main(list(args))
        return json.loads(out.getvalue())

    def test_daily_streak_survives_until_the_day_ends(self):
        done = {"2027-01-10", "2027-01-11"}
        self.assertEqual(self.goals.streak(done, 7, date(2027, 1, 12)), 2)
        self.assertEqual(self.goals.streak(done, 7, date(2027, 1, 13)), 0)

    def test_weekly_streak_counts_weeks_on_any_day(self):
        done = {"2027-01-04", "2027-01-07", "2027-01-10"}
        self.assertEqual(self.goals.streak(done, 3, date(2027, 1, 13)), 1)
        self.assertEqual(self.goals.streak(done, 3, date(2027, 1, 18)), 0)
        done |= {"2027-01-11", "2027-01-12", "2027-01-13"}
        self.assertEqual(self.goals.streak(done, 3, date(2027, 1, 13)), 2)

    def test_toggle_is_kept_and_reverts(self):
        today = date.today().isoformat()
        self.assertTrue(self.run_command("toggle", "aws", "today")["habits"][1]["done_today"])
        self.assertTrue(self.run_command("get")["habits"][1]["done_today"])
        self.assertFalse(self.run_command("toggle", "aws", today)["habits"][1]["done_today"])

    def test_future_dates_and_unknown_habits_are_refused(self):
        for args in (["toggle", "aws", "2999-01-01"], ["toggle", "nope", "2020-01-01"], ["toggle-month", "2999-01"],
                     ["toggle-month", "2020-01"], ["savings-set", "nan", "50"]):
            with self.assertRaises(SystemExit):
                self.goals.main(args)

    def test_log_week_uses_today_then_earlier_days(self):
        with mock.patch.object(self.goals, "date", wraps=date) as fake:
            fake.today.return_value = date(2027, 1, 13)
            for expected in (["2027-01-13"], ["2027-01-12", "2027-01-13"],
                             ["2027-01-11", "2027-01-12", "2027-01-13"], ["2027-01-11", "2027-01-12", "2027-01-13"]):
                week = self.run_command("log-week", "workout")["habits"][2]["week"]
                self.assertEqual([d["date"] for d in week], expected)

    def test_lost_streak_only_when_yesterday_was_missed(self):
        state = self.goals.load_state()
        state["log"]["aws"] = ["2027-01-10", "2027-01-11"]
        lost = lambda day: self.goals.status(state, date(2027, 1, day))["habits"][1]["lost_streak"]
        self.assertEqual([lost(12), lost(13), lost(14)], [0, 2, 0])

    def test_rest_day_reverts(self):
        self.assertTrue(self.run_command("rest")["rest_today"])
        self.assertFalse(self.run_command("rest")["rest_today"])

    def test_savings_total(self):
        state = self.goals.load_state()
        state["savings"] = {"monthly": 100, "percent": 50, "months": ["2027-01", "2027-02", "2026-12"]}
        savings = self.goals.status(state, date(2027, 2, 3))["savings"]
        self.assertEqual((savings["months_saved"], savings["saved"], savings["goal"]), (2, 200, 1200))
        self.assertEqual([m["open"] for m in savings["months"]].count(True), 2)

    def test_damaged_file_is_not_overwritten(self):
        self.goals.DATA_DIR.mkdir(parents=True)
        self.goals.GOALS_FILE.write_text("{")
        with self.assertRaises(ValueError):
            self.goals.main(["toggle", "aws", "2020-01-01"])
        self.assertEqual(self.goals.GOALS_FILE.read_text(), "{")

    def test_sync_failure_keeps_the_log(self):
        self.run_command("toggle", "leetcode", "2020-01-01")
        with mock.patch.object(self.goals, "solved_dates", side_effect=OSError("offline")), \
                mock.patch("sys.stderr", io.StringIO()):
            self.run_command("sync")
        self.assertEqual(self.goals.load_state()["log"]["leetcode"], ["2020-01-01"])


if __name__ == "__main__":
    unittest.main()
