#!/usr/bin/env python3
"""
dev-env-status.py
Fast local developer environment scanner for Quickshell desktop widgets:
  - ports: listening local dev TCP ports (ss -tlnpH) + running Docker containers
  - git:   local repositories status (branch, dirty counts, ahead/behind, last commit)
  - pull <path>: fast-forward one of those repositories and notify the result
"""

import sys
import os
import json
import fcntl
import re
import signal
import time
import subprocess
import tempfile
import threading
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from pathlib import Path

from git_repos import find_git_repos, git_output, repo_slug

FETCH_CACHE_PATH = Path("/tmp/quickshell-git-fetch-cache.json")
FETCH_INTERVAL_SECS = 300  # 5 minutes
_fetch_cache_lock = threading.Lock()

WELL_KNOWN_DEV_PORTS = {
    80, 443, 3000, 3001, 3306, 4000, 4173, 4200, 4321,
    5000, 5001, 5173, 5174, 5432, 5500, 6379, 8000, 8080,
    8081, 8443, 8888, 9000, 9090, 9222, 11434, 27017
}

IGNORED_PROCS = {
    "systemd-resolve", "NetworkManager", "cupsd", "avahi-daemon",
    "sshd", "dbus-daemon", "kdeconnectd", "spotify"
}

HTTP_HINT_PORTS = {80, 3000, 3001, 4000, 4173, 4200, 4321, 5000, 5001, 5050, 5173, 5174, 5500, 8000, 8080, 8081, 8888, 9000, 9090}

PORT_FALLBACK_LABELS = {
    80: ("HTTP", "web"),
    443: ("HTTPS", "web"),
    3306: ("MySQL", "mysql"),
    5050: ("pgAdmin", "pgadmin"),
    5173: ("Vite", "vite"),
    5432: ("PostgreSQL", "postgresql"),
    5760: ("ArduPilot SITL", "sitl"),
    5762: ("ArduPilot SITL", "sitl"),
    5763: ("ArduPilot SITL", "sitl"),
    6379: ("Redis", "redis"),
    8000: ("Backend API", "python"),
    8080: ("HTTP / Proxy", "web"),
    9000: ("Portainer / MinIO", "docker"),
    11434: ("Ollama", "ollama"),
    27017: ("MongoDB", "mongodb"),
}

IMAGE_SERVICE_MAP = (
    ("pgadmin", "pgAdmin", True, "pgadmin"),
    ("postgres", "PostgreSQL", False, "postgresql"),
    ("postgis", "PostGIS", False, "postgresql"),
    ("mysql", "MySQL", False, "mysql"),
    ("mariadb", "MariaDB", False, "mysql"),
    ("redis", "Redis", False, "redis"),
    ("mongo", "MongoDB", False, "mongodb"),
    ("nginx", "Nginx", True, "web"),
    ("caddy", "Caddy", True, "web"),
    ("traefik", "Traefik", True, "web"),
    ("minio", "MinIO", True, "docker"),
    ("grafana", "Grafana", True, "web"),
    ("prometheus", "Prometheus", True, "web"),
    ("portainer", "Portainer", True, "docker"),
    ("ollama", "Ollama", True, "ollama"),
    ("rabbitmq", "RabbitMQ", True, "docker"),
    ("node", "Node", True, "node"),
    ("python", "Python", True, "python"),
)


def _read_proc_info(pid):
    """Read cmdline, cwd basename, and display cwd for a given PID."""
    cmdline = ""
    cwd_name = ""
    cwd_full = ""
    try:
        raw = Path(f"/proc/{pid}/cmdline").read_bytes()
        cmdline = raw.replace(b"\x00", b" ").decode("utf-8", errors="replace").strip()
    except Exception:
        pass
    try:
        cwd = os.readlink(f"/proc/{pid}/cwd")
        home = str(Path.home())
        cwd_full = "~" + cwd[len(home):] if cwd == home or cwd.startswith(home + "/") else cwd
        base = os.path.basename(cwd.rstrip("/"))
        if base and cwd not in ("/", home):
            cwd_name = base
    except Exception:
        pass
    return cmdline, cwd_name, cwd_full


def _extract_proc_details(proc_col):
    """Extract PIDs, raw process name, cmdline, and cwd from ss process column."""
    pairs = re.findall(r'\("([^"]+)",pid=(\d+)', proc_col)
    if not pairs:
        return {
            "pid": None,
            "pids": [],
            "rawProcess": "",
            "cmdline": "",
            "cwd": "",
        }
    pids = []
    seen = set()
    for _, pid_s in pairs:
        pid_i = int(pid_s)
        if pid_i not in seen:
            seen.add(pid_i)
            pids.append(pid_i)

    cmdline = ""
    cwd_full = ""
    for _, pid_s in pairs:
        cl, _, cf = _read_proc_info(pid_s)
        if cl:
            cmdline = cl[:240]
            cwd_full = cf
            break

    return {
        "pid": pids[0] if pids else None,
        "pids": pids,
        "rawProcess": pairs[0][0],
        "cmdline": cmdline,
        "cwd": cwd_full,
    }


def _identify_process(proc_col, port):
    """Return (label, is_http_hint, icon_key) from ss process column and /proc/<pid>."""
    pairs = re.findall(r'\("([^"]+)",pid=(\d+)', proc_col)
    if not pairs:
        label, icon_key = PORT_FALLBACK_LABELS.get(port, ("service", "port"))
        return label, False, icon_key

    proc = pairs[0][0]
    cmdline = ""
    cwd_name = ""
    for _, pid in pairs:
        cl, cw, _ = _read_proc_info(pid)
        if cl:
            cmdline = cl
            cwd_name = cw
            break

    low_cl = cmdline.lower()
    low_proc = proc.lower()
    label = proc
    http_hint = False
    icon_key = "port"

    if "pgadmin" in low_cl or "pgadmin" in low_proc:
        label = "pgAdmin"
        http_hint = True
        icon_key = "pgadmin"
    elif any(k in low_proc for k in ("node", "bun", "deno")):
        http_hint = True
        if "vite" in low_cl:
            label = "Vite"
            icon_key = "vite"
        elif "next" in low_cl:
            label = "Next.js"
            icon_key = "node"
        elif "nuxt" in low_cl:
            label = "Nuxt"
            icon_key = "node"
        elif "astro" in low_cl:
            label = "Astro"
            icon_key = "node"
        elif "webpack" in low_cl or "react-scripts" in low_cl:
            label = "React"
            icon_key = "node"
        else:
            label = "Node"
            icon_key = "node"
    elif "python" in low_proc or low_proc in ("uvicorn", "gunicorn"):
        http_hint = True
        icon_key = "python"
        if "uvicorn" in low_cl or low_proc == "uvicorn":
            label = "Uvicorn"
        elif "gunicorn" in low_cl or low_proc == "gunicorn":
            label = "Gunicorn"
        elif "flask" in low_cl:
            label = "Flask"
        elif "manage.py" in low_cl or "django" in low_cl:
            label = "Django"
        elif "streamlit" in low_cl:
            label = "Streamlit"
        elif "jupyter" in low_cl:
            label = "Jupyter"
        elif "http.server" in low_cl:
            label = "Python HTTP"
        else:
            label = "Python"
    elif low_proc == "apm" or "ardupilot" in low_cl or "dronekit" in low_cl:
        label = "ArduPilot SITL"
        icon_key = "sitl"
    elif "docker" in low_proc:
        label = "Docker"
        icon_key = "docker"
    elif "postgres" in low_proc:
        label = "PostgreSQL"
        icon_key = "postgresql"
    elif "redis" in low_proc:
        label = "Redis"
        icon_key = "redis"
    elif "mongod" in low_proc:
        label = "MongoDB"
        icon_key = "mongodb"
    elif "ollama" in low_proc:
        label = "Ollama"
        http_hint = True
        icon_key = "ollama"
    elif "nginx" in low_proc:
        label = "Nginx"
        http_hint = True
        icon_key = "web"
    elif "caddy" in low_proc:
        label = "Caddy"
        http_hint = True
        icon_key = "web"

    if cwd_name and label != "ArduPilot SITL" and cwd_name.lower() not in label.lower():
        label = f"{label} · {cwd_name}"

    return label, http_hint, icon_key


def _identify_docker_port(name, image, container_port):
    """Return (label, is_http, icon_key) for a Docker-mapped host port."""
    low_img = image.lower()
    service = ""
    http_hint = container_port in (80, 443, 3000, 5000, 5050, 5173, 8000, 8080)
    icon_key = "docker"
    for key, friendly, is_http, key_icon in IMAGE_SERVICE_MAP:
        if key in low_img:
            service = friendly
            http_hint = http_hint or is_http
            icon_key = key_icon
            break
    if not service:
        service = image.split(":")[0]

    if service.lower() in name.lower():
        return f"{service} (docker)", http_hint, icon_key
    return f"{service} · {name}", http_hint, icon_key


def format_age_ts(epoch):
    if not epoch:
        return ""
    secs = max(0, int(time.time() - epoch))
    if secs < 60:
        return "now"
    if secs < 3600:
        return f"{secs // 60}m"
    if secs < 86400:
        return f"{secs // 3600}h"
    days = secs // 86400
    if days < 30:
        return f"{days}d"
    return f"{days // 30}mo"


def scan_ports():
    containers = []
    docker_running = False
    docker_port_map = {}
    try:
        dres = subprocess.run(
            ["docker", "ps", "--format", "{{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"],
            capture_output=True,
            text=True,
            timeout=1.5
        )
        if dres.returncode == 0:
            docker_running = True
            for line in dres.stdout.splitlines():
                segs = line.split("\t")
                if len(segs) >= 3:
                    name = segs[0]
                    image = segs[1].split("/")[-1]
                    status = segs[2]
                    ports_str = segs[3] if len(segs) > 3 else ""
                    c_icon = "docker"
                    low_img = image.lower()
                    for key, _, _, key_icon in IMAGE_SERVICE_MAP:
                        if key in low_img:
                            c_icon = key_icon
                            break
                    containers.append({
                        "name": name,
                        "image": image,
                        "status": status,
                        "ports": ports_str,
                        "icon": c_icon
                    })
                    for hp, cp in re.findall(r"(?:[\d.]+|\[::\]):(\d+)->(\d+)/tcp", ports_str):
                        hport = int(hp)
                        if hport not in docker_port_map:
                            lbl, is_h, ic = _identify_docker_port(name, image, int(cp))
                            docker_port_map[hport] = (lbl, is_h, ic, name, image)
    except Exception:
        pass

    ports_map = {}
    try:
        res = subprocess.run(["ss", "-tlnpH"], capture_output=True, text=True, timeout=2)
        for line in res.stdout.splitlines():
            parts = line.split()
            if len(parts) < 4:
                continue
            local_addr = parts[3]
            m_port = re.search(r":(\d+)$", local_addr)
            if not m_port:
                continue
            port = int(m_port.group(1))
            if port in (22, 53, 631):
                continue
            # Keep dev ports (< 10000 or well-known DB/Ollama/Mongo) and skip random high ephemeral ports
            if port not in WELL_KNOWN_DEV_PORTS and not (3000 <= port <= 9999):
                continue

            proc_col = " ".join(parts[5:]) if len(parts) > 5 else ""
            m_proc = re.search(r'\(\("([^"]+)"', proc_col)
            raw_proc = m_proc.group(1) if m_proc else ""
            if raw_proc in IGNORED_PROCS:
                continue

            is_docker = False
            container_name = ""
            container_image = ""
            if port in docker_port_map and (not raw_proc or "docker" in raw_proc.lower()):
                label, proc_http, icon_key, container_name, container_image = docker_port_map[port]
                is_docker = True
            else:
                label, proc_http, icon_key = _identify_process(proc_col, port)

            details = _extract_proc_details(proc_col)
            bind_addr = local_addr.rsplit(":", 1)[0].strip("[]")
            is_http = port in HTTP_HINT_PORTS or proc_http
            if port not in ports_map:
                ports_map[port] = {
                    "port": port,
                    "process": label,
                    "icon": icon_key,
                    "isHttp": bool(is_http),
                    "url": f"http://localhost:{port}" if is_http else f"localhost:{port}",
                    "bind": bind_addr,
                    "pid": details["pid"],
                    "pids": details["pids"],
                    "rawProcess": details["rawProcess"],
                    "cmdline": details["cmdline"],
                    "cwd": details["cwd"],
                    "isDocker": is_docker,
                    "containerName": container_name,
                    "containerImage": container_image,
                }
    except Exception:
        pass

    ports_list = [ports_map[k] for k in sorted(ports_map.keys())]

    return {
        "ports": ports_list,
        "containers": containers,
        "dockerRunning": docker_running
    }


@contextmanager
def repo_lock(path, flags=fcntl.LOCK_EX):
    """Keep fetches and pulls of one repo from overlapping, across processes."""
    fd = os.open(path, os.O_RDONLY)
    try:
        fcntl.flock(fd, flags)
        yield
    finally:
        os.close(fd)


def scan_git_repos(roots=None):
    repo_dirs = find_git_repos(roots)

    def _load_fetch_cache():
        try:
            if FETCH_CACHE_PATH.exists():
                return json.loads(FETCH_CACHE_PATH.read_text(encoding="utf-8"))
        except Exception:
            pass
        return {}

    def _save_fetch_cache(cache):
        try:
            FETCH_CACHE_PATH.write_text(json.dumps(cache), encoding="utf-8")
        except Exception:
            pass

    fetch_cache = _load_fetch_cache()
    now_ts = time.time()

    def maybe_fetch(rdir):
        key = str(rdir)
        with _fetch_cache_lock:
            last = fetch_cache.get(key, 0)
            if now_ts - last < FETCH_INTERVAL_SECS:
                return
            fetch_cache[key] = now_ts
        try:
            env = os.environ.copy()
            env["GIT_TERMINAL_PROMPT"] = "0"
            with repo_lock(key, fcntl.LOCK_EX | fcntl.LOCK_NB):
                subprocess.run(
                    ["git", "-C", key, "fetch", "--no-tags", "--quiet"],
                    capture_output=True,
                    text=True,
                    timeout=4.0,
                    env=env,
                )
        except Exception:
            pass

    def inspect_repo(rdir):
        try:
            maybe_fetch(rdir)
            st = subprocess.run(
                ["git", "-C", str(rdir), "status", "--porcelain=v1", "-b"],
                capture_output=True,
                text=True,
                timeout=1.5
            )
            if st.returncode != 0:
                return None
            lines = st.stdout.splitlines()
            branch = "main"
            ahead = 0
            behind = 0
            if lines and lines[0].startswith("## "):
                hdr = lines[0][3:]
                branch_part = hdr.split("...")[0].strip()
                if branch_part.startswith("No commits yet on "):
                    branch = branch_part.replace("No commits yet on ", "").strip()
                else:
                    branch = branch_part
                m_ah = re.search(r"ahead (\d+)", hdr)
                m_bh = re.search(r"behind (\d+)", hdr)
                if m_ah:
                    ahead = int(m_ah.group(1))
                if m_bh:
                    behind = int(m_bh.group(1))

            modified = 0
            untracked = 0
            for ln in lines[1:]:
                if ln.startswith("??"):
                    untracked += 1
                elif ln.strip():
                    modified += 1
            dirty = modified + untracked

            lg = subprocess.run(
                ["git", "-C", str(rdir), "log", "-1", "--format=%ct"],
                capture_output=True,
                text=True,
                timeout=1.0
            )
            ts = int(lg.stdout.strip()) if lg.returncode == 0 and lg.stdout.strip().isdigit() else 0

            slug = repo_slug(rdir)

            return {
                "name": rdir.name,
                "path": str(rdir),
                "web": f"https://github.com/{slug}" if slug else "",
                "branch": branch,
                "modified": modified,
                "untracked": untracked,
                "dirty": dirty,
                "ahead": ahead,
                "behind": behind,
                "ts": ts,
                "ago": format_age_ts(ts)
            }
        except Exception:
            return None

    repos = []
    with ThreadPoolExecutor(max_workers=6) as pool:
        for res in pool.map(inspect_repo, repo_dirs):
            if res is not None:
                repos.append(res)
    _save_fetch_cache(fetch_cache)
    dirty_repos = sum(1 for r in repos if r["dirty"] > 0)
    behind_repos = sum(1 for r in repos if r["behind"] > 0)
    ahead_repos = sum(1 for r in repos if r["ahead"] > 0)
    total_behind = sum(r["behind"] for r in repos)
    total_ahead = sum(r["ahead"] for r in repos)

    repos.sort(key=lambda r: (0 if (r["dirty"] > 0 or r["behind"] > 0) else 1, -r["ts"], r["name"].lower()))
    return {
        "repos": repos,
        "dirtyCount": dirty_repos,
        "behindCount": behind_repos,
        "aheadCount": ahead_repos,
        "totalBehind": total_behind,
        "totalAhead": total_ahead,
        "totalCount": len(repos)
    }


def notify(title, body):
    try:
        subprocess.run(["notify-send", "-a", "Git", "-t", "6000", title, body], capture_output=True, timeout=5)
    except (OSError, subprocess.SubprocessError):
        pass


def _pull_error(stderr):
    lines = [line.strip() for line in stderr.splitlines() if line.strip()]
    for line in lines:
        for prefix in ("fatal:", "error:"):
            if line.startswith(prefix):
                return line.removeprefix(prefix).strip()
    return lines[-1] if lines else "git pull failed"


def pull_repo(path):
    """Fast-forward a known repository and send one notification with the outcome."""
    known = {repo.resolve() for repo in find_git_repos()}
    if not path or Path(path).resolve() not in known:
        return {"ok": False, "error": "Not a known repository"}
    name = Path(path).name
    env = dict(os.environ, LC_ALL="C", GIT_TERMINAL_PROMPT="0", GIT_SSH_COMMAND="ssh -oBatchMode=yes")
    before = error = ""
    commits = 0
    try:
        # A file rather than a pipe: a leftover ssh child must not outlast the timeout.
        with repo_lock(path), tempfile.TemporaryFile("w+", errors="replace") as stderr:
            before = git_output(path, "rev-parse", "HEAD")
            res = subprocess.run(["git", "-C", path, "pull", "--ff-only", "--quiet"],
                                 stdout=subprocess.DEVNULL, stderr=stderr, timeout=60, env=env)
            if res.returncode != 0:
                stderr.seek(0)
                error = _pull_error(stderr.read())
    except subprocess.TimeoutExpired:
        error = "Timed out"
    except OSError as e:
        error = str(e)

    if error:
        notify(f"Could not pull {name}", error)
    else:
        count = git_output(path, "rev-list", "--count", f"{before}..HEAD" if before else "HEAD")
        commits = int(count) if count.isdigit() else 0
        body = f"{commits} new commit{'' if commits == 1 else 's'}" if commits else "Already up to date"
        notify(f"Pulled {name}", body)
    return {"ok": not error, "name": name, "commits": commits, "error": error}


def _kill_pid_graceful(pid):
    """Send SIGTERM, wait briefly, then SIGKILL if still alive."""
    try:
        os.kill(pid, signal.SIGTERM)
    except ProcessLookupError:
        return True
    for _ in range(10):
        time.sleep(0.1)
        try:
            os.kill(pid, 0)
        except ProcessLookupError:
            return True
    try:
        os.kill(pid, signal.SIGKILL)
    except ProcessLookupError:
        return True
    return True


def kill_port(port_str):
    """Terminate processes holding a given port, or stop its Docker container."""
    if not str(port_str).isdigit():
        return {"ok": False, "error": f"Invalid port: {port_str}"}
    port = int(port_str)
    if not (1 <= port <= 65535):
        return {"ok": False, "error": f"Port out of range: {port}"}

    pids = []
    seen = set()
    try:
        raw = subprocess.check_output(["ss", "-tulpnH"], text=True, stderr=subprocess.DEVNULL)
        for line in raw.splitlines():
            parts = line.split()
            if len(parts) < 4:
                continue
            local = parts[4] if parts[0].lower() in ("tcp", "udp") and len(parts) > 4 else parts[3]
            if local.rsplit(":", 1)[-1] == str(port):
                for _, pid_s in re.findall(r'"([^"]+)",pid=(\d+)', line):
                    pid = int(pid_s)
                    if pid not in seen:
                        seen.add(pid)
                        pids.append(pid)
    except Exception as e:
        return {"ok": False, "error": str(e)}

    killed = []
    stopped_containers = []
    errors = []

    for pid in pids:
        try:
            _kill_pid_graceful(pid)
            killed.append(pid)
        except PermissionError:
            errors.append(f"Permission denied for PID {pid}")
        except Exception as e:
            errors.append(str(e))

    # If nothing could be killed (e.g. root-owned docker-proxy), check Docker containers
    if not killed:
        try:
            dres = subprocess.run(
                ["docker", "ps", "--format", "{{.Names}}\t{{.Ports}}"],
                capture_output=True, text=True, timeout=2
            )
            if dres.returncode == 0:
                for line in dres.stdout.splitlines():
                    segs = line.split("\t")
                    if len(segs) >= 2:
                        cname, cports = segs[0], segs[1]
                        if re.search(rf"(?:[\d.]+|\[::\]):{port}->\d+/tcp", cports):
                            sres = subprocess.run(["docker", "stop", cname], capture_output=True, text=True, timeout=10)
                            if sres.returncode == 0:
                                stopped_containers.append(cname)
                            else:
                                errors.append(sres.stderr.strip() or f"Failed to stop {cname}")
        except Exception as e:
            errors.append(str(e))

    ok = bool(killed or stopped_containers)
    if not ok and not errors:
        errors.append(f"No active process found on port {port}")

    return {
        "ok": ok,
        "port": port,
        "killedPids": killed,
        "stoppedContainers": stopped_containers,
        "error": "; ".join(errors) if errors else "",
    }


def stop_container(name):
    """Stop a running Docker container by name."""
    if not name or not re.match(r"^[a-zA-Z0-9][a-zA-Z0-9_.-]*$", name):
        return {"ok": False, "error": "Invalid container name"}
    try:
        res = subprocess.run(["docker", "stop", name], capture_output=True, text=True, timeout=12)
        return {
            "ok": res.returncode == 0,
            "container": name,
            "error": res.stderr.strip() if res.returncode != 0 else "",
        }
    except Exception as e:
        return {"ok": False, "container": name, "error": str(e)}


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "ports"
    if mode == "git":
        print(json.dumps(scan_git_repos()))
    elif mode == "pull":
        target = sys.argv[2] if len(sys.argv) > 2 else ""
        print(json.dumps(pull_repo(target)))
    elif mode == "kill-port":
        target = sys.argv[2] if len(sys.argv) > 2 else ""
        print(json.dumps(kill_port(target)))
    elif mode == "stop-container":
        target = sys.argv[2] if len(sys.argv) > 2 else ""
        print(json.dumps(stop_container(target)))
    else:
        print(json.dumps(scan_ports()))


if __name__ == "__main__":
    main()
