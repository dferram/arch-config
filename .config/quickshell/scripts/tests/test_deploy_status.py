import json
import ssl
import stat
import tempfile
import time
import unittest
import urllib.error
from pathlib import Path
from unittest import mock

from _load import load

deploys = load("deploy-status.py")


class CacheDirTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)
        self.patch("CACHE", self.dir / "deploys.json")
        self.patch("CONFIG", self.dir / "config.json")
        self.patch("cert_days", lambda url: self.days)
        self.patch("discover", lambda previous: {"sites": list(self.found), "fetched": int(time.time())})
        self.patch("request_once", lambda url: self.answers.get(url, (200, 100, "", False)))
        self.send = self.patch("send", mock.Mock(return_value=True))
        self.days = 60
        self.found = [{"name": "a", "url": "https://a.dev"}, {"name": "b", "url": "https://b.dev/"}]
        self.answers = {}

    def patch(self, name, value):
        patcher = mock.patch.object(deploys, name, value)
        patcher.start()
        self.addCleanup(patcher.stop)
        return value

    def get(self, **kwargs):
        return deploys.get(**dict({"force": True, "notify": True}, **kwargs))

    def titles(self):
        return [c.args[0] for c in self.send.call_args_list]


class StateTest(CacheDirTest):
    def test_states_order_history_and_private_cache(self):
        self.found.append({"name": "c", "url": "https://c.dev"})
        self.answers = {"https://c.dev": (503, 80, "503", False), "https://b.dev/": (200, 2500, "", False)}
        data = self.get()
        self.assertEqual([(s["name"], s["state"], s["history"]) for s in data["sites"]],
                         [("c", "down", [-1]), ("b", "slow", [2500]), ("a", "up", [100])])
        self.assertEqual((data["down"], data["total"], data["offline"]), (1, 3, False))
        self.assertEqual(stat.S_IMODE(deploys.CACHE.stat().st_mode), 0o600)

    def test_history_is_capped(self):
        for _ in range(deploys.HISTORY + 3):
            data = self.get()
        self.assertEqual(len(data["sites"][0]["history"]), deploys.HISTORY)

    def test_fresh_cache_skips_checks_until_a_site_is_added(self):
        self.get()
        with mock.patch.object(deploys, "refresh") as refresh:
            self.get(force=False)
            self.assertEqual(refresh.call_count, 0)
            deploys.CONFIG.write_text(json.dumps({"add": [{"name": "new", "url": "https://new.dev"}]}))
            self.get(force=False)
            self.assertEqual(refresh.call_count, 1)

    def test_offline_keeps_sites_and_history_and_notifies_nothing(self):
        self.answers = {"https://a.dev": (500, 5, "500", False)}
        before = self.get()
        self.answers = {url: (0, 5, "Host not found", True) for url in ("https://a.dev", "https://b.dev/")}
        after = self.get()
        self.assertTrue(after["offline"])
        self.assertEqual(after["sites"], before["sites"])
        self.send.assert_not_called()

    def test_retries_once_before_down(self):
        answers = [(0, 10, "Timed out", True), (200, 90, "", False)]
        with mock.patch.object(deploys, "request_once", side_effect=answers):
            self.assertEqual(deploys.check({"name": "a", "url": "https://a.dev"})["state"], "up")


class NotifyTest(CacheDirTest):
    def down(self):
        self.answers = {"https://a.dev": (404, 5, "404", False)}

    def test_down_twice_notifies_once_and_again_after_recovery(self):
        self.down()
        self.get()
        self.send.assert_not_called()
        self.get()
        self.get()
        self.assertEqual(self.titles(), ["a is down"])
        self.assertEqual(self.send.call_args.args[1], "404 · a.dev")
        self.answers = {}
        self.get()
        self.get()
        self.assertEqual(self.titles(), ["a is down", "a is back up"])
        self.down()
        self.get()
        self.get()
        self.assertEqual(self.titles()[-1], "a is down")
        self.assertEqual(len(self.titles()), 3)

    def test_without_notify_the_streak_still_counts(self):
        self.down()
        self.get(notify=False)
        self.get(notify=False)
        self.send.assert_not_called()
        self.get(force=False)
        self.assertEqual(self.titles(), ["a is down"])

    def test_certificate_warns_once(self):
        self.found = self.found[:1]
        self.days = 9
        self.get()
        self.get()
        self.assertEqual(self.titles(), ["a: certificate expires in 9 days"])


class ConfigTest(CacheDirTest):
    def test_add_and_hide_apply_without_a_new_check(self):
        self.get()
        deploys.CONFIG.write_text(json.dumps({"hide": ["https://b.dev", "A"]}))
        self.assertEqual(self.get(force=False)["sites"], [])

    def test_add(self):
        deploys.CONFIG.write_text(json.dumps({"add": [{"name": "Mine", "url": "https://a.dev/"},
                                                      {"name": "ftp", "url": "ftp://x"}]}))
        self.assertEqual([s["name"] for s in self.get()["sites"]], ["b", "Mine"])

    def test_malformed_file_is_ignored(self):
        for text in ("{nope", "[]", json.dumps({"add": [1]}), json.dumps({"hide": 3})):
            with self.subTest(text=text):
                deploys.CONFIG.write_text(text)
                self.assertEqual(self.get()["total"], 2)


class TargetTest(unittest.TestCase):
    def test_duplicate_urls_and_colliding_names(self):
        sites = [{"name": "Repo", "url": "https://repo.dev"},
                 {"name": "repo", "url": "https://repo.dev/", "alt": "x"},
                 {"name": "repo", "url": "https://repo-api.azurewebsites.net", "alt": "repo-api"}]
        self.assertEqual([t["name"] for t in deploys.targets_for(sites, [], set())], ["Repo", "repo-api"])


class DiscoveryTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.repo = Path(tmp.name) / "shop"
        workflows = self.repo / ".github" / "workflows"
        workflows.mkdir(parents=True)
        (workflows / "azure-static-web-apps-lively-sea-0a1.yml").write_text("on: push\n")
        (workflows / "api.yaml").write_text("  app-name: 'shop-api'\n  # app-name: old\n  app-name: ${{ env.X }}\n")
        patcher = mock.patch.object(deploys, "find_git_repos", return_value=[self.repo])
        patcher.start()
        self.addCleanup(patcher.stop)

    def urls(self, statuses, previous=(), resolves=True):
        sites = deploys.azure_sites(previous, prober=statuses.get, resolver=lambda host: resolves)
        return [s["url"] for s in sites]

    def test_first_host_that_is_not_404(self):
        statuses = {"https://lively-sea-0a1.azurestaticapps.net": 404,
                    "https://lively-sea-0a1.2.azurestaticapps.net": 200,
                    "https://lively-sea-0a1.3.azurestaticapps.net": 200}
        self.assertEqual(self.urls(statuses), ["https://lively-sea-0a1.2.azurestaticapps.net",
                                               "https://shop-api.azurewebsites.net"])

    def test_unresolved_and_unanswered_hosts_are_left_out(self):
        self.assertEqual(self.urls({}, resolves=False), [])

    def test_known_hosts_stay_when_they_stop_answering(self):
        previous = [{"url": "https://lively-sea-0a1.4.azurestaticapps.net"},
                    {"url": "https://shop-api.azurewebsites.net"}]
        self.assertEqual(self.urls({}, previous, resolves=False), [s["url"] for s in previous])

    def test_failed_github_keeps_previous_sites_and_age(self):
        previous = {"sites": [{"name": "old", "url": "https://old.dev"}], "fetched": 5}
        with mock.patch.object(deploys, "github_sites", return_value=([], False)), \
                mock.patch.object(deploys, "azure_sites", return_value=[]):
            self.assertEqual(deploys.discover(previous), previous)


class ErrorTest(unittest.TestCase):
    def test_messages(self):
        expired = ssl.SSLCertVerificationError()
        expired.verify_code = 10
        cases = [(urllib.error.URLError(expired), ("Certificate expired", False)),
                 (TimeoutError(), ("Timed out", True)),
                 (urllib.error.URLError(deploys.socket.gaierror()), ("Host not found", True)),
                 (urllib.error.URLError(ConnectionRefusedError()), ("No connection", True))]
        for error, expected in cases:
            with self.subTest(expected=expected):
                self.assertEqual(deploys.describe_error(error), expected)

    def test_status_codes(self):
        for code, error in ((401, ""), (403, ""), (404, "404"), (410, "410"), (503, "503")):
            with self.subTest(code=code):
                failure = urllib.error.HTTPError("https://a.dev", code, "", {}, None)
                with mock.patch.object(deploys.OPENER, "open", side_effect=failure):
                    self.assertEqual(deploys.request_once("https://a.dev")[::2], (code, error))


if __name__ == "__main__":
    unittest.main()
