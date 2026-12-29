import tempfile
import unittest
from pathlib import Path

import _load
import git_repos


class FindGitReposTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)

    def found(self, *repos):
        for repo in repos:
            (self.root / repo / ".git").mkdir(parents=True)
        return [str(p.relative_to(self.root)) for p in git_repos.find_git_repos([self.root])]

    def test_finds_repos_up_to_max_depth(self):
        self.assertEqual(self.found("a", "b/c", "d/e/f", "g/h/i/j", "k/l/m/n/o"),
                         ["a", "b/c", "d/e/f", "g/h/i/j"])

    def test_root_itself_is_not_listed(self):
        self.assertEqual(self.found(".", "a"), ["a"])

    def test_does_not_descend_into_repos(self):
        self.assertEqual(self.found("a", "a/vendor/b"), ["a"])

    def test_skips_hidden_node_modules_and_ignored_repos(self):
        self.assertEqual(self.found(".cache/a", "x/node_modules/b", "paru", "c"), ["c"])

    def test_git_file_counts_as_repo(self):
        (self.root / "worktree").mkdir()
        (self.root / "worktree" / ".git").write_text("gitdir: /elsewhere\n")
        self.assertEqual(self.found(), ["worktree"])

    def test_missing_root(self):
        self.assertEqual(git_repos.find_git_repos([self.root / "nope"]), [])


class ParseSlugTest(unittest.TestCase):
    def test_ssh_and_https_forms(self):
        for url in ("git@github.com:o/r.git", "git@github.com:o/r",
                    "https://github.com/o/r.git", "https://github.com/o/r",
                    "ssh://git@github.com/o/r.git", "ssh://git@github.com/o/r"):
            with self.subTest(url=url):
                self.assertEqual(git_repos.parse_slug(url), "o/r")

    def test_dotted_name_is_kept(self):
        self.assertEqual(git_repos.parse_slug("https://github.com/o/o.github.io"), "o/o.github.io")

    def test_non_github_is_none(self):
        for url in ("https://gitlab.com/o/r.git", "git@bitbucket.org:o/r", "", None):
            with self.subTest(url=url):
                self.assertIsNone(git_repos.parse_slug(url))


if __name__ == "__main__":
    unittest.main()
