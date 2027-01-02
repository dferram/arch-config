import json
import os
import stat
import tempfile
import unittest
from datetime import datetime, timezone
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

from _load import load

quota = load("ai-quota.py")

# 2026-12-28T15:31:29Z
EPOCH = 1798471889


def pool(source="claude", scope="5h", pct=50, label="Claude Code", reset=None, stale=False):
    return {"label": label, "source": source, "scope": scope, "remainingPct": pct,
            "resetTime": reset, "stale": stale}


class ParseTimeTest(unittest.TestCase):
    def test_unix_seconds_as_int(self):
        self.assertEqual(quota.parse_time(EPOCH), EPOCH)

    def test_unix_seconds_as_numeric_string(self):
        self.assertEqual(quota.parse_time(str(EPOCH)), EPOCH)

    def test_iso_with_z_suffix(self):
        self.assertEqual(quota.parse_time("2026-12-28T15:31:29Z"), EPOCH)

    def test_garbage_and_empty_are_none(self):
        for value in ("soon", "", None):
            with self.subTest(value=value):
                self.assertIsNone(quota.parse_time(value))


class MakePoolTest(unittest.TestCase):
    def test_remaining_is_clamped_to_0_100(self):
        self.assertEqual(quota.make_pool("A", "a", "5h", 140, None)["remainingPct"], 100)
        self.assertEqual(quota.make_pool("A", "a", "5h", -5, None)["remainingPct"], 0)

    def test_remaining_is_rounded(self):
        self.assertEqual(quota.make_pool("A", "a", "5h", 66.6, None)["remainingPct"], 67)

    def test_reset_is_written_as_utc_iso(self):
        self.assertEqual(quota.make_pool("A", "a", "5h", 1, EPOCH)["resetTime"], "2026-12-28T15:31:29Z")

    def test_unparseable_reset_is_none(self):
        self.assertIsNone(quota.make_pool("A", "a", "5h", 1, "soon")["resetTime"])


class ClaudeUtilizationTest(unittest.TestCase):
    def fetch(self, payload):
        with mock.patch.object(quota, "claude_token", return_value="token"), \
                mock.patch.object(quota, "request_json", return_value=payload):
            return {p["scope"]: p["remainingPct"] for p in quota.fetch_claude()["pools"]}

    def test_fraction_utilization(self):
        self.assertEqual(self.fetch({"five_hour": {"utilization": 0.25}}), {"5h": 75})

    def test_percent_utilization(self):
        self.assertEqual(self.fetch({"seven_day": {"utilization": 40}}), {"weekly": 60})

    def test_bucket_without_utilization_is_skipped(self):
        self.assertEqual(self.fetch({"five_hour": {"utilization": None}, "seven_day": None}), {})


class AntigravityCliTest(unittest.TestCase):
    PAYLOAD = {"status": "SUCCESS", "command": {"data": {"groups": [
        {"name": "Gemini Models", "buckets": [
            {"window": "weekly", "remaining_fraction": 1, "reset_time": "2026-12-28T15:31:29Z"},
            {"window": "5h", "remaining_fraction": 0.5}]},
        {"name": "Claude and GPT models", "buckets": [{"window": "weekly", "remaining_fraction": 1}]},
    ]}}}

    def fetch(self, payload):
        done = SimpleNamespace(stdout="log line\n" + json.dumps(payload) + "\n")
        with mock.patch.object(quota.shutil, "which", return_value="/usr/bin/agy"), \
                mock.patch.object(quota.subprocess, "run", return_value=done):
            return quota.fetch_antigravity_cli()

    def test_labels_scopes_and_percentages(self):
        got = self.fetch(self.PAYLOAD)
        self.assertEqual([(p["label"], p["scope"], p["remainingPct"]) for p in got["pools"]],
                         [("Gemini", "weekly", 100), ("Gemini", "5h", 50), ("Claude · GPT", "weekly", 100)])
        self.assertEqual(got["pools"][0]["resetTime"], "2026-12-28T15:31:29Z")
        self.assertTrue(got["cli"])

    def test_failed_status_is_none(self):
        self.assertIsNone(self.fetch({"status": "ERROR"}))

    def test_missing_binary_does_not_run_anything(self):
        with mock.patch.object(quota.shutil, "which", return_value=None), \
                mock.patch.object(quota.subprocess, "run") as run:
            self.assertIsNone(quota.fetch_antigravity_cli())
        run.assert_not_called()


class DescribeProvidersTest(unittest.TestCase):
    def describe(self, pools, devin_key="key", token="token", agy="/usr/bin/agy"):
        with mock.patch.object(quota, "devin_field", return_value=devin_key), \
                mock.patch.object(quota, "claude_token", return_value=token), \
                mock.patch.object(quota.shutil, "which", return_value=agy):
            return quota.describe_providers(pools, "Pro")

    def test_order_is_devin_claude_antigravity_rows_then_codex(self):
        rows = self.describe([
            pool("codex", label="Codex"),
            pool("antigravity", label="Gemini"),
            pool("antigravity", label="Claude · GPT"),
            pool("claude"),
            pool("devin", "daily", label="Devin"),
        ])
        self.assertEqual([(r["id"], r["sub"]) for r in rows], [
            ("devin", "Pro"), ("claude", ""), ("antigravity", "Gemini"),
            ("antigravity", "Claude · GPT"), ("codex", "")])

    def test_session_cell_is_lowest_non_weekly_pool(self):
        rows = self.describe([pool(scope="5h", pct=60), pool(scope="daily", pct=30),
                              pool(scope="weekly", pct=10)])
        self.assertEqual(rows[1]["short"]["pct"], 30)

    def test_week_cell_is_lowest_weekly_pool(self):
        rows = self.describe([pool(scope="5h", pct=5), pool(scope="weekly", pct=80),
                              pool(scope="weekly", pct=70, stale=True)])
        self.assertEqual(rows[1]["week"], {"pct": 70, "reset": None, "stale": True})

    def test_no_pools_leaves_cells_empty(self):
        rows = self.describe([])
        self.assertEqual([(r["sub"], r["short"], r["week"]) for r in rows],
                         [("No data", None, None)] * 3 + [("No reading", None, None)])

    def test_missing_credentials_and_binary(self):
        rows = self.describe([], devin_key="", token=None, agy=None)
        self.assertEqual([r["sub"] for r in rows],
                         ["Not signed in", "Console credits", "Not installed", "No reading"])
        self.assertEqual(rows[1]["week"], {"text": quota.CLAUDE_CONSOLE_CREDIT,
                                           "reset": quota.CLAUDE_CONSOLE_CREDIT_RESET})


class PoolsToNotifyTest(unittest.TestCase):
    OLD = "2026-12-28T10:00:00Z"
    NEW = "2026-12-28T15:00:00Z"
    KEY = "claude|5h|Claude Code"

    def test_low_pool_that_reset_is_due_once(self):
        new = pool(pct=100, reset=self.NEW)
        self.assertEqual(quota.pools_to_notify([pool(pct=10, reset=self.OLD)], [new], {}), [new])

    def test_first_sight_is_not_due(self):
        self.assertEqual(quota.pools_to_notify([], [pool(pct=100)], {}), [])

    def test_same_reset_window_is_not_due_twice(self):
        due = quota.pools_to_notify([pool(pct=10)], [pool(pct=100, reset=self.NEW)], {self.KEY: self.NEW})
        self.assertEqual(due, [])

    def test_next_reset_window_is_due_again(self):
        due = quota.pools_to_notify([pool(pct=10)], [pool(pct=100, reset=self.NEW)], {self.KEY: self.OLD})
        self.assertEqual(len(due), 1)

    def test_small_increase_is_not_due(self):
        self.assertEqual(quota.pools_to_notify([pool(pct=10)], [pool(pct=30)], {}), [])

    def test_pool_that_was_not_low_is_not_due(self):
        self.assertEqual(quota.pools_to_notify([pool(pct=60)], [pool(pct=100)], {}), [])

    def test_half_depleted_pool_that_recovers_is_due(self):
        new = pool(pct=100, reset=self.NEW)
        self.assertEqual(quota.pools_to_notify([pool(pct=50, reset=self.OLD)], [new], {}), [new])

    def test_scheduled_window_rollover_notifies_once(self):
        old = pool(pct=72, reset=self.OLD)
        new = pool(pct=100, reset=self.NEW)
        self.assertEqual(quota.pools_to_notify([old], [new], {}), [new])
        self.assertEqual(quota.pools_to_notify([old], [new], {self.KEY: self.NEW}), [])
        self.assertEqual(quota.pools_to_notify([old], [pool(pct=100, reset=self.OLD)], {}), [])
        self.assertEqual(quota.pools_to_notify([pool(pct=72, reset=None)], [pool(pct=100, reset=None)], {}), [])

    def test_codex_deduplication_when_new_reset_is_none(self):
        old = pool("codex", "5h", pct=20, label="Codex", reset=self.OLD)
        new = pool("codex", "5h", pct=100, label="Codex", reset=None)
        key = quota.pool_key(new)
        self.assertEqual(quota.pools_to_notify([old], [new], {}), [new])
        token = quota.window_token(old, new)
        self.assertEqual(token, f"after:{self.OLD}")
        self.assertEqual(quota.pools_to_notify([old], [new], {key: token}), [])

    def test_malformed_baseline_entries_are_ignored(self):
        baseline = [None, "junk", {"source": "claude"}, {**pool(), "remainingPct": "low"}]
        self.assertEqual(quota.pools_to_notify(baseline, [pool(pct=100)], {}), [])


class CodexFetchTest(unittest.TestCase):
    def fetch_with_bucket(self, resets_at, now):
        with tempfile.TemporaryDirectory() as tmp:
            sessions = Path(tmp) / "sessions"
            sessions.mkdir()
            row = {
                "timestamp": now - 60,
                "payload": {
                    "type": "token_count",
                    "rate_limits": {
                        "primary": {"used_percent": 80, "window_minutes": 300, "resets_at": resets_at},
                    },
                },
            }
            (sessions / "s.jsonl").write_text(json.dumps(row) + "\n")
            with mock.patch.dict(os.environ, {"CODEX_HOME": tmp}), \
                    mock.patch.object(quota.time, "time", return_value=now):
                return quota.fetch_codex()["pools"]

    def test_recently_expired_bucket_emits_refreshed_pool(self):
        pools = self.fetch_with_bucket(EPOCH - 30, EPOCH)
        self.assertEqual(pools, [pool("codex", "5h", pct=100, label="Codex", reset=None, stale=False)])

    def test_stale_expired_bucket_over_24h_is_skipped(self):
        pools = self.fetch_with_bucket(EPOCH - 86400, EPOCH)
        self.assertEqual(pools, [])


class CodexWhamTest(unittest.TestCase):
    def test_monthly_window_from_api(self):
        reset_at = EPOCH + 2000000
        reset = datetime.fromtimestamp(reset_at, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / "auth.json").write_text(
                json.dumps({"tokens": {"access_token": "tok", "account_id": "acct"}}))
            response = {"rate_limit": {
                "primary_window": {"used_percent": 25, "limit_window_seconds": 2592000,
                                   "reset_after_seconds": 2000000, "reset_at": reset_at},
                "secondary_window": None,
            }}
            with mock.patch.object(quota, "request_json", return_value=response) as req, \
                    mock.patch.dict(os.environ, {"CODEX_HOME": tmp}), \
                    mock.patch.object(quota.time, "time", return_value=EPOCH):
                pools = quota.fetch_codex()["pools"]
        self.assertEqual(pools, [pool("codex", "monthly", pct=75, label="Codex",
                                      reset=reset, stale=False)])
        req.assert_called_once_with("https://chatgpt.com/backend-api/wham/usage", {
            "Authorization": "Bearer tok",
            "chatgpt-account-id": "acct",
        })

    def test_api_error_falls_back_to_sessions(self):
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / "auth.json").write_text(
                json.dumps({"tokens": {"access_token": "tok", "account_id": "acct"}}))
            sessions = Path(tmp) / "sessions"
            sessions.mkdir()
            row = {
                "timestamp": EPOCH - 60,
                "payload": {
                    "type": "token_count",
                    "rate_limits": {
                        "primary": {"used_percent": 80, "window_minutes": 300, "resets_at": EPOCH - 30},
                    },
                },
            }
            (sessions / "s.jsonl").write_text(json.dumps(row) + "\n")
            with mock.patch.object(quota, "request_json", side_effect=OSError) as req, \
                    mock.patch.dict(os.environ, {"CODEX_HOME": tmp}), \
                    mock.patch.object(quota.time, "time", return_value=EPOCH):
                pools = quota.fetch_codex()["pools"]
        req.assert_called_once()
        self.assertEqual(pools, [pool("codex", "5h", pct=100, label="Codex", reset=None, stale=False)])

    def test_no_credentials_returns_none(self):
        req = mock.Mock()
        with tempfile.TemporaryDirectory() as tmp:
            with mock.patch.object(quota, "request_json", req), \
                    mock.patch.dict(os.environ, {"CODEX_HOME": tmp}):
                self.assertIsNone(quota.fetch_codex())
        self.assertEqual(req.call_count, 0)


class SendNotificationTest(unittest.TestCase):
    def test_uses_provider_app_name_and_refreshed_copy(self):
        p = pool("antigravity", "5h", pct=100, label="Gemini")
        with mock.patch.object(quota.subprocess, "run") as run:
            quota.send_notification(p)
        run.assert_called_once_with(
            ["notify-send", "-a", "Antigravity", "-t", "6000", "Gemini 5h reset · 100%", "100% available"],
            timeout=5, check=False,
        )


class CacheTest(unittest.TestCase):
    """Runs the real fetchers on fake credentials and responses, then reads the cache."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)
        self.cache = self.dir / "quota.json"

        def respond(url, headers, body=None, local=False):
            if "anthropic" in url:
                return {"five_hour": {"utilization": 20}, "account": "SECRET-account"}
            if local:
                return {"userStatus": {"email": "SECRET-mail", "cascadeModelConfigData": {
                    "clientModelConfigs": [{"label": "GPT", "quotaInfo": {"remainingFraction": 1}}]}}}
            return {"userStatus": {"email": "SECRET-mail",
                                   "planStatus": {"dailyQuotaRemainingPercent": 90}}}

        for patcher in (
                mock.patch.object(quota, "CACHE", self.cache),
                mock.patch.dict(os.environ, {"CODEX_HOME": str(self.dir / "codex")}),
                mock.patch.object(quota, "devin_field",
                                  lambda name: "SECRET-devin" if name == "windsurf_api_key" else ""),
                mock.patch.object(quota, "claude_token", return_value="SECRET-claude"),
                mock.patch.object(quota, "agy_endpoints", return_value=[("127.0.0.1:1", "SECRET-csrf")]),
                mock.patch.object(quota.shutil, "which", return_value=None),
                mock.patch.object(quota, "request_json", side_effect=respond)):
            patcher.start()
            self.addCleanup(patcher.stop)
        quota.run(force=True, notify=False)

    def test_file_is_private(self):
        self.assertEqual(stat.S_IMODE(self.cache.stat().st_mode), 0o600)

    def test_only_expected_top_level_keys(self):
        self.assertEqual(set(json.loads(self.cache.read_text())),
                         {"modelQuota", "fetchedAt", "sourceFetchedAt", "notified", "baseline"})

    def test_credentials_and_raw_responses_are_not_stored(self):
        text = self.cache.read_text()
        self.assertEqual({p["source"] for p in json.loads(text)["modelQuota"]["pools"]},
                         {"devin", "claude", "antigravity"})
        self.assertNotIn("SECRET", text)

    def test_no_temporary_files_remain(self):
        self.assertEqual([p.name for p in self.dir.iterdir()], ["quota.json"])


if __name__ == "__main__":
    unittest.main()


class NextPollSecTest(unittest.TestCase):
    def test_reset_in_future_polls_just_after_it(self):
        ts = quota.parse_time("2030-01-01T00:00:00Z")
        now = ts - 500
        sec = quota.next_poll_sec([pool(pct=40, reset="2030-01-01T00:00:00Z")], now=now)
        self.assertEqual(sec, 545)

    def test_passed_reset_without_recovery_rechecks_in_two_minutes(self):
        now = quota.parse_time("2030-01-01T00:10:00Z")
        sec = quota.next_poll_sec([pool(pct=0, reset="2030-01-01T00:00:00Z")], now=now)
        self.assertEqual(sec, 120)

    def test_full_or_missing_reset_waits_thirty_minutes(self):
        now = quota.parse_time("2030-01-01T00:00:00Z")
        self.assertEqual(quota.next_poll_sec([pool(pct=100)], now=now), 1800)
        self.assertEqual(quota.next_poll_sec([pool(pct=0, reset=None)], now=now), 1800)

    def test_never_below_minimum(self):
        sec = quota.next_poll_sec([pool(pct=0, reset="2000-01-01T00:00:00Z")],
                                  now=quota.parse_time("2000-01-01T00:00:10Z"))
        self.assertEqual(sec, 120)
