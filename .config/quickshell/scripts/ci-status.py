#!/usr/bin/env python3
"""CI feed for DesktopCiWidget: ci-status.py get [--force].

Lists one GitHub Actions run per local repo with a GitHub remote: of the latest run of each
workflow, a failed one first, then a running one, then the newest. Uses the
session the `gh` CLI already has. Tokens and `gh` output never reach the JSON or the cache.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from pathlib import Path

from git_repos import find_git_repos, repo_slug

HOME = Path.home()
CACHE = HOME / ".cache" / "quickshell-ci-status.json"
CACHE_TTL = 300
RUN_FIELDS = "status,conclusion,workflowName,headBranch,createdAt,url,workflowDatabaseId"
HISTORY = 5
STATE_RANK = {"failure": 0, "running": 1}
NOT_INSTALLED = "GitHub CLI is not installed"
NOT_SIGNED_IN = "GitHub CLI is not signed in"
UNREACHABLE = "Could not reach GitHub"


def local_slugs():
    slugs = {}
    for directory in find_git_repos():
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
    return sorted(runs, key=lambda r: (STATE_RANK.get(r["state"], 2), -r["ts"]))


def worst_run(runs):
    """Pick from the latest run of each workflow, with that workflow's history; runs come newest first."""
    workflows = {}
    for run in runs:
        if isinstance(run, dict):
            state = run_state(run.get("status"), run.get("conclusion"))
            workflows.setdefault(run.get("workflowDatabaseId") or run.get("workflowName"), []).append((state, run))
    if not workflows:
        return None
    worst = min(workflows.values(), key=lambda w: STATE_RANK.get(w[0][0], 2))
    return dict(worst[0][1], history=[state for state, _ in worst[:HISTORY]][::-1])


def fetch_run(slug):
    """Return (run to show or None, error string or "")."""
    try:
        result = subprocess.run(["gh", "run", "list", "-R", slug, "-L", "20", "--json", RUN_FIELDS],
                                capture_output=True, text=True, timeout=15)
        if result.returncode != 0:
            auth = result.returncode == 4 or "gh auth login" in result.stderr or "HTTP 401" in result.stderr
            return None, NOT_SIGNED_IN if auth else UNREACHABLE
        runs = json.loads(result.stdout)
        if not isinstance(runs, list):
            return None, UNREACHABLE
        return worst_run(runs), ""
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
        "history": run.get("history") or [],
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
