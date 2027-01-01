import io
import json
import os
import sqlite3
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

from _load import load, load_bin


class AgyStateHookTest(unittest.TestCase):
    def test_sanitizes_traversal_conversation_id_and_writes_atomically(self):
        with tempfile.TemporaryDirectory() as tmp:
            state_dir = Path(tmp) / "agy_state"
            with mock.patch.dict(os.environ, {"XDG_RUNTIME_DIR": tmp}):
                hook = load("agy-state-hook.py")
            payload = json.dumps({"conversationId": "../../etc/passwd"})
            buf = io.StringIO()
            with (
                mock.patch.object(sys, "argv", ["agy-state-hook.py", "running"]),
                mock.patch.object(sys, "stdin", io.StringIO(payload)),
                redirect_stdout(buf),
            ):
                hook.main()

            files = list(state_dir.iterdir())
            self.assertEqual(len(files), 1)
            written = files[0]
            self.assertEqual(written.parent.resolve(), state_dir.resolve())
            self.assertTrue(written.name.endswith(".json"))
            self.assertNotIn("..", written.name)
            self.assertFalse(any(p.name.endswith(".tmp") for p in state_dir.iterdir()))
            data = json.loads(written.read_text(encoding="utf-8"))
            self.assertEqual(data["state"], "running")
            self.assertEqual(buf.getvalue().strip(), "{}")


class AppLauncherScannerTest(unittest.TestCase):
    def test_launch_app_uses_shlex_without_shell(self):
        with tempfile.TemporaryDirectory() as tmp:
            with mock.patch.dict(os.environ, {"HOME": tmp}):
                scanner = load("app-launcher-scanner.py")

            with (
                mock.patch.object(scanner.subprocess, "Popen") as popen_mock,
                mock.patch.object(scanner.subprocess, "run") as run_mock,
            ):
                ok = scanner.launch_app("", "my-app --flag 'a b'; touch /tmp/pwn", terminal=False)
                self.assertTrue(ok)
                run_mock.assert_not_called()
                popen_mock.assert_called_once()
                args, kwargs = popen_mock.call_args
                self.assertEqual(args[0], ["my-app", "--flag", "a b;", "touch", "/tmp/pwn"])
                self.assertFalse(kwargs.get("shell", False))

            with mock.patch.object(scanner.subprocess, "Popen") as popen_mock:
                ok = scanner.launch_app("", "htop --sort-key=CPU", terminal=True)
                self.assertTrue(ok)
                popen_mock.assert_called_once()
                args, kwargs = popen_mock.call_args
                self.assertEqual(args[0], ["kitty", "-e", "htop", "--sort-key=CPU"])
                self.assertFalse(kwargs.get("shell", False))


class BatteryAlertTest(unittest.TestCase):
    def test_enforce_charge_limit_catches_called_process_error(self):
        alert = load_bin("hypr-battery-alert")
        err_buf = io.StringIO()
        with (
            mock.patch.object(alert, "read_charge_limit", return_value=100),
            mock.patch.object(
                alert.subprocess,
                "run",
                side_effect=subprocess.CalledProcessError(1, ["busctl"]),
            ),
            redirect_stderr(err_buf),
        ):
            alert.enforce_charge_limit()
        self.assertIn("Failed to enforce charge limit", err_buf.getvalue())


class GithubActivityOfflineTest(unittest.TestCase):
    def test_offline_fetch_preserves_stale_cache(self):
        with tempfile.TemporaryDirectory() as tmp:
            with mock.patch.dict(os.environ, {"HOME": tmp}, clear=False):
                os.environ.pop("GITHUB_TOKEN", None)
                os.environ.pop("GH_TOKEN", None)
                gh = load("github-activity.py")

            stale = {
                "username": "alice",
                "hasToken": False,
                "openPrCount": 1,
                "prs": [{"title": "Keep me", "number": 42, "state": "open"}],
                "unreadCount": 0,
                "notifications": [{"title": "Pushed 1 commit(s)", "kind": "Push"}],
                "updatedAt": "10:00",
            }
            cache_file = gh.DATA_DIR / "github_activity_alice.json"
            cache_file.write_text(json.dumps(stale), encoding="utf-8")
            old_ts = cache_file.stat().st_mtime - 3600
            os.utime(cache_file, (old_ts, old_ts))

            err_buf = io.StringIO()
            with (
                mock.patch.object(gh, "api_get", side_effect=OSError("network unreachable")),
                redirect_stderr(err_buf),
            ):
                result = gh.get_activity("alice", force=False)

            self.assertEqual(result, stale)
            self.assertEqual(json.loads(cache_file.read_text(encoding="utf-8")), stale)


class HyprClientsCacheTest(unittest.TestCase):
    def _create_history_db(self, db_path, rows):
        db_path.parent.mkdir(parents=True, exist_ok=True)
        con = sqlite3.connect(str(db_path))
        try:
            con.execute(
                "CREATE TABLE IF NOT EXISTS urls ("
                "last_visit_time INTEGER, title TEXT, url TEXT)"
            )
            con.executemany("INSERT INTO urls VALUES (?, ?, ?)", rows)
            con.commit()
        finally:
            con.close()

    def test_sqlite_fingerprint_cache_hit_and_invalidation(self):
        with tempfile.TemporaryDirectory() as tmp_home, tempfile.TemporaryDirectory() as tmp_run:
            hist_db = Path(tmp_home) / ".config" / "chromium" / "Default" / "History"
            self._create_history_db(
                hist_db,
                [(13380000000000000, "Docs Home", "https://docs.example.com/")],
            )

            with (
                mock.patch.dict(os.environ, {"HOME": tmp_home, "XDG_RUNTIME_DIR": tmp_run}),
                mock.patch("subprocess.check_output", return_value=b"[]"),
                redirect_stdout(io.StringIO()),
            ):
                hc = load_bin("hypr-clients")

            with mock.patch.dict(os.environ, {"HOME": tmp_home, "XDG_RUNTIME_DIR": tmp_run}):
                with mock.patch.object(hc.sqlite3, "connect", wraps=sqlite3.connect) as connect_spy:
                    exact1, norm1 = hc.get_chromium_title_url_maps()
                    self.assertEqual(connect_spy.call_count, 1)
                    self.assertEqual(
                        hc.resolve_browser_url("Docs Home - Chromium", exact1, norm1),
                        "https://docs.example.com/",
                    )

                with mock.patch.object(hc.sqlite3, "connect", wraps=sqlite3.connect) as connect_spy:
                    exact2, norm2 = hc.get_chromium_title_url_maps()
                    connect_spy.assert_not_called()
                    self.assertEqual(exact2, exact1)
                    self.assertEqual(norm2, norm1)

                # Mutate DB and bump mtime to force fingerprint invalidation.
                self._create_history_db(
                    hist_db,
                    [(13380000010000000, "Updated Page", "https://updated.example.com/")],
                )
                st = hist_db.stat()
                os.utime(hist_db, (st.st_atime + 2, st.st_mtime + 2))

                with mock.patch.object(hc.sqlite3, "connect", wraps=sqlite3.connect) as connect_spy:
                    exact3, norm3 = hc.get_chromium_title_url_maps()
                    self.assertEqual(connect_spy.call_count, 1)
                    self.assertEqual(
                        hc.resolve_browser_url("Updated Page - Chromium", exact3, norm3),
                        "https://updated.example.com/",
                    )


class AgentStatusOptimizationTest(unittest.TestCase):
    def test_skips_deck_port_probes_when_no_deck_processes(self):
        status = load("agent-status.py")
        procs = {
            10: {
                "ppid": 1,
                "tty": 1,
                "args": ["/usr/bin/bash"],
                "exe": "/usr/bin/bash",
                "agent": None,
                "cwd": "~",
                "uptimeSecs": 100,
                "memMb": 5.0,
                "jiffies": 10,
                "startJiffies": 1,
            }
        }
        buf = io.StringIO()
        with (
            mock.patch.object(sys, "argv", ["agent-status.py"]),
            mock.patch.object(status, "read_processes", return_value=procs),
            mock.patch.object(status, "_deck_api_ports") as ports_mock,
            mock.patch.object(status, "fetch_deck_state") as fetch_mock,
            mock.patch.object(status, "summarize", return_value=[]),
            mock.patch.object(status, "browser_agent_tabs", return_value=[]),
            mock.patch.object(status, "_devin_subagent_data", return_value={}),
            redirect_stdout(buf),
        ):
            status.main()

        ports_mock.assert_not_called()
        fetch_mock.assert_not_called()
        self.assertEqual(json.loads(buf.getvalue()), {"available": True, "agents": []})

    def test_probes_only_discovered_deck_ports_when_deck_present(self):
        status = load("agent-status.py")
        procs = {
            42: {
                "ppid": 1,
                "tty": 1,
                "args": ["node", "/opt/deck/server.js"],
                "exe": "/usr/bin/node",
                "agent": None,
                "cwd": "~",
                "uptimeSecs": 100,
                "memMb": 20.0,
                "jiffies": 10,
                "startJiffies": 1,
            }
        }
        buf = io.StringIO()
        with (
            mock.patch.object(sys, "argv", ["agent-status.py"]),
            mock.patch.object(status, "read_processes", return_value=procs),
            mock.patch.object(status, "_deck_api_ports", return_value={4779: 42}) as ports_mock,
            mock.patch.object(status, "fetch_deck_state", return_value={"ok": True, "panes": []}) as fetch_mock,
            mock.patch.object(status, "summarize", return_value=[]),
            mock.patch.object(status, "browser_agent_tabs", return_value=[]),
            mock.patch.object(status, "_devin_subagent_data", return_value={}),
            redirect_stdout(buf),
        ):
            status.main()

        ports_mock.assert_called_once_with({42})
        fetch_mock.assert_called_once_with("http://127.0.0.1:4779/api/state")
        self.assertEqual(json.loads(buf.getvalue()), {"available": True, "agents": []})


if __name__ == "__main__":
    unittest.main()
