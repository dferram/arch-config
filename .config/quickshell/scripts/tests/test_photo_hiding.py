import base64
import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from _load import load

PNG = base64.b64decode(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==")


class PhotoHidingTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        home = Path(tmp.name).resolve()
        # The script derives every path from HOME when it is imported.
        with mock.patch.dict(os.environ, {"HOME": str(home)}):
            self.helper = load("desktop-widgets-helper.py")
        self.assertEqual(self.helper.HIDDEN_FILE.parents[3], home)

        self.album = home / "Pictures" / "A"
        self.album.mkdir(parents=True)
        self.photos = [str(self.album / f"{n}.png") for n in "abcd"]
        for photo in self.photos:
            Path(photo).write_bytes(PNG)
        self.helper.set_album_folder("1", str(self.album))

    def sequential(self):
        self.helper.atomic_update_config("1", lambda w: w.update(shuffle=False))

    def cycled(self, start=""):
        seen, current = [], start
        for _ in range(8):
            current = self.helper.cycle_widget("1", 1, current_photo=current)["current_photo"]
            seen.append(current)
        return set(seen)

    def test_hidden_photo_leaves_the_scan(self):
        state = self.helper.hide_photo("1", self.photos[1])
        self.assertEqual(self.helper.widget_photos("1"), [self.photos[i] for i in (0, 2, 3)])
        self.assertEqual(state["total"], 3)
        self.assertNotEqual(state["current_photo"], self.photos[1])

    def test_hidden_photo_is_never_cycled_to(self):
        self.helper.hide_photo("1", self.photos[1])
        self.assertEqual(self.cycled(), {self.photos[i] for i in (0, 2, 3)})

    def test_state_counts_hidden_photos(self):
        self.helper.hide_photo("1", self.photos[0])
        self.assertEqual(self.helper.hide_photo("1", self.photos[1])["hidden_count"], 2)

    def test_hiding_a_path_outside_the_album_does_nothing(self):
        outside = self.album.parent / "outside.png"
        outside.write_bytes(PNG)
        state = self.helper.hide_photo("1", str(outside))
        self.assertEqual((state["total"], state["hidden_count"]), (4, 0))
        self.assertFalse(self.helper.HIDDEN_FILE.exists())

    def test_hiding_every_photo_leaves_an_empty_widget(self):
        for shuffle in (True, False):
            with self.subTest(shuffle=shuffle):
                self.helper.atomic_update_config("1", lambda w: w.update(shuffle=shuffle))
                self.helper.unhide_all_photos("1")
                for photo in self.photos:
                    state = self.helper.hide_photo("1", photo)
                self.assertEqual((state["total"], state["current_photo"]), (0, ""))
                self.assertEqual(self.helper.cycle_widget("1", 1)["total"], 0)

    def test_unhide_last_restores_and_shows_it(self):
        self.helper.hide_photo("1", self.photos[0])
        self.helper.hide_photo("1", self.photos[2])
        state = self.helper.unhide_last_photo("1")
        self.assertEqual(state["current_photo"], self.photos[2])
        self.assertEqual((state["total"], state["hidden_count"]), (3, 1))

    def test_unhide_all_clears_the_list(self):
        self.helper.hide_photo("1", self.photos[0])
        self.helper.hide_photo("1", self.photos[1])
        state = self.helper.unhide_all_photos("1", current_photo=self.photos[3])
        self.assertEqual((state["total"], state["hidden_count"]), (4, 0))
        self.assertEqual(state["current_photo"], self.photos[3])

    def test_sequential_mode_moves_to_the_following_photo(self):
        self.sequential()
        state = self.helper.hide_photo("1", self.photos[1])
        self.assertEqual(state["current_photo"], self.photos[2])

    def test_sequential_mode_wraps_after_the_last_photo(self):
        self.sequential()
        state = self.helper.hide_photo("1", self.photos[3])
        self.assertEqual(state["current_photo"], self.photos[0])

    def test_corrupt_hidden_list_is_not_overwritten(self):
        self.helper.HIDDEN_FILE.write_text("[broken")
        self.helper.hide_photo("1", self.photos[0])
        self.assertEqual(self.helper.HIDDEN_FILE.read_text(), "[broken")

    def test_non_list_hidden_file_is_not_overwritten(self):
        self.helper.HIDDEN_FILE.write_text('{"keep": true}')
        self.helper.hide_photo("1", self.photos[0])
        self.assertEqual(self.helper.HIDDEN_FILE.read_text(), '{"keep": true}')

    def test_image_files_are_never_deleted(self):
        for photo in self.photos:
            self.helper.hide_photo("1", photo)
        self.helper.unhide_last_photo("1")
        self.helper.unhide_all_photos("1")
        self.assertEqual([Path(p).read_bytes() for p in self.photos], [PNG] * 4)


if __name__ == "__main__":
    unittest.main()
