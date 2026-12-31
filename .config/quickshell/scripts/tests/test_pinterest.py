import io
import json
import os
import tempfile
import unittest
import urllib.error
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock
from urllib.parse import parse_qs, urlparse

from _load import load

LINK = "https://www.pinterest.com/fer/cars/"


def pin(name):
    return {"images": {"236x": {"url": f"https://i.pinimg.com/236x/aa/bb/cc/{name}.jpg"}}}


class PinterestTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        with mock.patch.dict(os.environ, {"HOME": tmp.name}):
            self.pinterest = load("pinterest.py")
        self.assertEqual(self.pinterest.DATA_DIR.parents[2], Path(tmp.name))
        self.pins, self.count, self.requests = ["a", "b"], None, []
        self.refused = ()
        self.pages = None    # pinterest.com does not answer
        patch = mock.patch.object(self.pinterest, "fetch", self.fetch)
        patch.start()
        self.addCleanup(patch.stop)

    def fetch(self, url, **headers):
        self.requests.append(url)
        if "BoardFeedResource" in url:
            if self.pages is None:
                raise urllib.error.HTTPError(url, 403, "Forbidden", {}, None)
            options = json.loads(parse_qs(urlparse(url).query)["data"][0])["options"]
            at = int(options.get("bookmarks", ["0"])[0])
            mark = str(at + 1) if at + 1 < len(self.pages) else "-end-"
            page = [{"type": "pin", **pin(p)} for p in self.pages[at]] + [{"type": "module"}]
            return url, "application/json", json.dumps({"resource_response": {"data": page}, "resource": {"options": {"bookmarks": [mark]}}}).encode()
        if url.startswith("https://pin.it/"):
            return LINK + "?utm_source=share", "text/html", b""
        if "i.pinimg.com" in url:
            if any(size in url for size in self.refused):
                raise urllib.error.HTTPError(url, 403, "Forbidden", {}, None)
            return url, "image/jpeg", url.encode()
        if self.pins is None:
            raise urllib.error.HTTPError(url, 404, "Not found", {}, None)
        board = {"id": "7", "name": "Dream / Cars", "pin_count": self.count or len(self.pins)}
        return url, "application/json", json.dumps({"data": {"board": board, "pins": [pin(p) for p in self.pins]}}).encode()

    def run_command(self, *args):
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(io.StringIO()):
            self.pinterest.main(list(args))
        return json.loads(out.getvalue())

    def images(self):
        return sorted(p.name for p in self.pinterest.BOARDS_DIR.glob("*/*.jpg"))

    def test_links(self):
        for link in (LINK, "mx.pinterest.com/fer/cars", "https://www.pinterest.com.mx/fer/cars/section/", "https://pin.it/abc"):
            self.assertEqual(self.pinterest.parse_link(link), ("fer", "cars"), link)
        for link in ("https://example.com/fer/cars", "https://pinterest.com.evil.io/fer/cars", "https://www.pinterest.com/pin/123/",
                     "https://www.pinterest.com/fer/", "https://www.pinterest.com/fer/_saved/", "cars"):
            with self.assertRaises(self.pinterest.BoardError, msg=link):
                self.pinterest.parse_link(link)

    def test_board_becomes_an_album(self):
        result = self.run_command("add", LINK)
        self.assertEqual((result["name"], result["count"]), ("Dream Cars", 2))
        self.assertEqual(self.images(), ["a.jpg", "b.jpg"])
        self.run_command("add", LINK)
        self.assertEqual(len([u for u in self.requests if "pinimg" in u]), 2)

    def test_smaller_image_when_the_large_one_is_refused(self):
        self.refused = ("1200x",)
        self.run_command("add", LINK)
        self.assertIn(b"/736x/", next(self.pinterest.BOARDS_DIR.glob("*/a.jpg")).read_bytes())

    def test_a_refused_image_is_tried_again(self):
        real, calls = self.pinterest.download, []
        with mock.patch.object(self.pinterest, "download", lambda path, target: calls.append(path) or (len(calls) > 2 and real(path, target))):
            self.assertEqual(self.run_command("add", LINK)["count"], 2)

    def test_pins_taken_off_a_whole_board_go_away(self):
        self.run_command("add", LINK)
        self.pins = ["b", "c"]
        self.run_command("add", LINK)
        self.assertEqual(self.images(), ["b.jpg", "c.jpg"])

    def test_a_long_board_is_read_to_the_end(self):
        self.count, self.pages = 80, [["a", "b"], ["c"], ["d"]]
        self.run_command("add", LINK)
        self.assertEqual(self.images(), ["a.jpg", "b.jpg", "c.jpg", "d.jpg"])
        self.pages = [["a"], ["d"]]
        self.run_command("add", LINK)
        self.assertEqual(self.images(), ["a.jpg", "d.jpg"])

    def test_a_download_cut_short_is_finished_by_sync(self):
        with mock.patch.object(self.pinterest, "download", side_effect=OSError):
            self.assertEqual(self.run_command("add", LINK), {"error": "Pinterest did not answer"})
        self.assertEqual(self.run_command("sync"), {"updated": ["Dream Cars"]})
        self.assertEqual(self.images(), ["a.jpg", "b.jpg"])

    def test_older_pins_of_a_long_board_stay_without_the_whole_list(self):
        self.run_command("add", LINK)
        self.pins, self.count = ["c"], 80
        self.run_command("add", LINK)
        self.assertEqual(self.images(), ["a.jpg", "b.jpg", "c.jpg"])

    def test_sync_waits_and_survives_a_board_that_became_secret(self):
        self.run_command("add", LINK)
        self.assertEqual(self.run_command("sync"), {"updated": []})
        with mock.patch.object(self.pinterest.time, "time", lambda: 9e9):
            self.assertEqual(self.run_command("sync"), {"updated": ["Dream Cars"]})
            self.pins = None
        with mock.patch.object(self.pinterest.time, "time", lambda: 9.1e9):
            self.assertEqual(self.run_command("sync"), {"updated": []})
        self.assertEqual(self.images(), ["a.jpg", "b.jpg"])

    def test_errors_are_told(self):
        self.pins = None
        self.assertEqual(self.run_command("add", LINK), {"error": "Board not found. Is it secret?"})
        self.pins = []
        self.assertEqual(self.run_command("add", LINK), {"error": "The board has no images"})

    def test_only_images_of_pinterest_are_downloaded(self):
        for url in ("https://evil.io/236x/aa/x.jpg", "https://i.pinimg.com/236x/../../x.jpg", "https://i.pinimg.com/236x/aa/x.sh"):
            self.assertIsNone(self.pinterest.image_path({"images": {"236x": {"url": url}}}), url)

    def test_remove(self):
        self.run_command("add", LINK)
        self.assertEqual(self.run_command("remove", "../.."), {"error": "No such album"})
        self.run_command("remove", "Dream Cars")
        self.assertEqual(list(self.pinterest.BOARDS_DIR.iterdir()), [])


if __name__ == "__main__":
    unittest.main()
