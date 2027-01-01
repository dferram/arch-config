import json
import os
import tempfile
import time
import unittest
from datetime import date, datetime
from pathlib import Path
from unittest import mock

from _load import load_bin


class RemindersTestCase(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        env = mock.patch.dict(os.environ, {"HOME": tmp.name, "TZ": "CST6"})
        env.start()
        self.addCleanup(time.tzset)
        self.addCleanup(env.stop)
        time.tzset()
        self.reminders = load_bin("hypr-reminders")
        self.assertEqual(self.reminders.DATA_FILE.parents[3], Path(tmp.name))


class RecurrenceTest(RemindersTestCase):
    def days(self, rem, *candidates):
        return [d for d in candidates if self.reminders.occurs_on(rem, date.fromisoformat(d))]

    def test_one_off(self):
        self.assertEqual(self.days({"date": "2027-01-05"}, "2027-01-04", "2027-01-05", "2027-01-06"), ["2027-01-05"])

    def test_weekly_on_chosen_days_inside_its_period(self):
        rem = {"date": "2027-01-06", "repeat": "weekly", "repeat_days": ["WE", "FR"], "repeat_until": "2027-01-15", "exdates": ["2027-01-08"]}
        self.assertEqual(self.days(rem, "2027-01-01", "2027-01-06", "2027-01-07", "2027-01-08", "2027-01-13", "2027-01-15", "2027-01-20"),
                         ["2027-01-06", "2027-01-13", "2027-01-15"])

    def test_weekly_without_days_keeps_the_weekday(self):
        self.assertEqual(self.days({"date": "2027-01-04", "repeat": "weekly"}, "2027-01-10", "2027-01-11"), ["2027-01-11"])

    def test_biweekly_skips_a_week(self):
        self.assertEqual(self.days({"date": "2027-01-04", "repeat": "biweekly"}, "2027-01-11", "2027-01-18"), ["2027-01-18"])

    def test_weekdays(self):
        self.assertEqual(self.days({"date": "2027-01-01", "repeat": "weekdays"}, "2027-01-02", "2027-01-03", "2027-01-04"), ["2027-01-04"])

    def test_day_31_moves_to_the_end_of_short_months(self):
        self.assertEqual(self.days({"date": "2027-01-31", "repeat": "monthly"}, "2027-02-27", "2027-02-28", "2027-03-30", "2027-03-31"),
                         ["2027-02-28", "2027-03-31"])

    def test_leap_birthday(self):
        self.assertEqual(self.days({"date": "2024-02-29", "repeat": "yearly"}, "2027-02-28", "2027-03-01", "2028-02-28", "2028-02-29"),
                         ["2027-02-28", "2028-02-29"])

    def test_damaged_dates_never_occur(self):
        self.assertEqual(self.days({"date": "soon", "repeat": "daily"}, "2027-01-01"), [])


class GoogleFormatTest(RemindersTestCase):
    def test_the_last_day_survives_the_round_trip(self):
        # UNTIL is in UTC, where the evening in Mexico is already the next day
        rem = {"repeat": "weekly", "repeat_days": ["MO"], "repeat_until": "2027-06-30"}
        rule = self.reminders.build_gcal_rrule(rem)
        self.assertEqual(rule, ["RRULE:FREQ=WEEKLY;BYDAY=MO;UNTIL=20270701T055959Z"])
        self.assertEqual(self.reminders.parse_gcal_rrule(rule)[:3], ("weekly", ["MO"], "2027-06-30"))

    def test_every_repeat_survives_the_round_trip(self):
        for repeat in self.reminders.VALID_REPEATS:
            rule = self.reminders.build_gcal_rrule({"repeat": repeat})
            self.assertEqual(self.reminders.parse_gcal_rrule(rule)[0], repeat)

    def test_count_becomes_an_end_date(self):
        parse = self.reminders.parse_gcal_rrule
        self.assertEqual(parse(["RRULE:FREQ=DAILY;COUNT=3"], "2027-01-04")[2], "2027-01-06")
        self.assertEqual(parse(["RRULE:FREQ=WEEKLY;BYDAY=MO,WE;COUNT=3"], "2027-01-04")[2], "2027-01-11")

    def test_event_keeps_title_category_notes_and_length(self):
        rem = {"title": "Cindy workout", "category": "Sport", "date": "2027-01-06", "time": "19:00", "duration_min": 45, "notes": "20 min"}
        payload = self.reminders.gcal_payload_from_reminder(rem)
        self.assertEqual(payload["start"]["dateTime"], "2027-01-06T19:00:00-06:00")
        fields = self.reminders.reminder_fields_from_gcal(payload)
        self.assertEqual({k: fields[k] for k in rem}, rem)
        self.assertFalse(fields["all_day"])

    def test_all_day_event(self):
        payload = self.reminders.gcal_payload_from_reminder({"title": "Trip", "date": "2027-01-31", "all_day": True})
        self.assertEqual((payload["start"], payload["end"]), ({"date": "2027-01-31"}, {"date": "2027-02-01"}))
        self.assertTrue(self.reminders.reminder_fields_from_gcal(payload)["all_day"])


class FakeCalendar:
    """Google Calendar with the calls that sync_gcal makes."""

    def __init__(self):
        self.events = {}
        self.clock = 0

    def stamp(self, event):
        self.clock += 1
        event["updated"] = f"2020-01-01T00:00:{self.clock:02d}Z"
        return dict(event)

    def list_events(self, calendar_id="primary"):
        return [dict(e) for e in self.events.values()]

    def insert_event(self, payload):
        gid = f"g{len(self.events) + 1}"
        self.events[gid] = {"id": gid, "status": "confirmed", **payload}
        return self.stamp(self.events[gid])

    def patch_event(self, gid, payload):
        self.events[gid].update(payload)
        return self.stamp(self.events[gid])

    def delete_event(self, gid):
        self.events[gid]["status"] = "cancelled"


class SyncTest(RemindersTestCase):
    def setUp(self):
        super().setUp()
        self.calendar = FakeCalendar()
        patch = mock.patch.object(self.reminders, "GCalClient", lambda: self.calendar)
        patch.start()
        self.addCleanup(patch.stop)

    def add(self, title="Read", **options):
        return self.reminders.add_reminder(title, "2027-01-04", "21:30", "Personal", sync_bg=False, **options)["id"]

    def saved(self):
        return json.loads(self.reminders.DATA_FILE.read_text())

    def test_new_reminder_is_pushed_once(self):
        self.add()
        self.assertEqual(self.reminders.sync_gcal()["pushed_new"], 1)
        again = self.reminders.sync_gcal()
        self.assertEqual([again[k] for k in ("pushed_new", "pulled_new", "updated_to_gcal", "updated_from_gcal")], [0, 0, 0, 0])
        self.assertEqual(len(self.calendar.events), 1)

    def test_local_edit_reaches_google(self):
        rem_id = self.add(repeat="daily", repeat_until="2027-01-31")
        self.reminders.sync_gcal()
        self.reminders.edit_reminder(rem_id, time_str="19:00", repeat_until="2027-06-30", sync_bg=False)
        self.assertEqual(self.reminders.sync_gcal()["updated_to_gcal"], 1)
        event = self.calendar.events["g1"]
        self.assertIn("T19:00", event["start"]["dateTime"])
        self.assertIn("UNTIL=20270701", event["recurrence"][0])

    def test_google_edit_reaches_the_laptop(self):
        self.add()
        self.reminders.sync_gcal()
        self.calendar.events["g1"]["summary"] = "[Personal] Read 15 minutes"
        self.calendar.stamp(self.calendar.events["g1"])
        self.assertEqual(self.reminders.sync_gcal()["updated_from_gcal"], 1)
        self.assertEqual(self.saved()[0]["title"], "Read 15 minutes")

    def test_deleting_on_either_side_deletes_on_the_other(self):
        first, _ = self.add("Read"), self.add("Water plants")
        self.reminders.sync_gcal()
        self.reminders.delete_reminder(first, sync_bg=False)
        gone = next(gid for gid, e in self.calendar.events.items() if "Water" in e["summary"])
        self.calendar.delete_event(gone)
        self.reminders.sync_gcal()
        self.assertEqual(self.saved(), [])
        self.assertEqual({e["status"] for e in self.calendar.events.values()}, {"cancelled"})

    def test_a_cancelled_day_of_a_series_is_skipped(self):
        self.add(repeat="daily")
        self.reminders.sync_gcal()
        self.calendar.events["x"] = {"id": "x", "status": "cancelled", "recurringEventId": "g1", "originalStartTime": {"dateTime": "2027-01-05T21:30:00-06:00"}}
        self.reminders.sync_gcal()
        self.assertEqual(self.saved()[0]["exdates"], ["2027-01-05"])

    def test_dry_run_changes_nothing(self):
        self.add()
        before = self.saved()
        self.assertEqual(self.reminders.sync_gcal(dry_run=True)["pushed_new"], 1)
        self.assertEqual((self.saved(), self.calendar.events), (before, {}))


class SportsNotificationTest(RemindersTestCase):
    def test_classify_sport(self):
        classify = self.reminders.classify_sport
        self.assertEqual(classify({"title": "Pelicans @ Lakers", "category": "NBA"}), "nba")
        self.assertEqual(classify({"title": "Australian Grand Prix", "category": "F1"}), "f1")
        self.assertEqual(classify({"title": "Monaco GP Qualifying", "category": "F1"}), "f1")
        self.assertEqual(classify({"title": "Partido alumnos vs exalumnos", "category": "Troyanos"}), "match")
        self.assertEqual(classify({"title": "Cindy workout", "category": "Sport"}), "workout")
        self.assertEqual(classify({"title": "Gym - morning", "category": "Personal"}), "workout")
        self.assertEqual(classify({"title": "NBA Draft", "category": "NBA"}), "nba")
        self.assertEqual(classify({"title": "Alcacio Project Deadline", "category": "Projects"}), "")
        self.assertEqual(classify({"title": "Examen final", "category": "School"}), "")
        self.assertEqual(classify({"title": "Examen final", "category": "Troyanos"}), "")

    def test_format_reminder_title_upcoming_and_due(self):
        fmt = self.reminders.format_reminder_title
        nba = {"title": "Pelicans @ Lakers", "category": "NBA"}
        nba_draft = {"title": "NBA Draft", "category": "NBA"}
        f1_race = {"title": "Australian Grand Prix", "category": "F1"}
        f1_quali = {"title": "Monaco GP Qualifying", "category": "F1"}
        match = {"title": "Partido alumnos vs exalumnos", "category": "Troyanos"}
        soccer = {"title": "Champions League Final", "category": "Sport"}
        workout1 = {"title": "Cindy workout", "category": "Sport"}
        workout2 = {"title": "Gym - morning", "category": "Personal"}
        project = {"title": "Alcacio Project Deadline", "category": "Projects"}
        exam = {"title": "Examen final", "category": "Troyanos"}

        self.assertEqual(fmt(nba, mins_left=5, due=False), "Pelicans @ Lakers in 5 min")
        self.assertEqual(fmt(nba, due=True), "Tip-off: Pelicans @ Lakers")
        self.assertEqual(fmt(nba_draft, due=True), "NBA Draft")

        self.assertEqual(fmt(f1_race, mins_left=5, due=False), "Australian Grand Prix in 5 min")
        self.assertEqual(fmt(f1_race, due=True), "Lights out: Australian Grand Prix")
        self.assertEqual(fmt(f1_quali, due=True), "Green light: Monaco GP Qualifying")

        self.assertEqual(fmt(match, mins_left=5, due=False), "Partido alumnos vs exalumnos in 5 min")
        self.assertEqual(fmt(match, due=True), "Game time: Partido alumnos vs exalumnos")
        self.assertEqual(fmt(soccer, due=True), "Kickoff: Champions League Final")

        self.assertEqual(fmt(workout1, mins_left=5, due=False), "Cindy workout in 5 min")
        self.assertEqual(fmt(workout1, due=True), "Cindy workout")
        self.assertEqual(fmt(workout2, due=True), "Gym - morning")

        self.assertEqual(fmt(project, mins_left=5, due=False), "Reminder in 5 min: Alcacio Project Deadline")
        self.assertEqual(fmt(project, due=True), "Event Due: Alcacio Project Deadline")
        self.assertEqual(fmt(exam, due=True), "Event Due: Examen final")

        for sport_rem in (nba, nba_draft, f1_race, f1_quali, match, soccer, workout1, workout2):
            self.assertNotIn("Event Due", fmt(sport_rem, mins_left=5, due=False))
            self.assertNotIn("Event Due", fmt(sport_rem, due=True))
        self.assertNotIn("Tip-off", fmt(nba_draft, due=True))

    def test_check_and_notify_uses_sport_titles(self):
        class FixedDateTime(datetime):
            @classmethod
            def now(cls, tz=None):
                return cls(2027, 1, 6, 19, 0, 0)

        due_str, due_time = "2027-01-06", "19:00"
        soon_str, soon_time = "2027-01-06", "19:05"

        cases = [
            {"id": "1", "title": "Pelicans @ Lakers", "category": "NBA", "date": due_str, "time": due_time, "repeat": "none", "notified_5min": True, "notified_due": False},
            {"id": "2", "title": "Australian Grand Prix", "category": "F1", "date": due_str, "time": due_time, "repeat": "none", "notified_5min": True, "notified_due": False},
            {"id": "3", "title": "Monaco GP Qualifying", "category": "F1", "date": due_str, "time": due_time, "repeat": "none", "notified_5min": True, "notified_due": False},
            {"id": "4", "title": "Partido alumnos vs exalumnos", "category": "Troyanos", "date": due_str, "time": due_time, "repeat": "none", "notified_5min": True, "notified_due": False},
            {"id": "5", "title": "Cindy workout", "category": "Sport", "date": due_str, "time": due_time, "repeat": "none", "notified_5min": True, "notified_due": False},
            {"id": "6", "title": "Gym - morning", "category": "Personal", "date": soon_str, "time": soon_time, "repeat": "none", "notified_5min": False, "notified_due": False},
            {"id": "7", "title": "Alcacio Project Deadline", "category": "Projects", "date": due_str, "time": due_time, "repeat": "none", "notified_5min": True, "notified_due": False},
        ]

        with mock.patch.object(self.reminders, "datetime", FixedDateTime), \
                mock.patch.object(self.reminders.subprocess, "run") as run_mock, \
                mock.patch.object(self.reminders, "play_sound") as sound_mock:
            self.reminders.check_and_notify(cases)

        titles = [call.args[0][-2] for call in run_mock.call_args_list]
        bodies = [call.args[0][-1] for call in run_mock.call_args_list]
        self.assertEqual(titles, [
            "Tip-off: Pelicans @ Lakers",
            "Lights out: Australian Grand Prix",
            "Green light: Monaco GP Qualifying",
            "Game time: Partido alumnos vs exalumnos",
            "Cindy workout",
            "Gym - morning in 5 min",
            "Event Due: Alcacio Project Deadline",
        ])
        self.assertEqual(bodies[0], "NBA · 19:00")
        self.assertEqual(bodies[5], "Personal · 19:05")
        for sport_title in titles[:-1]:
            self.assertNotIn("Event Due", sport_title)
        self.assertEqual(sound_mock.call_count, len(cases))


if __name__ == "__main__":
    unittest.main()
