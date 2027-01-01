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

    def test_lost_streak_only_when_yesterday_was_missed(self):
        state = self.goals.load_state()
        state["log"]["aws"] = ["2027-01-10", "2027-01-11"]
        lost = lambda day: self.goals.status(state, date(2027, 1, day))["habits"][1]["lost_streak"]
        self.assertEqual([lost(12), lost(13), lost(14)], [0, 2, 0])

    def test_savings_total(self):
        state = self.goals.load_state()
        state["savings"] = {"monthly": 100, "percent": 50, "start": "2026-11", "end": "2027-02",
                            "months": [], "amounts": {"2026-11": 40}}
        savings = self.goals.status(state, date(2027, 1, 3))["savings"]
        self.assertEqual((savings["saved"], savings["goal"]), (140, 340))
        state["savings"]["months"] = ["2027-01"]
        self.assertEqual(self.goals.status(state, date(2027, 1, 3))["savings"]["saved"], 240)
        self.assertEqual([m["key"] for m in savings["months"]], ["2026-11", "2026-12", "2027-01", "2027-02"])

    def test_savings_adjust_moves_saved_not_the_goal(self):
        self.run_command("savings-set", "100", "50")
        self.run_command("savings-period", "2020-01", "2020-03")
        savings = self.run_command("savings-adjust", "25")["savings"]
        self.assertEqual((savings["saved"], savings["goal"]), (325, 300))
        self.assertEqual(self.run_command("savings-adjust", "-40")["savings"]["saved"], 260)

    def test_milestones_come_sorted_with_their_countdown(self):
        self.run_command("milestone", "trip", "Trip", "2999-06-15")
        milestones = self.run_command("milestone", "launch", "Launch", "2999-01-30", "v2")["milestones"]
        self.assertEqual([m["id"] for m in milestones], ["launch", "trip"])
        self.assertEqual(milestones[0]["days"], (date(2999, 1, 30) - date.today()).days)
        self.assertEqual(milestones[0]["note"], "v2")
        self.assertEqual(milestones[1]["note"], "")

    def test_milestone_with_the_same_id_is_replaced(self):
        self.run_command("milestone", "trip", "Trip", "2999-05-01")
        milestones = self.run_command("milestone", "trip", "Trip v2", "2999-05-02")["milestones"]
        self.assertEqual([(m["name"], m["date"]) for m in milestones], [("Trip v2", "2999-05-02")])

    def test_milestone_remove(self):
        self.run_command("milestone", "trip", "Trip", "2999-05-01")
        self.assertEqual(self.run_command("milestone-remove", "trip")["milestones"], [])
        with self.assertRaises(SystemExit):
            self.goals.main(["milestone-remove", "trip"])

    def test_milestone_days_go_negative_once_past(self):
        state = self.goals.load_state()
        state["milestones"] = [{"id": "old", "name": "Old", "date": "2020-01-01", "note": ""}]
        self.assertEqual(self.goals.status(state, date(2020, 1, 3))["milestones"][0]["days"], -2)

    def test_milestone_icon_and_chip_round_trip(self):
        self.run_command("milestone", "launch", "Launch", "2999-01-30", "v2", "deloitte.svg", "#86bc25")
        milestone = self.run_command("get")["milestones"][0]
        self.assertEqual((milestone["icon"], milestone["chip"]), ("deloitte.svg", "#86bc25"))

    def test_milestone_upsert_replaces_icon_and_chip(self):
        self.run_command("milestone", "trip", "Trip", "2999-05-01", "", "car.svg", "#E31837")
        milestone = self.run_command("milestone", "trip", "Trip", "2999-05-02")["milestones"][0]
        self.assertEqual((milestone["icon"], milestone["chip"]), (None, None))

    def test_milestones_saved_without_icon_report_null(self):
        state = self.goals.load_state()
        state["milestones"] = [{"id": "old", "name": "Old", "date": "2020-01-01", "note": ""}]
        milestone = self.goals.status(state, date(2020, 1, 3))["milestones"][0]
        self.assertEqual((milestone["icon"], milestone["chip"]), (None, None))

    def test_past_dates_and_bad_ids_are_refused(self):
        for args in (["milestone", "Trip", "Trip", "2999-01-01"], ["milestone", "trip", "Trip", "2020-01-01"]):
            with self.assertRaises(SystemExit):
                self.goals.main(args)
        self.assertEqual(self.run_command("get")["milestones"], [])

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
