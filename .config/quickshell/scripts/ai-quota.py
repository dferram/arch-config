#!/usr/bin/env python3
"""AI quota feed for DesktopDeckQuotaWidget: ai-quota.py [--force] [--notify].

Reads the credentials the Devin and Claude CLIs already store, `agy /usage` (or the
environment of a running Antigravity language server) and the ChatGPT usage API
for Codex (falling back to its session logs when the API has no answer).
Credentials are only sent to their own provider; the cache holds nothing but the quota
summary.
"""
import fcntl
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path

HOME = Path.home()
CACHE = HOME / ".cache" / "quickshell-ai-quota.json"
CACHE_TTL = 50
AGY_CLI_TTL = 300
SOURCES = ("devin", "claude", "codex", "antigravity")
# Prepaid Console balance, entered by hand: no API reports it
CLAUDE_CONSOLE_CREDIT = "50 USD"
# Granted 2026-11-27, prepaid credits expire after 6 months
CLAUDE_CONSOLE_CREDIT_RESET = "2027-05-27T00:00:00Z"


class NoRedirect(urllib.request.HTTPRedirectHandler):
    # A redirect would forward the Authorization header to another host.
    def redirect_request(self, *args):
        return None


def request_json(url, headers, body=None, local=False):
    handlers = [NoRedirect] + ([urllib.request.ProxyHandler({})] if local else [])
    req = urllib.request.Request(url, data=body, headers=headers)
    with urllib.request.build_opener(*handlers).open(req, timeout=6) as r:
        return json.load(r)


def parse_time(value):
    """Unix seconds (number or string) or ISO-8601 to epoch seconds, else None."""
    if value in (None, ""):
        return None
    try:
        return float(value)
    except (TypeError, ValueError):
        pass
    try:
        return datetime.fromisoformat(str(value).replace("Z", "+00:00")).timestamp()
    except ValueError:
        return None


def make_pool(label, source, scope, remaining, reset, stale=False):
    ts = parse_time(reset)
    return {
        "label": label,
        "source": source,
        "scope": scope,
        "remainingPct": max(0, min(100, round(remaining))),
        "resetTime": datetime.fromtimestamp(ts, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ") if ts else None,
        "stale": stale,
    }


def plan_info(status):
    def credits(value):
        return value if isinstance(value, (int, float)) and value >= 0 else None

    return {
        "planName": (status.get("planInfo") or {}).get("planName") or "",
        "promptCredits": credits(status.get("availablePromptCredits")),
        "flowCredits": credits(status.get("availableFlowCredits")),
    }


def devin_field(name):
    raw = (HOME / ".local/share/devin/credentials.toml").read_text()
    m = re.search(rf"""^{name}\s*=\s*["']?([^"'\n]+)""", raw, re.M)
    return m.group(1).strip() if m else ""


def claude_token():
    creds = json.loads((HOME / ".claude/.credentials.json").read_text())
    return (creds.get("claudeAiOauth") or {}).get("accessToken")


def codex_auth():
    auth = json.loads(
        (Path(os.environ.get("CODEX_HOME") or HOME / ".codex") / "auth.json").read_text())
    tokens = auth.get("tokens") or {}
    return tokens.get("access_token"), tokens.get("account_id")


def fetch_devin():
    key = devin_field("windsurf_api_key")
    if not key:
        return None
    api_url = devin_field("api_server_url") or "https://server.codeium.com"
    body = json.dumps({"metadata": {
        "ideName": "devin", "ideVersion": "3000.18.2", "extensionVersion": "3000.18.2",
        "requestId": "1", "apiKey": key,
    }}).encode()
    headers = {
        "Content-Type": "application/json",
        "Connect-Protocol-Version": "1",
        "Authorization": f"Bearer {key}",
        "User-Agent": "connect-es/1.7.0",
    }
    for attempt in range(3):
        try:
            data = request_json(f"{api_url}/exa.seat_management_pb.SeatManagementService/GetUserStatus", headers, body)
            break
        except Exception:
            if attempt == 2:
                return None
            time.sleep(0.4)
    status = data["userStatus"]["planStatus"]
    windows = [("daily", "daily")]
    if not (status.get("planInfo") or {}).get("hideWeeklyQuota"):
        windows.append(("weekly", "weekly"))
    pools = []
    for scope, prefix in windows:
        reset = status.get(f"{prefix}QuotaResetAtUnix")
        # proto3 JSON omits zero values: a reset time without a percent means exhausted.
        pct = status.get(f"{prefix}QuotaRemainingPercent", 0 if reset else None)
        if isinstance(pct, (int, float)) and pct >= 0:
            pools.append(make_pool("Devin", "devin", scope, pct, reset))
    return {**plan_info(status), "pools": pools}


def fetch_claude():
    token = claude_token()
    if not token:
        return None
    data = request_json("https://api.anthropic.com/api/oauth/usage", {
        "Authorization": f"Bearer {token}",
        "anthropic-beta": "oauth-2025-04-20",
        "Content-Type": "application/json",
    })
    pools = []
    for name, scope in (("five_hour", "5h"), ("seven_day", "weekly")):
        bucket = data.get(name) or {}
        used = bucket.get("utilization")
        if not isinstance(used, (int, float)):
            continue
        used_pct = used if used > 1 else used * 100
        pools.append(make_pool("Claude Code", "claude", scope, 100 - used_pct, bucket.get("resets_at")))
    return {"pools": pools}


def agy_endpoints():
    found = []
    for path in Path("/proc").glob("[0-9]*/environ"):
        try:
            env = dict(e.split("=", 1) for e in path.read_bytes().decode("latin1").split("\0") if "=" in e)
        except OSError:
            continue
        pair = (env.get("ANTIGRAVITY_LS_ADDRESS"), env.get("ANTIGRAVITY_CSRF_TOKEN"))
        if all(pair) and pair not in found:
            found.append(pair)
    return found


def summarize_agy(data):
    status = data["userStatus"]
    lowest = {}
    for config in (status.get("cascadeModelConfigData") or {}).get("clientModelConfigs") or []:
        quota = config.get("quotaInfo") or {}
        fraction = quota.get("remainingFraction")
        if not isinstance(fraction, (int, float)):
            continue
        label = str(config.get("label") or "")
        if re.search(r"^Gemini 4|^Gemini [\d.]+ Flash|^Orchestrator", label, re.I):
            group = "Gemini 4 / Flash"
        elif re.search(r"^Claude|^GPT", label, re.I):
            group = "Claude / GPT"
        else:
            group = label.split("(")[0].strip()[:18] or "Other"
        if group not in lowest or fraction < lowest[group][0]:
            lowest[group] = (fraction, quota.get("resetTime"))
    pools = [make_pool(group, "antigravity", "", f * 100, reset) for group, (f, reset) in lowest.items()]
    return {**plan_info(status.get("planStatus") or {}), "pools": pools}


def fetch_antigravity_cli():
    if shutil.which("agy") is None:
        return None
    out = subprocess.run(["agy", "-p", "/usage", "--output-format", "json", "--print-timeout", "25s"],
                         capture_output=True, text=True, timeout=35, stdin=subprocess.DEVNULL).stdout
    data = json.loads(out[out.find("{"):out.rfind("}") + 1])
    if data.get("status") != "SUCCESS":
        return None
    pools = []
    for group in data["command"]["data"]["groups"]:
        name = group["name"]
        label = "Claude · GPT" if name == "Claude and GPT models" else re.sub(r"\s+models$", "", name, flags=re.I)
        for bucket in group.get("buckets") or []:
            fraction = bucket.get("remaining_fraction")
            if isinstance(fraction, (int, float)):
                pools.append(make_pool(label, "antigravity", bucket.get("window") or "",
                                       fraction * 100, bucket.get("reset_time")))
    return {"pools": pools, "cli": True} if pools else None


def fetch_antigravity():
    got = safe(fetch_antigravity_cli)
    if got:
        return got
    for address, token in agy_endpoints():
        try:
            return summarize_agy(request_json(
                f"http://{address}/exa.language_server_pb.LanguageServerService/GetUserStatus",
                {
                    "Content-Type": "application/json",
                    "Connect-Protocol-Version": "1",
                    "x-codeium-csrf-token": token,
                    "x-antigravity-csrf-token": token,
                },
                b"{}", local=True))
        except Exception:
            continue
    return None


def last_rate_limits(path):
    with open(path, "rb") as f:
        f.seek(max(0, os.fstat(f.fileno()).st_size - 256 * 1024))
        lines = f.read().decode("utf-8", "replace").splitlines()
    for line in reversed(lines):
        if "token_count" not in line:
            continue
        try:
            row = json.loads(line)
            payload = row["payload"]
            if payload["type"] == "token_count" and payload["rate_limits"]:
                return parse_time(row["timestamp"]) or 0, payload["rate_limits"]
        except (ValueError, KeyError, TypeError):
            continue
    return None


def codex_wham_limits():
    token, account = codex_auth()
    if not token:
        return None
    data = request_json("https://chatgpt.com/backend-api/wham/usage", {
        "Authorization": f"Bearer {token}",
        "chatgpt-account-id": account or "",
    })
    windows = data.get("rate_limit") or {}
    limits = {}
    for name in ("primary", "secondary"):
        w = windows.get(f"{name}_window") or {}
        seconds = w.get("limit_window_seconds")
        if seconds:
            limits[name] = {
                "used_percent": w.get("used_percent"),
                "window_minutes": seconds / 60,
                "resets_at": w.get("reset_at"),
            }
    return (time.time(), limits) if limits else None


def codex_session_limits():
    root = Path(os.environ.get("CODEX_HOME") or HOME / ".codex") / "sessions"

    def mtime(path):
        try:
            return path.stat().st_mtime
        except OSError:
            return 0

    newest = sorted(root.rglob("*.jsonl"), key=mtime, reverse=True)[:5]
    readings = [r for r in (safe(lambda: last_rate_limits(p)) for p in newest) if r]
    return max(readings, key=lambda r: r[0]) if readings else None


def fetch_codex():
    reading = safe(codex_wham_limits) or safe(codex_session_limits)
    if not reading:
        return None
    read_at, limits = reading
    now = time.time()
    pools = []
    for name in ("primary", "secondary"):
        bucket = limits.get(name) or {}
        used, minutes = bucket.get("used_percent"), bucket.get("window_minutes")
        reset = parse_time(bucket.get("resets_at"))
        if not isinstance(used, (int, float)) or not minutes:
            continue
        scope = {10080: "weekly", 43200: "monthly"}.get(minutes) or f"{minutes / 60:g}h"
        if reset and reset <= now:
            if now - reset >= 86400:
                continue
            pools.append(make_pool("Codex", "codex", scope, 100, None, False))
            continue
        pools.append(make_pool("Codex", "codex", scope, 100 - used, reset, now - read_at > 900))
    return {"pools": pools}


def safe(fetch):
    try:
        return fetch()
    except Exception:
        return None


def window_hours(pool):
    scope = pool["scope"]
    named = {"daily": 24, "weekly": 168, "monthly": 720}
    if scope in named:
        return named[scope]
    return float(scope[:-1]) if scope.endswith("h") else 0


def alive(pool, now):
    ts = parse_time(pool.get("resetTime"))
    return ts is None or ts > now


def quota_cell(pools):
    if not pools:
        return None
    low = min(pools, key=lambda p: p["remainingPct"])
    return {"pct": low["remainingPct"], "reset": low["resetTime"], "stale": low["stale"]}


def describe_providers(pools, devin_plan):
    def entry(source, name, sub, own):
        return {"id": source, "name": name, "sub": sub,
                "short": quota_cell([p for p in own if p["scope"] != "weekly"]),
                "week": quota_cell([p for p in own if p["scope"] == "weekly"])}

    def of(source):
        return [p for p in pools if p["source"] == source]

    def missing(credential):
        return "No data" if safe(credential) else "Not signed in"

    devin, claude, codex, agy = map(of, SOURCES)
    providers = [
        entry("devin", "Devin", devin_plan if devin else missing(lambda: devin_field("windsurf_api_key")), devin),
        # Without an OAuth plan Claude runs on Console credits, which no API reports
        entry("claude", "Claude Code", "" if claude else ("No data" if safe(claude_token) else "Console credits"), claude),
    ]
    for label in dict.fromkeys(p["label"] for p in agy):
        providers.append(entry("antigravity", "Antigravity", label, [p for p in agy if p["label"] == label]))
    if not agy:
        providers.append(entry("antigravity", "Antigravity",
                               "No data" if shutil.which("agy") else "Not installed", []))
    providers.append(entry("codex", "Codex", "" if codex else "No reading", codex))
    if not claude and not safe(claude_token):
        providers[1].update(short={"text": ""}, week={"text": CLAUDE_CONSOLE_CREDIT,
                                                    "reset": CLAUDE_CONSOLE_CREDIT_RESET})
    return providers


def build_quota(previous, fetched_at, force):
    now = time.time()
    old_pools = previous.get("pools", [])
    cached_agy = [p for p in old_pools if p["source"] == "antigravity"]
    reuse_agy = (not force and bool(cached_agy) and all(alive(p, now) for p in cached_agy)
                 and now - fetched_at.get("antigravity", 0) < AGY_CLI_TTL)
    fetchers = (fetch_devin, fetch_claude, fetch_codex, (lambda: None) if reuse_agy else fetch_antigravity)
    with ThreadPoolExecutor(max_workers=len(fetchers)) as ex:
        results = dict(zip(SOURCES, ex.map(safe, fetchers)))
    now = time.time()
    if not reuse_agy:
        if (results["antigravity"] or {}).get("cli"):
            fetched_at["antigravity"] = now
        else:
            fetched_at.pop("antigravity", None)
    pools = []
    fresh = False
    for source in SOURCES:
        got = (results[source] or {}).get("pools")
        if got:
            fresh = True
        elif source == "antigravity" and reuse_agy:
            got = cached_agy
        else:
            got = [{**p, "stale": True} for p in old_pools if p["source"] == source and alive(p, now)]
        pools += sorted(got, key=window_hours)
    plans = [r for r in (results["devin"], results["antigravity"]) if r and "planName" in r] or [previous]
    plan_name = next((r["planName"] for r in plans if r.get("planName")), "")
    old_sub = next((p["sub"] for p in previous.get("providers", []) if p["id"] == "devin"), "")
    devin_plan = results["devin"]["planName"] if results["devin"] else old_sub
    return {
        "planName": plan_name,
        "promptCredits": next((r["promptCredits"] for r in plans if r.get("promptCredits") is not None), None),
        "flowCredits": next((r["flowCredits"] for r in plans if r.get("flowCredits") is not None), None),
        "updatedAt": int(now * 1000) if fresh else previous.get("updatedAt", 0),
        "pools": pools,
        "providers": describe_providers(pools, devin_plan),
    }


def pool_key(pool):
    return f"{pool['source']}|{pool['scope']}|{pool['label']}"


def next_poll_sec(pools, now=None):
    """When to poll again: 45 s after the soonest reset of a low pool.

    A reset that already passed without the pool recovering gets a 2-minute
    recheck until the provider rolls over. No upcoming reset: refresh in 30 min.
    """
    now = time.time() if now is None else now
    due = []
    for pool in pools:
        if pool.get("remainingPct", 100) >= 95:
            continue
        ts = parse_time(pool.get("resetTime"))
        if ts is None:
            continue
        due.append(max(120, ts - now + 45))
    return int(max(90, min(due + [1800])))


def window_token(old, pool):
    return pool.get("resetTime") or (f"after:{old['resetTime']}" if old and old.get("resetTime") else "refreshed")


def pools_to_notify(prev, new, notified):
    """Pools of `new` whose limit reset since `prev`; `notified` maps pool key -> window."""
    before = {pool_key(p): p for p in prev
              if isinstance(p, dict) and {"source", "scope", "label"} <= p.keys()}
    due = []
    for pool in new:
        key = pool_key(pool)
        old = before.get(key)
        was = old.get("remainingPct") if old else None
        now_pct = pool["remainingPct"]
        if not isinstance(was, (int, float)):
            continue
        old_reset = old.get("resetTime")
        new_reset = pool.get("resetTime")
        low_recovered = was <= 50 and (now_pct >= 90 or now_pct - was >= 40)
        window_rolled = bool(old_reset) and new_reset != old_reset and was <= 80 and now_pct >= 95
        if not (low_recovered or window_rolled):
            continue
        token = window_token(old, pool)
        if notified.get(key) == token:
            continue
        due.append(pool)
    return due


APP_NAMES = {"devin": "Devin", "claude": "Claude", "codex": "Codex", "antigravity": "Antigravity"}


def send_notification(pool):
    app_name = APP_NAMES.get(pool.get("source"), "AI Usage")
    label = " ".join(filter(None, [pool["label"], pool["scope"]]))
    title = f"{label} reset · {pool['remainingPct']}%"
    try:
        subprocess.run(["notify-send", "-a", app_name, "-t", "6000", title,
                        f"{pool['remainingPct']}% available"], timeout=5, check=False)
    except (OSError, subprocess.SubprocessError):
        pass


def load_cache():
    try:
        data = json.loads(CACHE.read_text())
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def save_cache(data):
    fd, tmp = tempfile.mkstemp(dir=CACHE.parent, prefix=CACHE.name)  # created 0600
    with os.fdopen(fd, "w") as f:
        json.dump(data, f)
    os.replace(tmp, CACHE)


def run(force, notify):
    cache = load_cache()
    if (not force and time.time() - cache.get("fetchedAt", 0) < CACHE_TTL
            and "providers" in cache.get("modelQuota", {})):
        return cache["modelQuota"]
    fetched_at = cache.get("sourceFetchedAt") or {}
    quota = build_quota(cache.get("modelQuota") or {}, fetched_at, force)
    notified = cache.get("notified") or {}
    # Readings as of the last --notify run, so widget refreshes in between don't hide a reset.
    baseline = cache.get("baseline") or {}
    if notify:
        for pool in quota["pools"]:
            if not pool.get("resetTime") and pool["remainingPct"] <= 50:
                if notified.get(pool_key(pool)) == "refreshed":
                    del notified[pool_key(pool)]
        for pool in pools_to_notify(list(baseline.values()), quota["pools"], notified):
            send_notification(pool)
            key = pool_key(pool)
            notified[key] = window_token(baseline.get(key), pool)
        baseline.update({pool_key(p): p for p in quota["pools"]})
    quota["nextPollSec"] = next_poll_sec(quota["pools"])
    save_cache({"modelQuota": quota, "fetchedAt": time.time(), "sourceFetchedAt": fetched_at,
                "notified": notified, "baseline": baseline})
    return quota


def main():
    quota = {"planName": "", "promptCredits": None, "flowCredits": None, "updatedAt": 0, "pools": []}
    ok = True
    try:
        CACHE.parent.mkdir(parents=True, exist_ok=True)
        # Serialises the widget's and the shell's runs so neither overwrites the other's state.
        with open(CACHE.with_suffix(".lock"), "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            quota = run("--force" in sys.argv, "--notify" in sys.argv)
    except Exception:
        ok = False
        quota = load_cache().get("modelQuota") or quota
    print(json.dumps({"ok": ok, "modelQuota": quota}))


if __name__ == "__main__":
    main()
