import io
import json
import os
import stat
import sys
import tempfile
import time
import unittest
from contextlib import redirect_stdout
from unittest import mock

from _load import load


class StocksFeedCacheTest(unittest.TestCase):
    def _load_with_home(self, tmp):
        with mock.patch.dict(os.environ, {"HOME": tmp}):
            return load("stocks-feed.py")

    def test_fresh_cache_skips_network(self):
        with tempfile.TemporaryDirectory() as tmp:
            mod = self._load_with_home(tmp)
            cached_data = {
                "stocks": [{"sym": "AAPL", "name": "Apple", "price": 200.0, "chg": 1.5}],
                "fx": [],
                "ts": "10:00",
            }
            mod.CACHE.parent.mkdir(parents=True, exist_ok=True)
            mod.CACHE.write_text(
                json.dumps({"fetchedAt": time.time(), "data": cached_data}),
                encoding="utf-8",
            )

            buf = io.StringIO()
            with (
                mock.patch.object(sys, "argv", ["stocks-feed.py"]),
                mock.patch.object(mod, "http_get") as http_mock,
                redirect_stdout(buf),
            ):
                mod.main()

            http_mock.assert_not_called()
            self.assertEqual(json.loads(buf.getvalue()), cached_data)

    def test_force_bypasses_cache_and_writes_private_mode(self):
        with tempfile.TemporaryDirectory() as tmp:
            mod = self._load_with_home(tmp)
            old_data = {
                "stocks": [{"sym": "OLD", "name": "Old", "price": 1.0, "chg": 0.0}],
                "fx": [],
                "ts": "09:00",
            }
            mod.CACHE.parent.mkdir(parents=True, exist_ok=True)
            mod.CACHE.write_text(
                json.dumps({"fetchedAt": time.time(), "data": old_data}),
                encoding="utf-8",
            )

            def fake_http_get(url, timeout=10):
                if "yahoo.com" in url:
                    return json.dumps({
                        "chart": {
                            "result": [{
                                "meta": {
                                    "regularMarketPrice": 150.0,
                                    "chartPreviousClose": 140.0,
                                }
                            }]
                        }
                    })
                if "coinbase.com" in url:
                    return json.dumps({"last": "50000", "open": "48000"})
                return json.dumps({
                    "rates": {
                        "2026-01-01": {"MXN": 17.0},
                        "2026-01-02": {"MXN": 17.5},
                    }
                })

            buf = io.StringIO()
            with (
                mock.patch.object(sys, "argv", ["stocks-feed.py", "--force"]),
                mock.patch.object(mod, "http_get", side_effect=fake_http_get) as http_mock,
                redirect_stdout(buf),
            ):
                mod.main()

            self.assertGreater(http_mock.call_count, 0)
            out = json.loads(buf.getvalue())
            self.assertTrue(out["stocks"])
            self.assertTrue(out["fx"])
            self.assertNotEqual(out["stocks"][0]["sym"], "OLD")
            self.assertEqual(stat.S_IMODE(mod.CACHE.stat().st_mode), 0o600)
            saved = json.loads(mod.CACHE.read_text(encoding="utf-8"))
            self.assertEqual(saved["data"], out)

    def test_offline_failure_falls_back_to_stale_cache(self):
        with tempfile.TemporaryDirectory() as tmp:
            mod = self._load_with_home(tmp)
            stale_data = {
                "stocks": [{"sym": "NVDA", "name": "NVIDIA", "price": 120.0, "chg": 2.0}],
                "fx": [{"sym": "USD/MXN", "name": "USD", "price": 17.25, "chg": 0.1}],
                "ts": "08:30",
            }
            mod.CACHE.parent.mkdir(parents=True, exist_ok=True)
            mod.CACHE.write_text(
                json.dumps({"fetchedAt": time.time() - 3600, "data": stale_data}),
                encoding="utf-8",
            )

            buf = io.StringIO()
            with (
                mock.patch.object(sys, "argv", ["stocks-feed.py"]),
                mock.patch.object(mod, "http_get", side_effect=OSError("offline")),
                redirect_stdout(buf),
            ):
                mod.main()

            out = json.loads(buf.getvalue())
            self.assertEqual(out, {**stale_data, "stale": True})
            saved = json.loads(mod.CACHE.read_text(encoding="utf-8"))
            self.assertEqual(saved["data"], stale_data)


class TechQroFeedCacheTest(unittest.TestCase):
    def _load_with_home(self, tmp):
        with mock.patch.dict(os.environ, {"HOME": tmp}):
            return load("tech-qro-feed.py")

    def test_live_fetch_writes_0600_cache_and_fresh_hit_skips_network(self):
        with tempfile.TemporaryDirectory() as tmp:
            mod = self._load_with_home(tmp)
            live_events = [{
                "title": "QRO AI Meetup",
                "date": "15 May",
                "sortDate": "2026-05-15",
                "city": "QRO",
                "place": "QRO · Centro",
                "tag": "QRO",
                "icon": "chatgpt.svg",
                "thumb": "",
                "url": "https://example.com/qro",
            }]
            live_hn = [{
                "title": "Show HN: Local Shell",
                "score": 120,
                "comments": 45,
                "domain": "example.com",
                "icon": "code.svg",
                "url": "https://example.com/hn",
            }]

            buf1 = io.StringIO()
            with (
                mock.patch.object(sys, "argv", ["tech-qro-feed.py"]),
                mock.patch.object(mod, "get_events", return_value=live_events),
                mock.patch.object(mod, "get_hacker_news", return_value=live_hn),
                redirect_stdout(buf1),
            ):
                mod.main()

            out1 = json.loads(buf1.getvalue())
            self.assertEqual(out1, {"events": live_events, "qro": live_events, "hn": live_hn})
            self.assertEqual(stat.S_IMODE(mod.CACHE.stat().st_mode), 0o600)

            buf2 = io.StringIO()
            with (
                mock.patch.object(sys, "argv", ["tech-qro-feed.py"]),
                mock.patch.object(mod, "get_events") as ev_mock,
                mock.patch.object(mod, "get_hacker_news") as hn_mock,
                redirect_stdout(buf2),
            ):
                mod.main()

            ev_mock.assert_not_called()
            hn_mock.assert_not_called()
            self.assertEqual(json.loads(buf2.getvalue()), out1)

    def test_offline_curated_only_falls_back_to_stale_cache(self):
        with tempfile.TemporaryDirectory() as tmp:
            mod = self._load_with_home(tmp)
            stale_data = {
                "events": [{"title": "Live QRO Event", "sortDate": "2026-05-20"}],
                "qro": [{"title": "Live QRO Event", "sortDate": "2026-05-20"}],
                "hn": [{"title": "Cached HN Story", "score": 99}],
            }
            mod.CACHE.parent.mkdir(parents=True, exist_ok=True)
            mod.CACHE.write_text(
                json.dumps({"fetchedAt": time.time() - 7200, "data": stale_data}),
                encoding="utf-8",
            )

            buf = io.StringIO()
            with (
                mock.patch.object(sys, "argv", ["tech-qro-feed.py"]),
                mock.patch.object(mod, "fetch_json", side_effect=OSError("offline")),
                mock.patch.object(mod.urllib.request, "urlopen", side_effect=OSError("offline")),
                redirect_stdout(buf),
            ):
                mod.main()

            out = json.loads(buf.getvalue())
            self.assertEqual(out, {**stale_data, "stale": True})
            saved = json.loads(mod.CACHE.read_text(encoding="utf-8"))
            self.assertEqual(saved["data"], stale_data)


class WeatherFetchCacheTest(unittest.TestCase):
    def _load_with_home(self, tmp):
        with mock.patch.dict(os.environ, {"HOME": tmp}):
            return load("weather-fetch.py")

    def test_fresh_cache_skips_fetch_json(self):
        with tempfile.TemporaryDirectory() as tmp:
            mod = self._load_with_home(tmp)
            cached_weather = {
                "current_condition": [{"temp_C": "22", "weatherCode": "113"}],
                "nearest_area": [{"areaName": [{"value": "Queretaro"}]}],
                "weather": [],
            }
            mod.WEATHER_CACHE.parent.mkdir(parents=True, exist_ok=True)
            mod.WEATHER_CACHE.write_text(
                json.dumps({"fetchedAt": time.time(), "data": cached_weather}),
                encoding="utf-8",
            )

            buf = io.StringIO()
            with (
                mock.patch.object(sys, "argv", ["weather-fetch.py"]),
                mock.patch.object(mod, "fetch_json") as fetch_mock,
                redirect_stdout(buf),
            ):
                mod.main()

            fetch_mock.assert_not_called()
            self.assertEqual(json.loads(buf.getvalue()), cached_weather)

    def test_wttr_failure_falls_back_to_open_meteo_and_caches_0600_outside_tmp(self):
        with tempfile.TemporaryDirectory() as tmp:
            mod = self._load_with_home(tmp)
            self.assertTrue(str(mod.GEO_CACHE).startswith(tmp))
            self.assertTrue(str(mod.WEATHER_CACHE).startswith(tmp))

            def fake_fetch_json(url, timeout=4):
                if "wttr.in" in url:
                    raise OSError("wttr down")
                if "ipwho.is" in url:
                    return {"success": True, "city": "Queretaro", "latitude": 20.59, "longitude": -100.39}
                if "open-meteo.com" in url:
                    return {
                        "current": {
                            "temperature_2m": 24.4,
                            "apparent_temperature": 25.0,
                            "relative_humidity_2m": 40,
                            "precipitation": 0.0,
                            "weather_code": 0,
                            "wind_speed_10m": 12.0,
                        },
                        "daily": {
                            "time": ["2026-05-01"],
                            "temperature_2m_min": [12.0],
                            "temperature_2m_max": [28.0],
                            "sunrise": ["2026-05-01T06:15"],
                            "sunset": ["2026-05-01T19:10"],
                            "uv_index_max": [9.0],
                        },
                        "hourly": {
                            "time": ["2026-05-01T00:00", "2026-05-01T03:00"],
                            "temperature_2m": [16.0, 14.0],
                            "weather_code": [0, 1],
                        },
                    }
                raise AssertionError(f"Unexpected URL: {url}")

            buf = io.StringIO()
            with (
                mock.patch.object(sys, "argv", ["weather-fetch.py"]),
                mock.patch.object(mod, "fetch_json", side_effect=fake_fetch_json),
                redirect_stdout(buf),
            ):
                mod.main()

            out = json.loads(buf.getvalue())
            self.assertEqual(out["current_condition"][0]["temp_C"], "24")
            self.assertEqual(out["nearest_area"][0]["areaName"][0]["value"], "Queretaro")
            self.assertEqual(stat.S_IMODE(mod.GEO_CACHE.stat().st_mode), 0o600)
            self.assertEqual(stat.S_IMODE(mod.WEATHER_CACHE.stat().st_mode), 0o600)

    def test_total_offline_failure_falls_back_to_stale_weather_cache(self):
        with tempfile.TemporaryDirectory() as tmp:
            mod = self._load_with_home(tmp)
            stale_weather = {
                "current_condition": [{"temp_C": "19", "weatherCode": "116"}],
                "nearest_area": [{"areaName": [{"value": "Queretaro"}]}],
                "weather": [],
            }
            mod.WEATHER_CACHE.parent.mkdir(parents=True, exist_ok=True)
            mod.WEATHER_CACHE.write_text(
                json.dumps({"fetchedAt": time.time() - 3600, "data": stale_weather}),
                encoding="utf-8",
            )

            buf = io.StringIO()
            with (
                mock.patch.object(sys, "argv", ["weather-fetch.py"]),
                mock.patch.object(mod, "fetch_json", side_effect=OSError("offline")),
                redirect_stdout(buf),
            ):
                mod.main()

            self.assertEqual(json.loads(buf.getvalue()), stale_weather)


if __name__ == "__main__":
    unittest.main()
