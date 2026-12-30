import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from _load import SCRIPTS, load

pixels = load("frame-pixels.py")

# 3 x 2 image
PIXELS = ["#FF0000", "#00FF00", "#0000FF", "#0A0B0C", "#FFFFFF", "#000000"]
PPM = b"P6\n3 2\n255\n" + bytes.fromhex("".join(p[1:] for p in PIXELS))


class FramePixelsTest(unittest.TestCase):
    def test_block_around_a_pixel_with_cells_outside(self):
        header = pixels.read_header(PPM)
        self.assertEqual(pixels.block(PPM, header, 1, 1, 3), PIXELS + ["-"] * 3)
        self.assertEqual(pixels.block(PPM, header, 0, 0, 3)[4], "#FF0000")
        self.assertEqual(pixels.block(PPM, header, 2, 1, 1), ["#000000"])

    def test_pixel_bytes_that_look_like_whitespace_stay_in_the_image(self):
        ppm = b"P6 1 1 255\n" + b"\n \t"
        self.assertEqual(pixels.block(ppm, pixels.read_header(ppm), 0, 0, 1), ["#0A2009"])

    def test_other_formats_are_rejected(self):
        with self.assertRaises(ValueError):
            pixels.read_header(b"\x89PNG\r\n")

    def test_answers_each_line(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "frame.ppm"
            path.write_bytes(PPM)
            result = subprocess.run([sys.executable, SCRIPTS / "frame-pixels.py", path, "1"],
                                    input="0 0\n1 1\n", capture_output=True, text=True, check=True)
        self.assertEqual(result.stdout, "0 0 #FF0000\n1 1 #FFFFFF\n")


if __name__ == "__main__":
    unittest.main()
