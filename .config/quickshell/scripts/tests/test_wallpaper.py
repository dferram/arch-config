import io
import os
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from subprocess import CompletedProcess
from unittest import mock

from _load import load_bin

COLORS = [(200, 30, 30), (230, 90, 90), (120, 10, 10), (180, 80, 80)]


class WallpaperTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        with mock.patch.dict(os.environ, {"HOME": tmp.name}):
            self.wallpaper = load_bin("hypr-wallpaper")
        self.image = Path(tmp.name).resolve() / "Pictures" / "Wallpapers" / "a.png"
        self.image.parent.mkdir(parents=True)
        self.image.touch()
        self.events = []
        self.shell_runs = True
        self.hyprpaper_answers = True
        for name, value in (("extract_vibrant_accent", lambda path: COLORS), ("list_monitors", lambda: ["eDP-1", "HDMI-A-1"])):
            self.patch(mock.patch.object(self.wallpaper, name, value))
        self.patch(mock.patch.object(self.wallpaper.subprocess, "run", self.run_process))
        self.patch(mock.patch.object(self.wallpaper.time, "sleep", lambda s: self.events.append("wait")))

    def patch(self, patcher):
        patcher.start()
        self.addCleanup(patcher.stop)

    def run_process(self, command, **options):
        ok = True
        if "is-active" in command:
            ok = self.shell_runs
        elif "hyprpaper" in command:
            self.events.append(command[-1])
            ok = self.hyprpaper_answers
        elif "restart" in command:
            self.events.append("restart")
        return CompletedProcess(command, 0 if ok else 1)

    def apply(self):
        with redirect_stdout(io.StringIO()):
            self.wallpaper.apply_wallpaper(self.image)

    def test_hyprpaper_waits_for_the_dissolve_on_every_monitor(self):
        self.apply()
        self.assertEqual(self.events, ["wait", f"eDP-1,{self.image}", f"HDMI-A-1,{self.image}"])
        self.assertEqual(self.wallpaper.get_current_wallpaper(), self.image)

    def test_no_wait_without_quickshell(self):
        self.shell_runs = False
        self.apply()
        self.assertEqual(self.events, [f"eDP-1,{self.image}", f"HDMI-A-1,{self.image}"])

    def test_a_newer_wallpaper_wins(self):
        def newer(seconds):
            self.wallpaper.HYPRPAPER_CONF.write_text("path = /tmp/newer.png\n")
        with mock.patch.object(self.wallpaper.time, "sleep", newer):
            self.apply()
        self.assertEqual(self.events, [])

    def test_restarts_hyprpaper_when_it_does_not_answer(self):
        self.hyprpaper_answers = False
        self.apply()
        self.assertEqual(self.events[-1], "restart")


if __name__ == "__main__":
    unittest.main()
