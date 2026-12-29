import json
import os
import shutil
import subprocess
import tempfile
import unittest
import uuid
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[4] / ".local/bin/hypr-screenshot"


@unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("jq"), "needs ffmpeg and jq")
class ScreenshotCropTest(unittest.TestCase):
    def crop(self, scale, rect, transform=0):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        home = Path(tmp.name)
        # A 400x300 logical monitor; Hyprland reports the untransformed mode size.
        image = (round(400 * scale), round(300 * scale))
        mode = image[::-1] if transform % 2 else image
        monitors = [{"name": "TEST", "width": mode[0], "height": mode[1],
                     "scale": scale, "transform": transform}]
        for name, body in (("hyprctl", f"echo '{json.dumps(monitors)}'"),
                           ("wl-copy", "cat >/dev/null"), ("notify-send", "")):
            stub = home / name
            stub.write_text(f"#!/bin/sh\n{body}\n")
            stub.chmod(0o755)

        token = "test_" + uuid.uuid4().hex
        frame = Path(f"/tmp/.shot_freeze_{token}_TEST.ppm")
        self.addCleanup(frame.unlink, missing_ok=True)
        frame.write_bytes(b"P6\n%d %d\n255\n" % image + bytes(image[0] * image[1] * 3))

        env = {**os.environ, "HOME": str(home), "PATH": f"{home}:{os.environ['PATH']}"}
        subprocess.run([SCRIPT, "crop", token, "TEST", *map(str, rect)], env=env, check=True)

        self.assertFalse(frame.exists())
        [shot] = (home / "Pictures/Screenshots").iterdir()
        header = shot.read_bytes()[16:24]
        return int.from_bytes(header[:4], "big"), int.from_bytes(header[4:], "big")

    def test_logical_rectangle_is_scaled_to_the_frame(self):
        for scale, expected in ((1, (101, 51)), (1.5, (152, 77)), (2, (202, 102))):
            with self.subTest(scale=scale):
                self.assertEqual(self.crop(scale, (10, 20, 101, 51)), expected)

    def test_rectangle_is_clamped_to_the_frame(self):
        self.assertEqual(self.crop(2, (350, 250, 100, 100)), (100, 100))

    def test_rotated_monitor(self):
        self.assertEqual(self.crop(1.5, (0, 0, 400, 300), transform=1), (600, 450))


if __name__ == "__main__":
    unittest.main()
