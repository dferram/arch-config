"""Things that only break at run time: missing assets, half-registered widgets, dead links."""
import json
import os
import re
import unittest

from _load import REPO

SHELL = REPO / ".config" / "quickshell"
COMPONENTS = SHELL / "components"
OVERLAY = (COMPONENTS / "DesktopWidgetsOverlay.qml").read_text()
CATALOG = (REPO / "docs" / "quickshell-widget-catalog.md").read_text()


class QuotesTest(unittest.TestCase):
    def setUp(self):
        self.quotes = json.loads((SHELL / "assets" / "quotes.json").read_text())

    def test_every_quote_is_complete(self):
        for quote in self.quotes:
            self.assertEqual({k for k in ("text", "author", "signature", "source") if quote.get(k)}, {"text", "author", "signature", "source"}, quote)

    def test_signatures_match_the_files(self):
        files = {p.name for p in (SHELL / "assets" / "signatures").iterdir()}
        self.assertEqual({q["signature"] for q in self.quotes}, files)

    def test_no_repeats_and_no_author_two_days_in_a_row(self):
        texts = [q["text"] for q in self.quotes]
        self.assertEqual(len(texts), len(set(texts)))
        for before, after in zip(self.quotes[-1:] + self.quotes, self.quotes):
            self.assertNotEqual(before["author"], after["author"])


class WidgetsTest(unittest.TestCase):
    gallery = set(re.findall(r'\{ "key": "(\w+)",\s+"name"', OVERLAY))
    mounted = set(re.findall(r'widgetKey: "(\w+)"', OVERLAY))

    def test_the_gallery_only_offers_widgets_that_exist(self):
        self.assertGreater(len(self.gallery), 20)
        self.assertEqual({k for k in self.gallery - self.mounted if not k.startswith("photo")}, set())

    def test_every_widget_is_in_the_catalog(self):
        for name in sorted(p.name for p in COMPONENTS.glob("Desktop*Widget.qml")):
            self.assertIn(f"`{name}`", CATALOG)


class FilesTest(unittest.TestCase):
    def test_hero_icons_exist(self):
        icons = set(re.findall(r'ICONS \+ "([^"]+)"', (COMPONENTS / "HeroIcons.js").read_text()))
        self.assertGreater(len(icons), 10)
        files = {p.name for folder in (REPO / ".local/share/icons", SHELL / "icons") for p in folder.iterdir()}
        self.assertEqual(icons - files, set())

    def test_scripts_called_from_qml_exist(self):
        for path in [SHELL / "shell.qml", *COMPONENTS.glob("*.qml")]:
            for script in re.findall(r'shellPath\("(scripts/[\w.-]+)"\)', path.read_text()):
                self.assertTrue((SHELL / script).exists(), f"{path.name}: {script}")

    def test_commands_are_executable(self):
        # install.sh skips the ones that are not
        for path in (REPO / ".local" / "bin").iterdir():
            if path.is_file():
                self.assertTrue(os.access(path, os.X_OK), path.name)

    def test_qml_never_hardcodes_the_home_directory(self):
        for path in SHELL.rglob("*.qml"):
            self.assertNotRegex(path.read_text(), r"/home/\w", path.name)


if __name__ == "__main__":
    unittest.main()
