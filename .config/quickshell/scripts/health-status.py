#!/usr/bin/env python3
"""System health feed for DesktopHealthWidget: health-status.py get [--force] [--notify].

Every check runs without root and on its own: one that fails reads "–" and stays ok.
"""
import fcntl
import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from collections import Counter
from contextlib import contextmanager
from pathlib import Path

HOME = Path.home()
CACHE = HOME / ".cache" / "quickshell-health.json"
CACHE_TTL = 60
BATTERY_LIMIT = Path("/sys/class/power_supply/BAT0/charge_control_end_threshold")
MODULES = Path("/usr/lib/modules")
MEMINFO = Path("/proc/meminfo")
BATTERY_EXPECTED = 80
UNKNOWN = "–"
STATE_RANK = {"bad": 0, "warn": 1, "ok": 2}
EARLYOOM_RE = re.compile(r'sending SIG(?:TERM|KILL) to process (\d+) uid \d+ "([^"]*)"')
KERNEL_OOM_RE = re.compile(r"Out of memory: Killed process (\d+) \(([^)]*)\)")


def run(*args, accept=(0,)):
    result = subprocess.run(args, capture_output=True, text=True, timeout=15)
    if result.returncode not in accept:
        raise RuntimeError(f"{args[0]} exited with {result.returncode}")
    return result.stdout


def check(value, detail="", state="ok", keys=()):
    """keys are what a notification is about; it repeats only when a new one appears."""
    return {"value": value, "detail": detail, "state": state, "keys": list(keys)}


def check_services():
    units, errors = [], []
    for scope in ((), ("--user",)):
        try:
            failed = json.loads(run("systemctl", *scope, "--failed", "--output=json"))
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as e:
            errors.append(e)
            continue
        units += [unit["unit"].removesuffix(".service") for unit in failed]
    if errors and not units:
        raise errors[0]
    if not units:
        return check("All running")
    return check(f"{len(units)} failed", ", ".join(units), "bad", units)


def check_crashes():
    output = run("coredumpctl", "list", "--json=short", "--since=-24h", accept=(0, 1)).strip()
    dumps = json.loads(output) if output.startswith("[") else []
    names = Counter(os.path.basename(d.get("exe") or "") or "unknown" for d in dumps)
    if not names:
        return check("None today")
    detail = ", ".join(f"{name} ×{count}" for name, count in names.most_common())
    return check(f"{len(dumps)} today", detail, "warn", names)


def used_ram():
    info = dict(line.split(":", 1) for line in MEMINFO.read_text().splitlines())
    total, available = (int(info[k].split()[0]) for k in ("MemTotal", "MemAvailable"))
    return round(100 * (total - available) / total)


def check_memory():
    log = run("journalctl", "--since=-24h", "-o", "cat", "-u", "earlyoom")
    # _TRANSPORT rather than -k, which would only read the current boot
    kernel = run("journalctl", "--since=-24h", "-o", "cat", "_TRANSPORT=kernel")
    killed = dict(EARLYOOM_RE.findall(log) + KERNEL_OOM_RE.findall(kernel))
    if not killed:
        return check(f"{used_ram()}% used")
    names = list(dict.fromkeys(killed.values()))
    count = len(killed)
    return check(f"{count} app{'' if count == 1 else 's'} closed", ", ".join(names), "warn", names)


def check_disk():
    usage = shutil.disk_usage("/")
    percent = math.ceil(100 * usage.used / (usage.used + usage.free))
    state = "bad" if percent >= 95 else "warn" if percent >= 85 else "ok"
    return check(f"{percent}% used", f"{usage.free / 1024 ** 3:.0f} GB free", state, [state])


def check_battery():
    if not BATTERY_LIMIT.exists():
        return None
    limit = int(BATTERY_LIMIT.read_text().strip())
    if limit == BATTERY_EXPECTED:
        return check(f"{limit}% limit")
    return check(f"{limit}% limit", f"Expected {BATTERY_EXPECTED}%", "warn", [str(limit)])


def check_kernel():
    release = os.uname().release
    if (MODULES / release / "vmlinuz").exists():
        return check("Up to date")
    return check("Restart needed", f"Running {release}", "warn", [release])


CHECKS = (("services", "Services", check_services), ("crashes", "Crashes", check_crashes),
          ("memory", "Memory", check_memory), ("disk", "Disk", check_disk),
          ("battery", "Battery", check_battery), ("kernel", "Kernel", check_kernel))


def collect():
    checks = []
    for check_id, title, probe in CHECKS:
        try:
            found = probe()
        except Exception:
            found = check(UNKNOWN)
        if found:
            checks.append(dict(found, id=check_id, title=title))
    return sorted(checks, key=lambda c: STATE_RANK[c["state"]])


def send(item):
    try:
        return subprocess.run(["notify-send", "-a", "System Health", "-t", "8000",
                               f"{item['title']}: {item['value']}", item["detail"]], timeout=5).returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def notify_changes(checks, sent):
    for item in checks:
        if item["state"] == "ok":
            if item["value"] != UNKNOWN:
                sent.pop(item["id"], None)
            continue
        known = sent.get(item["id"], [])
        new = [key for key in item["keys"] if key not in known]
        if new and send(item):
            sent[item["id"]] = known + new


def read_cache():
    try:
        data = json.loads(CACHE.read_text(encoding="utf-8"))
        if (isinstance(data["checks"], list) and isinstance(data["sent"], dict)
                and isinstance(data["fetched"], (int, float))):
            return data
    except (OSError, ValueError, KeyError, TypeError):
        pass
    return {"checks": [], "sent": {}, "fetched": 0}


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


def result_for(checks, fetched=0):
    public = [{k: c[k] for k in ("id", "title", "value", "detail", "state")} for c in checks]
    return {"checks": public, "issues": sum(c["state"] != "ok" for c in public), "fetched": fetched}


def get(force=False, notify=False):
    with locked():
        cache = read_cache()
        if force or not 0 <= time.time() - cache["fetched"] < CACHE_TTL:
            fetched = int(time.time())
            cache.update(checks=collect(), fetched=fetched)
        if notify:
            notify_changes(cache["checks"], cache["sent"])
        write_cache(cache)
    return result_for(cache["checks"], cache["fetched"])


def main(argv):
    if argv[:1] != ["get"]:
        print("usage: health-status.py get [--force] [--notify]", file=sys.stderr)
        sys.exit(2)
    try:
        data = get("--force" in argv, "--notify" in argv)
    except Exception:
        data = result_for([])
    print(json.dumps(data))


if __name__ == "__main__":
    main(sys.argv[1:])
