import json
import tempfile
import unittest
from collections import namedtuple
from pathlib import Path
from unittest import mock

from _load import load

health = load("health-status.py")

Usage = namedtuple("Usage", "total used free")


class ChecksTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)

    def outputs(self, function):
        return mock.patch.object(health, "run", side_effect=lambda *args, **kwargs: function(args))

    def test_services(self):
        def run(args):
            return json.dumps([{"unit": "a.service" if "--user" in args else "b.timer"}])
        with self.outputs(run):
            found = health.check_services()
        self.assertEqual((found["value"], found["detail"], found["state"]), ("2 failed", "b.timer, a", "bad"))
        with self.outputs(lambda args: "[]"):
            self.assertEqual(health.check_services()["value"], "All running")

    def test_crashes(self):
        dumps = [{"exe": "/usr/bin/foo"}, {"exe": "/usr/bin/foo"}, {"exe": "/opt/bar"}]
        with self.outputs(lambda args: json.dumps(dumps)):
            found = health.check_crashes()
        self.assertEqual((found["value"], found["detail"], found["state"]), ("3 today", "foo ×2, bar ×1", "warn"))
        for output in ("", "No coredumps found.\n"):
            with self.outputs(lambda args: output):
                self.assertEqual(health.check_crashes()["value"], "None today")

    def test_memory_kills(self):
        def run(args):
            if "earlyoom" in args:
                return ('sending SIGTERM to process 7 uid 1000 "chrome": badness 900\n'
                        'sending SIGKILL to process 7 uid 1000 "chrome": badness 900\n')
            return "Out of memory: Killed process 9 (node) total-vm:1kB\n"
        with self.outputs(run):
            found = health.check_memory()
        self.assertEqual((found["value"], found["detail"], found["state"]),
                         ("2 apps closed", "chrome, node", "warn"))

    def test_memory_without_kills_shows_used_ram(self):
        meminfo = self.dir / "meminfo"
        meminfo.write_text("MemTotal: 1000 kB\nMemFree: 10 kB\nMemAvailable: 520 kB\n")
        with self.outputs(lambda args: "mem avail: 1 MiB\n"), mock.patch.object(health, "MEMINFO", meminfo):
            found = health.check_memory()
        self.assertEqual((found["value"], found["state"]), ("48% used", "ok"))

    def test_disk_thresholds(self):
        for used, state in ((34, "ok"), (85, "warn"), (95, "bad")):
            usage = Usage(100 * 1024 ** 3, used * 1024 ** 3, (100 - used) * 1024 ** 3)
            with mock.patch.object(health.shutil, "disk_usage", return_value=usage):
                found = health.check_disk()
            self.assertEqual((found["value"], found["state"], found["detail"]),
                             (f"{used}% used", state, f"{100 - used} GB free"))

    def test_battery(self):
        limit = self.dir / "limit"
        with mock.patch.object(health, "BATTERY_LIMIT", limit):
            self.assertIsNone(health.check_battery())
            limit.write_text("80\n")
            self.assertEqual(health.check_battery()["state"], "ok")
            limit.write_text("100\n")
            found = health.check_battery()
        self.assertEqual((found["value"], found["detail"], found["state"]), ("100% limit", "Expected 80%", "warn"))

    def test_kernel(self):
        release = health.os.uname().release
        with mock.patch.object(health, "MODULES", self.dir):
            self.assertEqual(health.check_kernel()["value"], "Restart needed")
            (self.dir / release).mkdir()
            self.assertEqual(health.check_kernel()["state"], "warn")
            (self.dir / release / "vmlinuz").touch()
            self.assertEqual(health.check_kernel()["value"], "Up to date")


class CollectTest(unittest.TestCase):
    def test_failure_is_isolated_issues_come_first_and_missing_is_omitted(self):
        def broken():
            raise RuntimeError("boom")
        checks = (("a", "A", broken), ("b", "B", lambda: health.check("w", state="warn")),
                  ("c", "C", lambda: None), ("d", "D", lambda: health.check("x", state="bad")),
                  ("e", "E", lambda: health.check("fine")))
        with mock.patch.object(health, "CHECKS", checks):
            found = health.collect()
        self.assertEqual([c["id"] for c in found], ["d", "b", "a", "e"])
        self.assertEqual((found[2]["value"], found[2]["state"]), ("–", "ok"))


class NotifyTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        patches = (("CACHE", Path(tmp.name) / "health.json"), ("send", mock.Mock(return_value=True)))
        for name, value in patches:
            patcher = mock.patch.object(health, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)

    def get(self, found):
        with mock.patch.object(health, "CHECKS", (("services", "Services", lambda: found),)):
            return health.get(force=True, notify=True)

    def failed(self, *units):
        return health.check(f"{len(units)} failed", ", ".join(units), "bad", units)

    def test_notifies_once_per_new_detail_and_again_after_ok(self):
        data = self.get(self.failed("a"))
        self.assertNotIn("keys", data["checks"][0])
        self.assertEqual(data["issues"], 1)
        self.get(self.failed("a"))
        self.assertEqual(health.send.call_count, 1)
        self.get(self.failed("a", "b"))
        self.get(self.failed("b"))
        self.assertEqual(health.send.call_count, 2)
        self.get(health.check("–"))
        self.get(self.failed("a"))
        self.assertEqual(health.send.call_count, 2)
        self.get(health.check("All running"))
        self.get(self.failed("a"))
        self.assertEqual(health.send.call_count, 3)

    def test_fresh_cache_is_reused_and_still_notifies(self):
        with mock.patch.object(health, "CHECKS", (("services", "Services", lambda: self.failed("a")),)):
            health.get()
        health.send.assert_not_called()
        with mock.patch.object(health, "collect") as collect:
            health.get(notify=True)
        collect.assert_not_called()
        self.assertEqual(health.send.call_count, 1)


if __name__ == "__main__":
    unittest.main()
