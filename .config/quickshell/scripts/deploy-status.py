#!/usr/bin/env python3
"""Deployed-site feed for DesktopDeploysWidget: deploy-status.py get [--force] [--notify].

Sites are the homepages of the user's GitHub repos (through the `gh` session), the Azure hosts
named by the workflows of local repos, and the ones listed in ~/.config/quickshell-deploys.json.
"""
import fcntl
import json
import os
import re
import socket
import ssl
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from pathlib import Path
from urllib.parse import urlsplit

from git_repos import find_git_repos

HOME = Path.home()
CACHE = HOME / ".cache" / "quickshell-deploys.json"
CONFIG = HOME / ".config" / "quickshell-deploys.json"
ICON = Path(__file__).resolve().parent.parent / "icons" / "github.svg"
CACHE_TTL = 300
DISCOVERY_TTL = 6 * 3600
HISTORY = 8
TIMEOUT = 10
SLOW_MS = 2000
CERT_WARN_DAYS = 14
USER_AGENT = "deploy-status/1.0"
STATE_RANK = {"down": 0, "slow": 1, "up": 2}
SWA_FILE_RE = re.compile(r"^azure-static-web-apps-([a-z0-9-]+)\.ya?ml$", re.IGNORECASE)
APP_NAME_RE = re.compile(r"""^[ \t]*app-name:[ \t]*(['"]?)([A-Za-z0-9-]+)\1[ \t]*(?:#.*)?$""", re.MULTILINE)


def is_web_url(url):
    try:
        parts = urlsplit(url)
        return parts.scheme in ("http", "https") and bool(parts.hostname)
    except (TypeError, ValueError, AttributeError):
        return False


def url_key(url):
    return url.rstrip("/")


class WebRedirects(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not is_web_url(newurl):
            return None
        return super().redirect_request(req, fp, code, msg, headers, newurl)


OPENER = urllib.request.build_opener(WebRedirects)


def describe_error(error):
    """Return (short message, network level)."""
    reason = getattr(error, "reason", error)
    if isinstance(reason, ssl.SSLCertVerificationError):
        return ("Certificate expired" if reason.verify_code == 10 else "Certificate error"), False
    if isinstance(reason, TimeoutError):
        return "Timed out", True
    if isinstance(reason, socket.gaierror):
        return "Host not found", True
    return "No connection", True


def request_once(url):
    """Return (HTTP status or 0, milliseconds, error, network level)."""
    started = time.monotonic()
    status, error, network = 0, "", False
    try:
        request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
        with OPENER.open(request, timeout=TIMEOUT) as response:
            status = response.status
            response.read(1024)
    except urllib.error.HTTPError as e:
        status = e.code
        e.close()
    except Exception as e:
        status = 0
        error, network = describe_error(e)
    ms = int((time.monotonic() - started) * 1000)
    if status and (status >= 500 or status in (404, 410)):
        error = str(status)
    return status, ms, error, network


def probe(url):
    return request_once(url)[0] or None


def resolves(host):
    try:
        socket.getaddrinfo(host, 443)
        return True
    except (OSError, UnicodeError):
        return False


def cert_days(url):
    parts = urlsplit(url)
    if parts.scheme != "https":
        return None
    try:
        context = ssl.create_default_context()
        with socket.create_connection((parts.hostname, parts.port or 443), timeout=TIMEOUT) as raw:
            with context.wrap_socket(raw, server_hostname=parts.hostname) as tls:
                expires = ssl.cert_time_to_seconds(tls.getpeercert()["notAfter"])
        return int((expires - time.time()) // 86400)
    except (OSError, ValueError, KeyError, TypeError):
        return None


def read_config():
    """Return (sites to add, names or URLs to hide)."""
    try:
        data = json.loads(CONFIG.read_text(encoding="utf-8"))
        add = [{"name": str(s.get("name") or urlsplit(s["url"]).netloc), "url": s["url"]}
               for s in data.get("add", []) if is_web_url(s.get("url"))]
        hide = {url_key(h).casefold() for h in data.get("hide", []) if isinstance(h, str)}
        return add, hide
    except (OSError, ValueError, TypeError, AttributeError, KeyError):
        return [], set()


def github_sites():
    """Return (sites, ok). ok is False when GitHub could not be asked."""
    try:
        result = subprocess.run(["gh", "repo", "list", "--limit", "200", "--no-archived",
                                 "--json", "nameWithOwner,homepageUrl"],
                                capture_output=True, text=True, timeout=30)
        if result.returncode != 0:
            return [], False
        return [{"name": r["nameWithOwner"].split("/")[-1], "url": r["homepageUrl"].strip()}
                for r in json.loads(result.stdout)
                if is_web_url((r.get("homepageUrl") or "").strip())], True
    except FileNotFoundError:
        return [], True
    except (OSError, ValueError, TypeError, KeyError, AttributeError, subprocess.SubprocessError):
        return [], False


def workflow_apps(directory):
    """Return ([Static Web Apps slugs], [Web App names]) named by a repo's workflows."""
    slugs, apps = [], []
    for path in sorted((directory / ".github" / "workflows").glob("*.y*ml")):
        match = SWA_FILE_RE.match(path.name)
        if match:
            slugs.append(match[1].lower())
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        apps += [m[2] for m in APP_NAME_RE.finditer(text) if m[2] not in apps]
    return slugs, apps


def swa_url(slug, prober):
    candidates = [f"https://{slug}.azurestaticapps.net"]
    candidates += [f"https://{slug}.{n}.azurestaticapps.net" for n in range(1, 8)]
    with ThreadPoolExecutor(max_workers=8) as pool:
        for url, status in zip(candidates, pool.map(prober, candidates)):
            if status is not None and status != 404:
                return url
    return None


def azure_sites(previous=(), prober=probe, resolver=resolves):
    """A host found before stays listed when it stops answering, so it shows as down."""
    known = [s["url"] for s in previous]
    sites = []
    for directory in find_git_repos():
        slugs, apps = workflow_apps(directory)
        for slug in slugs:
            url = swa_url(slug, prober) or next(
                (u for u in known if u.startswith(f"https://{slug}.") and u.endswith(".azurestaticapps.net")), None)
            if url:
                sites.append({"name": directory.name, "url": url, "alt": slug})
        for app in apps:
            host = f"{app.lower()}.azurewebsites.net"
            if f"https://{host}" in known or resolver(host):
                sites.append({"name": directory.name, "url": f"https://{host}", "alt": app})
    return sites


def discover(previous):
    github, ok = github_sites()
    sites = github + azure_sites(previous.get("sites", []))
    if ok:
        return {"sites": sites, "fetched": int(time.time())}
    found = {url_key(s["url"]) for s in sites}
    sites += [s for s in previous.get("sites", []) if url_key(s["url"]) not in found]
    return {"sites": sites, "fetched": previous.get("fetched", 0)}


def targets_for(discovered, add, hide):
    sites = {}
    for site in add + discovered:
        sites.setdefault(url_key(site["url"]), site)
    names = [s["name"].casefold() for s in sites.values()]
    targets = []
    for key, site in sites.items():
        name = site.get("alt") if names.count(site["name"].casefold()) > 1 else None
        name = name or site["name"]
        if key.casefold() not in hide and name.casefold() not in hide and site["name"].casefold() not in hide:
            targets.append({"name": name, "url": site["url"]})
    return targets


def check(target):
    url = target["url"]
    status, ms, error, network = request_once(url)
    if error:
        status, ms, error, network = request_once(url)
    state = "down" if error else "slow" if ms > SLOW_MS else "up"
    return {"name": target["name"], "url": url, "host": urlsplit(url).netloc, "state": state,
            "status": status, "ms": ms, "certDays": None if network else cert_days(url),
            "error": error, "network": network}


def refresh(cache, targets):
    """Check every target and fold the results into the cache."""
    with ThreadPoolExecutor(max_workers=6) as pool:
        results = list(pool.map(check, targets))
    cache["fetched"] = int(time.time())
    cache["checked"] = [url_key(t["url"]) for t in targets]
    cache["offline"] = bool(results) and all(r["network"] for r in results)
    if cache["offline"]:
        return
    previous = {url_key(s["url"]): s for s in cache["sites"]}
    watch = {}
    for site in results:
        key = url_key(site["url"])
        del site["network"]
        sample = -1 if site["state"] == "down" else site["ms"]
        site["history"] = (previous.get(key, {}).get("history", []) + [sample])[-HISTORY:]
        state = dict(cache["watch"].get(key, {}))
        state["fails"] = state.get("fails", 0) + 1 if site["state"] == "down" else 0
        watch[key] = state
    cache["sites"] = results
    cache["watch"] = watch


def send(title, body):
    try:
        return subprocess.run(["notify-send", "-a", "Deploys", "-t", "8000", "-i", ICON.as_uri(), title, body],
                              timeout=5).returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def notify_changes(sites, watch):
    for site in sites:
        state = watch.setdefault(url_key(site["url"]), {})
        name, host = site["name"], site["host"]
        if state.get("fails", 0) >= 2 and not state.get("downSent"):
            state["downSent"] = send(f"{name} is down", f"{site['error']} · {host}")
        elif state.get("downSent") and not state.get("fails"):
            state["downSent"] = not send(f"{name} is back up", host)
        days = site.get("certDays")
        if days is None:
            continue
        if days > CERT_WARN_DAYS:
            state["certSent"] = False
        elif not state.get("certSent"):
            left = "has expired" if days < 0 else f"expires in {days} day{'' if days == 1 else 's'}"
            state["certSent"] = send(f"{name}: certificate {left}", host)


def empty_cache():
    return {"sites": [], "checked": [], "watch": {}, "discovery": {"sites": [], "fetched": 0},
            "offline": False, "fetched": 0}


def read_cache():
    try:
        data = json.loads(CACHE.read_text(encoding="utf-8"))
        base = empty_cache()
        if all(isinstance(data[k], type(v)) for k, v in base.items()):
            return data
    except (OSError, ValueError, KeyError, TypeError):
        pass
    return empty_cache()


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


@contextmanager
def locked():
    CACHE.parent.mkdir(parents=True, exist_ok=True)
    with open(CACHE.with_suffix(".lock"), "w") as handle:
        fcntl.flock(handle, fcntl.LOCK_EX)
        yield


def result_for(sites, offline=False, error="", fetched=0):
    return {"sites": sites, "down": sum(s["state"] == "down" for s in sites), "total": len(sites),
            "offline": offline, "error": error, "fetched": fetched}


def get(force=False, notify=False):
    with locked():
        cache = read_cache()
        add, hide = read_config()
        targets = targets_for(cache["discovery"]["sites"], add, hide)
        fresh = (not force and 0 <= time.time() - cache["fetched"] < CACHE_TTL
                 and {url_key(t["url"]) for t in targets} <= set(cache["checked"]))
        if not fresh:
            discovery = cache["discovery"]
            if not discovery["sites"] or time.time() - discovery["fetched"] >= DISCOVERY_TTL:
                cache["discovery"] = discover(discovery)
                targets = targets_for(cache["discovery"]["sites"], add, hide)
            refresh(cache, targets)
        names = {url_key(t["url"]): t["name"] for t in targets}
        sites = [dict(s, name=names[url_key(s["url"])]) for s in cache["sites"] if url_key(s["url"]) in names]
        sites.sort(key=lambda s: (STATE_RANK[s["state"]], s["name"].casefold()))
        if notify and not cache["offline"]:
            notify_changes(sites, cache["watch"])
        write_cache(cache)
    return result_for(sites, cache["offline"], fetched=cache["fetched"])


def main(argv):
    if argv[:1] != ["get"]:
        print("usage: deploy-status.py get [--force] [--notify]", file=sys.stderr)
        sys.exit(2)
    try:
        data = get("--force" in argv, "--notify" in argv)
    except Exception:
        data = result_for([], error="Could not check sites")
    print(json.dumps(data))


if __name__ == "__main__":
    main(sys.argv[1:])
