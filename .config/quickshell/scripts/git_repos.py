"""Local git repository discovery and GitHub remotes, shared by the widget scripts."""
import os
import re
import subprocess
from pathlib import Path

ROOTS = ("Personal", "Colgate-Palmolive", "Projects")
MAX_REPO_DEPTH = 4
IGNORED_REPOS = {"paru", "Matrix-Morpheus-GRUB-Theme"}
SLUG_RE = re.compile(r"^(?:git@github\.com:|ssh://git@github\.com/|https://github\.com/)([\w.-]+)/([\w.-]+?)(?:\.git)?/?$")


def find_git_repos(roots=None):
    """Return repos up to MAX_REPO_DEPTH levels below each root, without descending into them."""
    repo_dirs = []
    for root in map(Path, roots or [Path.home() / name for name in ROOTS]):
        for current, dirs, files in os.walk(root):
            path = Path(current)
            if path != root and (".git" in dirs or ".git" in files):
                dirs.clear()
                if path.name not in IGNORED_REPOS:
                    repo_dirs.append(path)
            elif len(path.relative_to(root).parts) >= MAX_REPO_DEPTH:
                dirs.clear()
            else:
                dirs[:] = sorted(d for d in dirs if not d.startswith(".") and d != "node_modules")
    return repo_dirs


def parse_slug(url):
    match = SLUG_RE.match((url or "").strip())
    return f"{match[1]}/{match[2]}" if match else None


def git_output(directory, *args):
    try:
        result = subprocess.run(["git", "-C", str(directory), *args], capture_output=True, text=True, timeout=5)
    except (OSError, subprocess.SubprocessError):
        return ""
    return result.stdout.strip() if result.returncode == 0 else ""


def repo_slug(directory):
    url = git_output(directory, "remote", "get-url", "origin")
    if not url:
        remotes = git_output(directory, "remote").split()
        url = git_output(directory, "remote", "get-url", remotes[0]) if remotes else ""
    return parse_slug(url)
