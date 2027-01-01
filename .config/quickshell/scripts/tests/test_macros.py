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


class MacrosTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        with mock.patch.dict(os.environ, {"HOME": tmp.name}):
            self.macros = load("macros.py")
        self.assertEqual(self.macros.MACROS_FILE.parents[3], Path(tmp.name))

    def run_command(self, *args):
        out = io.StringIO()
        with redirect_stdout(out):
            self.macros.main(list(args))
        return json.loads(out.getvalue())

    def on(self, day, *args):
        with mock.patch.object(self.macros, "date", wraps=date) as clock:
            clock.today.return_value = date.fromisoformat(day)
            return self.run_command(*args)

    def eaten(self, total):
        return [total[k] for k in self.macros.FIELDS]

    def test_entries_add_up(self):
        self.run_command("add", "180", "18", "", "6")
        self.assertEqual(self.eaten(self.run_command("add", "500", "40", "60", "10.4")["total"]), [680, 58, 60, 16])

    def test_set_replaces_what_the_day_had(self):
        self.on("2027-01-04", "add", "300", "20", "30", "10")
        self.on("2027-01-04", "add", "700", "50", "60", "20")
        self.assertEqual(self.eaten(self.on("2027-01-04", "set", "2027-01-04", "900", "65", "80", "30")["total"]), [900, 65, 80, 30])

    def test_a_day_set_to_nothing_leaves_the_history(self):
        self.on("2027-01-04", "add", "300", "20", "30", "10")
        self.assertEqual(self.on("2027-01-04", "set", "2027-01-04", "", "", "", "0")["days"], {})

    def test_the_day_starts_over_at_midnight_and_the_last_one_is_kept(self):
        self.on("2027-01-04", "add", "300", "20", "30", "10")
        result = self.on("2027-01-05", "get")
        self.assertEqual(self.eaten(result["total"]), [0, 0, 0, 0])
        self.assertEqual({d: t["kcal"] for d, t in result["days"].items()}, {"2027-01-04": 300})

    def test_a_past_day_can_be_corrected(self):
        self.on("2027-01-04", "add", "300", "20", "30", "10")
        result = self.on("2027-01-05", "set", "2027-01-04", "400", "20", "30", "10")
        self.assertEqual((result["days"]["2027-01-04"]["kcal"], result["total"]["kcal"]), (400, 0))

    def test_estimated_calories_are_marked(self):
        self.assertTrue(self.run_command("add", "", "10", "20", "5")["total"]["estimated"])
        self.assertFalse(self.run_command("add", "200", "10", "20", "5")["total"]["estimated"])

    def test_calories_come_from_the_grams_only_when_left_empty(self):
        self.assertEqual(self.run_command("add", "", "10", "20", "5")["total"]["kcal"], 165)
        self.assertEqual(self.run_command("add", "0", "10", "0", "0")["total"]["kcal"], 165)

    def test_bad_input_writes_nothing(self):
        for args in (["add", "x", "1", "1", "1"], ["add", "nan", "1", "1", "1"], ["add", "100"], ["goal", "0", "1", "1", "1"],
                     ["goal", "2000", "-1", "1", "1"], ["add", "-100", "1", "1", "1"], ["eat"],
                     ["set", "2999-01-01", "1", "1", "1", "1"], ["set", "2027-01-04", "1"], ["set", "tomorrow", "1", "1", "1", "1"]):
            with self.assertRaises(SystemExit, msg=args):
                self.macros.main(args)
        self.run_command("add", "", "", "", "")
        self.assertFalse(self.macros.MACROS_FILE.exists())

    def test_a_meal_is_kept_on_the_entry_and_grouped(self):
        result = self.run_command("add", "lunch", "500", "40", "60", "10")
        entry = result["entries"][date.today().isoformat()][0]
        self.assertEqual((entry["meal"], entry["kcal"]), ("lunch", 500))

    def test_add_with_a_date_and_meal_writes_to_that_day(self):
        result = self.on("2027-01-05", "add", "2027-01-04", "dinner", "700", "50", "60", "20")
        self.assertEqual(result["entries"]["2027-01-04"][0]["meal"], "dinner")
        self.assertEqual((result["days"]["2027-01-04"]["kcal"], result["total"]["kcal"]), (700, 0))

    def test_edit_replaces_the_entry_by_index(self):
        self.on("2027-01-04", "add", "300", "20", "30", "10")
        self.on("2027-01-04", "add", "snack", "200", "10", "20", "5")
        result = self.on("2027-01-04", "edit", "2027-01-04", "1", "breakfast", "250", "15", "25", "8")
        entries = result["entries"]["2027-01-04"]
        self.assertEqual((entries[0]["kcal"], entries[1]["kcal"], entries[1]["meal"]), (300, 250, "breakfast"))
        self.assertEqual(result["days"]["2027-01-04"]["kcal"], 550)

    def test_remove_drops_the_entry_and_an_empty_day(self):
        self.on("2027-01-04", "add", "300", "20", "30", "10")
        self.on("2027-01-04", "add", "200", "10", "20", "5")
        result = self.on("2027-01-05", "remove", "2027-01-04", "0")
        self.assertEqual([e["kcal"] for e in result["entries"]["2027-01-04"]], [200])
        result = self.on("2027-01-05", "remove", "2027-01-04", "0")
        self.assertNotIn("2027-01-04", result["days"])
        self.assertNotIn("2027-01-04", result["entries"])

    def test_add_without_a_meal_keeps_no_meal_key(self):
        result = self.run_command("add", "500", "40", "60", "10")
        self.assertNotIn("meal", result["entries"][date.today().isoformat()][0])

    def test_goal(self):
        self.assertIsNone(self.run_command("get")["goal"])
        self.assertEqual(self.run_command("goal", "2400", "150", "280", "70")["goal"], {"kcal": 2400, "protein": 150, "carbs": 280, "fat": 70})
        self.assertIsNone(self.run_command("goal", "off")["goal"])

    def test_a_damaged_file_is_not_overwritten(self):
        self.macros.DATA_DIR.mkdir(parents=True)
        self.macros.MACROS_FILE.write_text("{broken")
        with self.assertRaises(ValueError):
            self.macros.main(["add", "100", "1", "1", "1"])
        self.assertEqual(self.macros.MACROS_FILE.read_text(), "{broken")

    def test_file_is_private(self):
        self.run_command("add", "180", "", "", "")
        self.assertEqual(self.macros.MACROS_FILE.stat().st_mode & 0o777, 0o600)


if __name__ == "__main__":
    unittest.main()
