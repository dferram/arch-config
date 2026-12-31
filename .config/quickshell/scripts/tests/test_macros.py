import io
import json
import os
import tempfile
import unittest
from contextlib import redirect_stdout
from datetime import date, timedelta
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

    def test_entries_add_up_and_undo_drops_the_last(self):
        self.run_command("add", "180", "18", "", "6")
        total = self.run_command("add", "500", "40", "60", "10.4")["total"]
        self.assertEqual(total, {"kcal": 680, "protein": 58, "carbs": 60, "fat": 16})
        self.assertEqual(self.run_command("undo")["total"]["kcal"], 180)
        self.run_command("undo")
        self.assertEqual(self.run_command("undo")["total"]["kcal"], 0)

    def test_calories_come_from_the_grams_only_when_left_empty(self):
        self.assertEqual(self.run_command("add", "", "10", "20", "5")["total"]["kcal"], 165)
        self.assertEqual(self.run_command("add", "0", "10", "0", "0")["total"]["kcal"], 165)

    def test_a_negative_number_corrects_but_never_goes_below_zero(self):
        self.run_command("add", "300", "20", "0", "0")
        self.assertEqual(self.run_command("add", "-100", "-50", "", "")["total"], {"kcal": 200, "protein": 0, "carbs": 0, "fat": 0})

    def test_each_day_starts_empty(self):
        entry = dict(zip(self.macros.FIELDS, (300, 10, 50, 6)))
        with self.macros.edit_state() as state:
            state["log"][(date.today() - timedelta(days=1)).isoformat()] = [entry]
        self.assertEqual(self.run_command("get")["total"]["kcal"], 0)

    def test_bad_input_writes_nothing(self):
        for args in (["add", "x", "1", "1", "1"], ["add", "nan", "1", "1", "1"], ["add", "100"], ["goal", "0", "1", "1", "1"],
                     ["goal", "2000", "-1", "1", "1"], ["eat"]):
            with self.assertRaises(SystemExit, msg=args):
                self.macros.main(args)
        self.run_command("add", "", "", "", "")
        self.assertFalse(self.macros.MACROS_FILE.exists())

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
