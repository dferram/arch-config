import os
import tempfile
import unittest
from unittest import mock

from _load import load, load_bin

notify = load_bin("ai-notify")
agy = load("agy-state-hook.py")


class NotificationTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        env = mock.patch.dict(os.environ, {"HOME": tmp.name, "XDG_RUNTIME_DIR": tmp.name})
        env.start()
        self.addCleanup(env.stop)
        os.environ.pop("DEVIN_PROJECT_DIR", None)
        run = mock.patch("subprocess.run")
        self.run_mock = run.start()
        self.addCleanup(run.stop)
        state = mock.patch.object(agy, "STATE_DIR", os.path.join(tmp.name, "agy_state"))
        state.start()
        self.addCleanup(state.stop)

    def title(self):
        self.run_mock.assert_called_once()
        return self.run_mock.call_args.args[0][-2]


class AiNotifyTitles(NotificationTest):
    def devin(self, event, payload):
        notify.handle_hook_agent("Devin", "Devin", event, payload)

    def test_devin_project_dir_wins(self):
        os.environ["DEVIN_PROJECT_DIR"] = "/src/dotfiles"
        self.devin("stop", {"cwd": "/src/dotfiles/docs"})
        self.assertEqual(self.title(), "Devin • dotfiles")

    def test_devin_cwd_only(self):
        self.devin("stop", {"cwd": "/src/dotfiles"})
        self.assertEqual(self.title(), "Devin • dotfiles")

    def test_home_folder_is_dropped(self):
        self.devin("stop", {"cwd": "/home/ferram"})
        self.assertEqual(self.title(), "Devin")

    def test_needs_you(self):
        self.devin("notification", {"cwd": "/src/dotfiles"})
        self.assertEqual(self.title(), "Devin • dotfiles needs you")

    def test_codex_approval(self):
        notify.handle_codex('{"type": "approval-requested", "cwd": "/src/dotfiles"}')
        self.assertEqual(self.title(), "Codex • dotfiles needs you")


class AgyTitles(NotificationTest):
    def idle(self, **payload):
        agy.notify_idle({"workspacePaths": ["/src/dotfiles"], **payload})

    def test_finished(self):
        self.idle()
        self.assertEqual(self.title(), "Antigravity • dotfiles")

    def test_failed(self):
        self.idle(error="boom")
        self.assertEqual(self.title(), "Antigravity • dotfiles failed")

    def test_stopped(self):
        self.idle(terminationReason="MAX_TOKEN_BUDGET_EXCEEDED")
        self.assertEqual(self.title(), "Antigravity • dotfiles stopped")

    def test_cancelled(self):
        self.idle(terminationReason="USER_CANCELED")
        self.run_mock.assert_not_called()


if __name__ == "__main__":
    unittest.main()
