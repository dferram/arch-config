import json
import stat
import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

from _load import load

ci = load("ci-status.py")


def entry(state="success", ts=1, name="a"):
    return {"name": name, "repo": "o/" + name, "workflow": "w", "branch": "main", "state": state,
            "url": "u", "ts": ts, "ago": ""}


class RunStateTest(unittest.TestCase):
    def test_mapping(self):
        for status in ("queued", "in_progress", "waiting", "requested", "pending"):
            self.assertEqual(ci.run_state(status, ""), "running")
        self.assertEqual(ci.run_state("completed", "success"), "success")
        for conclusion in ("failure", "timed_out", "startup_failure"):
            self.assertEqual(ci.run_state("completed", conclusion), "failure")
        for conclusion in ("cancelled", "skipped", "neutral", "action_required", "stale"):
            self.assertEqual(ci.run_state("completed", conclusion), "cancelled")


class FmtAgoTest(unittest.TestCase):
    def test_boundaries(self):
        day = 86400
        cases = [(0, "now"), (59, "now"), (60, "1m"), (3599, "59m"), (3600, "1h"), (day - 1, "23h"),
                 (day, "1d"), (7 * day - 1, "6d"), (7 * day, "1w"), (30 * day - 1, "4w"),
                 (30 * day, "1mo"), (365 * day - 1, "12mo"), (365 * day, "1y")]
        for seconds, text in cases:
            with self.subTest(seconds=seconds):
                self.assertEqual(ci.fmt_ago(seconds), text)


class SortRunsTest(unittest.TestCase):
    def test_failure_then_running_then_rest_newest_first(self):
        runs = [entry("success", 9, "s"), entry("running", 1, "r"), entry("failure", 2, "f_old"),
                entry("cancelled", 10, "c"), entry("failure", 3, "f_new")]
        self.assertEqual([r["name"] for r in ci.sort_runs(runs)], ["f_new", "f_old", "r", "c", "s"])


class FetchAllTest(unittest.TestCase):
    def test_non_list_payload_skips_only_that_repo(self):
        def run(args, **kwargs):
            payload = {"message": "x"} if "o/bad" in args else [{"status": "completed", "conclusion": "success"}]
            return mock.Mock(returncode=0, stdout=json.dumps(payload), stderr="")

        with mock.patch.object(ci.shutil, "which", return_value="gh"), \
                mock.patch.object(ci, "local_slugs", return_value={"o/bad": "bad", "o/good": "good"}), \
                mock.patch.object(ci.subprocess, "run", side_effect=run):
            data, ok = ci.fetch_all()
        self.assertTrue(ok)
        self.assertEqual([r["repo"] for r in data["repos"]], ["o/good"])


class LatestPerWorkflowTest(unittest.TestCase):
    def pick(self, *runs):
        payload = [{"workflowDatabaseId": wid, "workflowName": f"w{wid}", "status": status,
                    "conclusion": conclusion, "createdAt": f"2026-01-{day:02d}T00:00:00Z"}
                   for wid, status, conclusion, day in runs]
        result = mock.Mock(returncode=0, stdout=json.dumps(payload), stderr="")
        with mock.patch.object(ci.subprocess, "run", return_value=result):
            run, error = ci.fetch_run("o/r")
        self.assertEqual(error, "")
        return run and (run["workflowName"], run["conclusion"] or run["status"])

    def test_failure_is_not_hidden_by_newer_success_of_another_workflow(self):
        self.assertEqual(self.pick((1, "completed", "success", 3), (2, "completed", "failure", 2)),
                         ("w2", "failure"))

    def test_newer_success_supersedes_old_failure_of_same_workflow(self):
        self.assertEqual(self.pick((1, "completed", "success", 3), (1, "completed", "failure", 2)),
                         ("w1", "success"))

    def test_running_outranks_success(self):
        self.assertEqual(self.pick((1, "completed", "success", 3), (2, "in_progress", "", 2)),
                         ("w2", "in_progress"))

    def test_empty_list_gives_no_entry(self):
        self.assertIsNone(self.pick())


class HistoryTest(unittest.TestCase):
    def test_history_covers_only_the_shown_workflow_oldest_first(self):
        runs = [{"workflowDatabaseId": wid, "status": "completed", "conclusion": conclusion}
                for wid, conclusion in ((1, "success"), (2, "failure"), (3, "failure"), (2, "success"), (1, "failure"))]
        run = ci.worst_run(runs)
        self.assertEqual((run["workflowDatabaseId"], run["history"]), (2, ["success", "failure"]))

    def test_history_is_capped(self):
        run = ci.worst_run([{"workflowDatabaseId": 1, "status": "completed", "conclusion": "success"}] * 20)
        self.assertEqual(len(run["history"]), ci.HISTORY)


class CacheTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.cache = Path(tmp.name) / "cache" / "ci.json"
        patcher = mock.patch.object(ci, "CACHE", self.cache)
        patcher.start()
        self.addCleanup(patcher.stop)

    def store(self, age):
        ci.write_cache(ci.result_for([entry(name="cached")], fetched=int(time.time()) - age))

    def get(self, result, force=False):
        with mock.patch.object(ci, "fetch_all", return_value=result) as fetch:
            return ci.get(force), fetch.call_count

    def fresh_result(self):
        return ci.result_for([entry(name="new")], fetched=int(time.time())), True

    def test_fresh_cache_skips_fetch(self):
        self.store(10)
        data, calls = self.get(self.fresh_result())
        self.assertEqual((data["repos"][0]["name"], calls), ("cached", 0))

    def test_force_and_old_cache_fetch(self):
        for age, force in ((10, True), (ci.CACHE_TTL + 1, False)):
            with self.subTest(age=age, force=force):
                self.store(age)
                data, calls = self.get(self.fresh_result(), force)
                self.assertEqual((data["repos"][0]["name"], calls), ("new", 1))
        self.assertEqual(stat.S_IMODE(self.cache.stat().st_mode), 0o600)

    def test_failed_refresh_returns_stale_cache(self):
        self.store(ci.CACHE_TTL + 1)
        data, _ = self.get((ci.result_for([], ci.UNREACHABLE), False))
        self.assertTrue(data["stale"])
        self.assertEqual(data["repos"][0]["name"], "cached")

    def test_auth_error_is_reported_over_cache(self):
        self.store(ci.CACHE_TTL + 1)
        data, _ = self.get((ci.result_for([], ci.NOT_SIGNED_IN), False))
        self.assertEqual((data["repos"], data["error"]), ([], ci.NOT_SIGNED_IN))

    def test_corrupt_cache_is_ignored(self):
        self.cache.parent.mkdir(parents=True)
        for text in ("{not json", "[]", json.dumps({"repos": 1})):
            with self.subTest(text=text):
                self.cache.write_text(text)
                data, calls = self.get(self.fresh_result())
                self.assertEqual((data["repos"][0]["name"], calls), ("new", 1))


if __name__ == "__main__":
    unittest.main()
