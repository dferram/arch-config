import unittest
from unittest import mock

from _load import load

status = load("agent-status.py")

START = 1_000_000


class ProcSessionsTest(unittest.TestCase):
    """Sessions are (id, cwd, created, last_activity); processes (pid, cwd, started)."""

    def match(self, procs, sessions, taken=None, resumed=None):
        with mock.patch.object(status, "_resumed_session", lambda pid: (resumed or {}).get(pid, "")):
            return status._proc_sessions(procs, sessions, set() if taken is None else taken)

    def test_resumed_session_named_in_the_log_wins(self):
        sessions = [("new", "/p", START + 1, START + 1), ("old", "/other", 0, 0)]
        self.assertEqual(self.match([(1, "/p", START)], sessions, resumed={1: "old"}), {("pid", 1): "old"})

    def test_fresh_process_matches_session_created_near_its_start(self):
        sessions = [("busy", "/p", 0, START + 900), ("fresh", "/p", START + 600, START + 600)]
        self.assertEqual(self.match([(1, "/p", START)], sessions), {("pid", 1): "fresh"})

    def test_otherwise_matches_latest_activity_since_start(self):
        sessions = [("earlier", "/p", 0, START + 10), ("latest", "/p", 0, START + 20),
                    ("late_created", "/p", START + 601, START - 1)]
        self.assertEqual(self.match([(1, "/p", START)], sessions), {("pid", 1): "latest"})

    def test_no_match_without_recent_creation_or_activity(self):
        sessions = [("idle", "/p", 0, START - 1), ("elsewhere", "/q", START, START)]
        self.assertEqual(self.match([(1, "/p", START)], sessions), {})

    def test_taken_sessions_are_not_reused(self):
        sessions = [("a", "/p", START, START)]
        self.assertEqual(self.match([(1, "/p", START)], sessions, taken={"a"}), {})
        self.assertEqual(self.match([(1, "/p", START)], sessions, taken={"a"}, resumed={1: "a"}), {})

    def test_two_processes_never_share_a_session(self):
        procs = [(1, "/p", START), (2, "/p", START)]
        sessions = [("a", "/p", START, START), ("b", "/p", START + 5, START + 5)]
        self.assertEqual(self.match(procs, sessions), {("pid", 1): "a", ("pid", 2): "b"})
        self.assertEqual(self.match(procs, sessions[:1]), {("pid", 1): "a"})

    def test_resumed_session_is_reserved_before_fresh_matching(self):
        procs = [(1, "/p", START), (2, "/p", START)]
        sessions = [("a", "/p", START, START)]
        self.assertEqual(self.match(procs, sessions, resumed={2: "a"}), {("pid", 2): "a"})

    def test_matched_sessions_are_added_to_taken(self):
        taken = set()
        self.match([(1, "/p", START)], [("a", "/p", START, START)], taken=taken)
        self.assertEqual(taken, {"a"})


class FormatUptimeTest(unittest.TestCase):
    def test_unit_boundaries(self):
        cases = {-5: "0s", 59: "59s", 60: "1m", 3599: "59m", 3600: "1h 0m",
                 86399: "23h 59m", 86400: "1d"}
        for seconds, text in cases.items():
            with self.subTest(seconds=seconds):
                self.assertEqual(status._format_uptime(seconds), text)


if __name__ == "__main__":
    unittest.main()
