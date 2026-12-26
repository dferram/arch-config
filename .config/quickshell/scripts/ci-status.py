#!/usr/bin/env python3
"""CI feed for DesktopCiWidget: ci-status.py get [--force].

Lists the latest GitHub Actions run of every local repo with a GitHub remote, using the
session the `gh` CLI already has. Tokens and `gh` output never reach the JSON or the cache.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from pathlib import Path

HOME = Path.home()
CACHE = HOME / ".cache" / "quickshell-ci-status.json"
CACHE_TTL = 300
ROOTS = ("Personal", "Colgate-Palmolive", "Projects")
SLUG_RE = re.compile(r"^(?:git@github\.com:|ssh://git@github\.com/|https://github\.com/)([\w.-]+)/([\w.-]+?)(?:\.git)?/?$")
RUN_FIELDS = "status,conclusion,workflowName,headBranch,createdAt,url"
NOT_INSTALLED = "GitHub CLI is not installed"
NOT_SIGNED_IN = "GitHub CLI is not signed in"
UNREACHABLE = "Could not reach GitHub"


def find_repos(roots=None):
    """Repos directly inside each root, or one folder further down."""
    dirs = []
    for root in roots or [HOME / name for name in ROOTS]:
        try:
            entries = sorted(Path(root).iterdir())
        except OSError:
            continue
        for entry in entries:
            if not entry.is_dir():
                continue
            if (entry / ".git").exists():
                dirs.append(entry)
                continue
            try:
                dirs.extend(sub for sub in sorted(entry.iterdir()) if sub.is_dir() and (sub / ".git").exists())
            except OSError:
                pass
    return dirs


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


def local_slugs():
    slugs = {}
    for directory in find_repos():
        slug = repo_slug(directory)
        if slug:
            slugs.setdefault(slug, directory.name)
    return slugs


def run_state(status, conclusion):
    if status in ("queued", "in_progress", "waiting", "requested", "pending"):
        return "running"
    if conclusion == "success":
        return "success"
    if conclusion in ("failure", "timed_out", "startup_failure"):
        return "failure"
    return "cancelled"


def fmt_ago(seconds):
    s = max(0, int(seconds))
    if s < 60:
        return "now"
    if s < 3600:
        return f"{s // 60}m"
    if s < 86400:
        return f"{s // 3600}h"
    days = s // 86400
    if days < 7:
        return f"{days}d"
    if days < 30:
        return f"{days // 7}w"
    if days < 365:
        return f"{days // 30}mo"
    return f"{days // 365}y"


def sort_runs(runs):
    rank = {"failure": 0, "running": 1}
    return sorted(runs, key=lambda r: (rank.get(r["state"], 2), -r["ts"]))


def fetch_run(slug):
    """Return (latest run or None, error string or "")."""
    try:
        result = subprocess.run(["gh", "run", "list", "-R", slug, "-L", "1", "--json", RUN_FIELDS],
                                capture_output=True, text=True, timeout=15)
        if result.returncode != 0:
            auth = result.returncode == 4 or "gh auth login" in result.stderr or "HTTP 401" in result.stderr
            return None, NOT_SIGNED_IN if auth else UNREACHABLE
        runs = json.loads(result.stdout)
        if not isinstance(runs, list):
            return None, UNREACHABLE
        return (runs[0] if runs else None), ""
    except FileNotFoundError:
        return None, NOT_INSTALLED
    except (OSError, ValueError, subprocess.SubprocessError):
        return None, UNREACHABLE


def make_entry(slug, name, run):
    try:
        ts = int(datetime.fromisoformat(run["createdAt"].replace("Z", "+00:00")).timestamp())
    except (KeyError, AttributeError, ValueError):
        ts = 0
    return {
        "name": name,
        "repo": slug,
        "workflow": run.get("workflowName") or "",
        "branch": run.get("headBranch") or "",
        "state": run_state(run.get("status"), run.get("conclusion")),
        "url": run.get("url") or "",
        "ts": ts,
        "ago": "",
    }


def result_for(repos, error="", fetched=0):
    return {
        "repos": repos,
        "failing": sum(r["state"] == "failure" for r in repos),
        "running": sum(r["state"] == "running" for r in repos),
        "total": len(repos),
        "error": error,
        "fetched": fetched,
    }


def fetch_all():
    """Return (result, ok). ok is False when nothing could be fetched."""
    started = int(time.time())
    if not shutil.which("gh"):
        return result_for([], NOT_INSTALLED, started), False
    slugs = local_slugs()
    with ThreadPoolExecutor(max_workers=6) as pool:
        fetched = dict(zip(slugs, pool.map(fetch_run, slugs)))
    errors = [error for _, error in fetched.values()]
    if errors and all(errors):
        error = errors[0] if all(e == errors[0] for e in errors) else UNREACHABLE
        return result_for([], error, started), False
    repos = [make_entry(slug, slugs[slug], run) for slug, (run, _) in fetched.items() if run]
    return result_for(sort_runs(repos), fetched=started), True


def read_cache():
    try:
        data = json.loads(CACHE.read_text(encoding="utf-8"))
        if isinstance(data["repos"], list) and isinstance(data["fetched"], (int, float)):
            return data
    except (OSError, ValueError, KeyError, TypeError):
        pass
    return None


def write_cache(data):
    try:
        CACHE.parent.mkdir(parents=True, exist_ok=True)
        fd, tmp = tempfile.mkstemp(dir=CACHE.parent, prefix=CACHE.name, suffix=".tmp")
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                json.dump(data, f)
            os.replace(tmp, CACHE)
        finally:
            if os.path.exists(tmp):
                os.unlink(tmp)
    except OSError:
        pass


def with_ages(data):
    now = time.time()
    for repo in data["repos"]:
        repo["ago"] = fmt_ago(now - repo["ts"]) if repo["ts"] else ""
    return data


def get(force=False):
    cache = read_cache()
    if cache and not force and 0 <= time.time() - cache["fetched"] < CACHE_TTL:
        return with_ages(cache)
    data, ok = fetch_all()
    if ok:
        write_cache(data)
    elif cache and data["error"] == UNREACHABLE:
        return with_ages(dict(cache, stale=True))
    return with_ages(data)


def main(argv):
    if argv[:1] != ["get"]:
        print("usage: ci-status.py get [--force]", file=sys.stderr)
        sys.exit(2)
    try:
        data = get("--force" in argv)
    except Exception:
        data = result_for([], "Could not read CI status")
    print(json.dumps(data))


if __name__ == "__main__":
    main(sys.argv[1:])
