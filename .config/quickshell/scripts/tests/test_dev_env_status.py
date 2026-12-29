import json
import subprocess
import tempfile
import time
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from unittest import mock

from _load import load

dev = load("dev-env-status.py")


def git(directory, *args):
    return subprocess.run(["git", "-C", str(directory), "-c", "user.name=t", "-c", "user.email=t@t",
                           "-c", "commit.gpgsign=false", *args],
                          check=True, capture_output=True, text=True).stdout.strip()


def commit(repo, name):
    (repo / name).write_text(name)
    git(repo, "add", name)
    git(repo, "commit", "-qm", name)


class PullRepoTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        git(self.root, "init", "-q", "--bare", "-b", "main", "remote.git")
        git(self.root, "clone", "-q", "remote.git", "other")
        self.other = self.root / "other"
        git(self.other, "checkout", "-qB", "main")
        commit(self.other, "base")
        git(self.other, "push", "-qu", "origin", "main")
        git(self.root, "clone", "-q", "remote.git", "local")
        self.local = self.root / "local"
        found = mock.patch.object(dev, "find_git_repos", return_value=[self.local])
        found.start()
        self.addCleanup(found.stop)
        sender = mock.patch.object(dev, "notify")
        self.notify = sender.start()
        self.addCleanup(sender.stop)

    def push(self, *names):
        for name in names:
            commit(self.other, name)
        git(self.other, "push", "-q")

    def test_fast_forward_counts_commits(self):
        self.push("a", "b")
        self.assertEqual(dev.pull_repo(str(self.local)),
                         {"ok": True, "name": "local", "commits": 2, "error": ""})
        self.assertEqual(git(self.local, "rev-parse", "HEAD"), git(self.other, "rev-parse", "HEAD"))
        self.notify.assert_called_once_with("Pulled local", "2 new commits")

    def test_diverged_branches_fail_and_keep_head(self):
        self.push("a")
        commit(self.local, "mine")
        head = git(self.local, "rev-parse", "HEAD")
        result = dev.pull_repo(str(self.local))
        self.assertFalse(result["ok"])
        self.assertIn("fast-forward", result["error"])
        self.assertEqual(git(self.local, "rev-parse", "HEAD"), head)
        self.notify.assert_called_once_with("Could not pull local", result["error"])

    def test_unknown_path_is_rejected(self):
        self.assertEqual(dev.pull_repo(str(self.other)), {"ok": False, "error": "Not a known repository"})
        self.notify.assert_not_called()

    def test_pull_waits_for_the_repo_lock(self):
        self.push("a")
        with ThreadPoolExecutor() as pool:
            with dev.repo_lock(self.local):
                pull = pool.submit(dev.pull_repo, str(self.local))
                with self.assertRaises(TimeoutError):
                    pull.result(timeout=0.3)
            self.assertEqual(pull.result(timeout=10)["commits"], 1)


class RepoWebTest(unittest.TestCase):
    def test_web_url_needs_a_github_remote(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "repos"
            root.mkdir()
            for name in ("hub", "solo"):
                git(root, "init", "-q", name)
            git(root / "hub", "remote", "add", "origin", "https://github.com/o/r.git")
            cache = Path(tmp) / "fetch.json"
            cache.write_text(json.dumps({str(root / name): time.time() for name in ("hub", "solo")}))
            with mock.patch.object(dev, "FETCH_CACHE_PATH", cache):
                repos = dev.scan_git_repos([root])["repos"]
        self.assertEqual({r["name"]: r["web"] for r in repos}, {"hub": "https://github.com/o/r", "solo": ""})


if __name__ == "__main__":
    unittest.main()
