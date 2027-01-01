import json
import os
import tempfile
import unittest
from datetime import datetime
from pathlib import Path
from unittest import mock

from _load import load


class F1CalendarCacheTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        home = Path(tmp.name).resolve()
        with mock.patch.dict(os.environ, {"HOME": str(home)}):
            self.helper = load("desktop-widgets-helper.py")
        self.helper.DATA_DIR.mkdir(parents=True, exist_ok=True)
        self.cache_file = self.helper.DATA_DIR / "f1_calendar_cache.json"

    def test_fresh_cache_is_returned_without_network(self):
        payload = {
            "2026-05-24": {
                "raceName": "Monaco Grand Prix",
                "session": "Gran Premio (Carrera)",
                "sessionShort": "Race",
                "round": "Round 7 / 24",
                "circuit": "Circuit de Monaco",
                "location": "Monte-Carlo, Monaco",
                "time": "13:00:00Z",
                "isRace": True,
            }
        }
        self.cache_file.write_text(
            json.dumps({"_timestamp": datetime.now().timestamp(), "payload": payload}),
            encoding="utf-8",
        )

        def fail_fetch(*args, **kwargs):
            raise AssertionError("_fetch_json should not be called when cache is fresh")

        with mock.patch.object(self.helper, "_fetch_json", side_effect=fail_fetch):
            result = self.helper.get_f1_calendar()

        self.assertEqual(result, payload)

    def test_cache_miss_writes_atomically_and_subsequent_call_hits_cache(self):
        api_response = {
            "MRData": {
                "RaceTable": {
                    "Races": [
                        {
                            "raceName": "Italian Grand Prix",
                            "round": "16",
                            "date": "2026-09-06",
                            "time": "13:00:00Z",
                            "Circuit": {
                                "circuitName": "Autodromo Nazionale di Monza",
                                "Location": {"locality": "Monza", "country": "Italy"},
                            },
                        }
                    ]
                }
            }
        }

        with mock.patch.object(self.helper, "_fetch_json", return_value=api_response) as fetch_mock:
            first = self.helper.get_f1_calendar()
            self.assertEqual(fetch_mock.call_count, 1)

        self.assertIn("2026-09-06", first)
        self.assertTrue(self.cache_file.exists())
        self.assertFalse(self.cache_file.with_suffix(".tmp").exists())

        with mock.patch.object(self.helper, "_fetch_json", side_effect=AssertionError("unexpected fetch")):
            second = self.helper.get_f1_calendar()

        self.assertEqual(second, first)


if __name__ == "__main__":
    unittest.main()
