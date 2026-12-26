#!/usr/bin/env python3
"""List local agent sessions by executable identity, without exposing arguments."""
import json
import os
import re
import signal
import sqlite3
import subprocess
import sys
import time
from pathlib import Path

AGENTS = {
    'codex': ('Codex', 'chatgpt.svg'), 'openai-codex': ('Codex', 'chatgpt.svg'),
    'claude': ('Claude Code', 'claude.png'), 'claude-code': ('Claude Code', 'claude.png'),
    'agy': ('Antigravity', 'antigravity.png'), 'gemini': ('Gemini', 'gemini.svg'),
    'opencode': ('OpenCode', 'opencode.png'), 'aider': ('Aider', ''),
    'devin': ('Devin', ''), 'devin-cli': ('Devin', ''),
    'copilot': ('Copilot', 'copilot.svg'), 'cursor-agent': ('Cursor', ''),
}
INTERPRETERS = {'node', 'nodejs', 'bun', 'deno', 'python', 'python3'}
PACKAGES = (
    ('@anthropic-ai/claude-code/', 'claude'), ('@openai/codex/', 'openai-codex'),
    ('@google/gemini-cli/', 'gemini'), ('@github/copilot/', 'copilot'),
    ('opencode-ai/', 'opencode'), ('aider/', 'aider'), ('devin-cli/', 'devin'),
)
# Browser-based agents run remotely: detect their open tabs from Chromium-family
# session files instead of processes. domain -> (name, icon)
BROWSER_AGENTS = {
    'muse.ai': ('Muse', 'muse.png'),
    'meta.ai': ('Meta AI', 'meta-ai.svg'),
}
BROWSER_EXES = {'chromium', 'chrome', 'google-chrome', 'brave', 'brave-browser',
                'vivaldi', 'vivaldi-bin', 'msedge', 'microsoft-edge', 'firefox', 'floorp', 'zen'}
SESSION_DIR_GLOBS = ('.config/*/Sessions', '.config/*/*/Sessions')
SESSION_FILE_MAX_AGE = 86400  # Ignore session saves older than a day.
# deck (agent multiplexer) exposes pane state on its local HTTP API.
# Each deck instance binds the next free port starting at 4777 — several
# decks can run at once, so discovery must walk every deck process' sockets.
DECK_API_PORT_START = 4777
DECK_API_PORT_END = 4783
# deck's allocator is findFreePort(4777+1, +20) — instances can bind up to 4797;
# ports beyond the probe range are only reached via fd scan / close validation.
DECK_API_PORT_MAX = 4797
DECK_API = f'http://127.0.0.1:{DECK_API_PORT_START}/api/state'
DECK_AGENT_ICONS = {
    'devin': 'devin-desktop.png', 'claude': 'claude.png',
    'agy': 'antigravity.png', 'antigravity': 'antigravity.png',
    'opencode': 'opencode.png', 'gemini': 'gemini.svg',
    'shell': 'kitty.svg', 'terminal': 'kitty.svg',
}
DECK_PROC_RE = re.compile(r'(?:^|[/\\])deck(?:\.js)?(?:\s|$)|deck[/\\](?:server|tui)\.js')
# deck's own `subagents` field is cumulative scrollback regex scrapes (stale
# fragments, never pruned) — real running counts come from devin's sessions.db:
# subagent_heads rows without a matching "agent_id=<id> completed" message.
DEVIN_DB = Path.home() / '.local/share/devin/cli/sessions.db'
DEVIN_LOG_DIR = Path.home() / '.local/share/devin/cli/logs'
RESUMED_RE = re.compile(r'Resuming selected session: ([\w-]+)')
AGENT_DONE_RE = re.compile(r'agent_id=([0-9a-f]{8,}) completed')
AGENT_META_RE = re.compile(r'"subagent/agent_id"\s*:\s*"([0-9a-f]+)"')
TCID_RE = re.compile(r'"tool_call_id"\s*:\s*"([^"]+)"')
ASCII_RUN = re.compile(rb'[\x20-\x7e]{4,}')
UTF16_RUN = re.compile(rb'(?:[\x20-\x7e]\x00){4,}')
URL_RE = re.compile(r'https?://([A-Za-z0-9.-]+)([A-Za-z0-9._~/-]*)')


def identity(args, exe=''):
    if not args:
        return None
    base = Path(args[0].split(' ', 1)[0]).name.lower()
    # Shell commands, prompts, and helper subprocesses are not agent identities.
    if any(arg in ('--help', '--version', 'completion', 'completions',
                   '--sandbox-policy-cwd') for arg in args[1:]):
        return None
    if base in AGENTS:
        return AGENTS[base]
    if base in INTERPRETERS or re.fullmatch(r'python3\.\d+', base):
        # Only a script entrypoint may identify an interpreted CLI; never -c/-e code.
        if len(args) < 2 or args[1].startswith('-'):
            return None
        script = args[1].lower()
        script_base = Path(script).name
        if script_base in AGENTS:
            return AGENTS[script_base]
        for package, key in PACKAGES:
            if package in script:
                return AGENTS[key]
    path = (exe or args[0]).lower()
    # IDE backends stay alive while idle: report them explicitly as services.
    if base.startswith('language_server'):
        if 'antigravity' in path:
            return ('Antigravity', 'antigravity.png')
        if 'windsurf' in path or 'devin' in path:
            return ('Devin', '') if 'devin' in path else ('Windsurf', '')
    if base == 'copilot-language-server':
        return AGENTS['copilot']
    return None


def _format_uptime(secs):
    secs = max(0, int(secs))
    if secs < 60:
        return f"{secs}s"
    if secs < 3600:
        return f"{secs // 60}m"
    if secs < 86400:
        return f"{secs // 3600}h {(secs % 3600) // 60}m"
    return f"{secs // 86400}d"


def _read_mem_mb(entry):
    try:
        for line in (entry / 'status').read_text().splitlines():
            if line.startswith('VmRSS:'):
                kb = int(line.split()[1])
                return round(kb / 1024.0, 1)
    except Exception:
        pass
    return 0.0


def read_processes(proc_root=Path('/proc')):
    processes = {}
    now = time.time()
    home = str(Path.home())
    for entry in proc_root.iterdir():
        if not entry.name.isdigit():
            continue
        try:
            st = entry.stat()
            if st.st_uid != os.getuid():
                continue
            fields = (entry / 'stat').read_text().rsplit(')', 1)[1].split()
            if fields[0] == 'Z':
                continue
            args = (entry / 'cmdline').read_bytes().decode(errors='replace').rstrip('\0').split('\0')
            if not args or not args[0]:
                continue
            try:
                exe = os.readlink(entry / 'exe')
            except OSError:
                exe = args[0].split(' ', 1)[0]
            cwd = ''
            try:
                raw_cwd = os.readlink(entry / 'cwd')
                cwd = '~' + raw_cwd[len(home):] if raw_cwd == home or raw_cwd.startswith(home + '/') else raw_cwd
            except OSError:
                pass
            processes[int(entry.name)] = {
                'ppid': int(fields[1]), 'tty': int(fields[4]),
                'args': args, 'exe': exe, 'agent': identity(args, exe),
                'cwd': cwd,
                'uptimeSecs': max(0, int(now - st.st_mtime)),
                'memMb': _read_mem_mb(entry),
                'jiffies': int(fields[11]) + int(fields[12]),
                'startJiffies': int(fields[19]),
            }
        except (OSError, ValueError, IndexError):
            continue
    return processes


def _browser_running(processes):
    has_proc = any(Path(p['exe']).name.lower() in BROWSER_EXES for p in processes.values())
    if not has_proc:
        return False
    # Require at least one mapped browser window in Hyprland so background helpers
    # or closed-browser sessions don't keep showing stale browser agents.
    try:
        raw = subprocess.check_output(['hyprctl', 'clients', '-j'], text=True, timeout=1.5)
        clients = json.loads(raw)
        for c in clients:
            if c.get('mapped') is False or c.get('hidden') is True:
                continue
            cls = (c.get('class') or c.get('initialClass') or '').lower()
            if any(b in cls for b in BROWSER_EXES):
                return True
        return False
    except Exception:
        return has_proc


def _strings_in(data):
    for m in ASCII_RUN.finditer(data):
        yield m.group().decode('ascii', 'replace')
    for m in UTF16_RUN.finditer(data):
        yield m.group().decode('utf-16-le', 'replace')


def browser_agent_tabs(processes):
    """Detect currently open browser-based agent windows/tabs from Hyprland."""
    if not _browser_running(processes):
        return []
    try:
        raw = subprocess.check_output(['hyprctl', 'clients', '-j'], text=True, timeout=1.5)
        clients = json.loads(raw)
    except Exception:
        return []

    found = {}
    for c in clients:
        if c.get('mapped') is False or c.get('hidden') is True:
            continue
        cls = (c.get('class') or c.get('initialClass') or '').lower()
        if not any(b in cls for b in BROWSER_EXES):
            continue
        title = (c.get('title') or '').lower()
        if not title:
            continue

        if 'muse.ai' in title or 'agent.meta.ai' in title or re.search(r'(?:^|[^a-z0-9])muse(?:$|[^a-z0-9])', title):
            entry = found.setdefault('Muse', {'name': 'Muse', 'icon': 'muse.png', 'count': 0, 'browser': cls})
            entry['count'] += 1
        elif 'meta ai' in title or 'meta.ai' in title:
            entry = found.setdefault('Meta AI', {'name': 'Meta AI', 'icon': 'meta-ai.svg', 'count': 0, 'browser': cls})
            entry['count'] += 1

    rows = []
    for name, info in sorted(found.items()):
        rows.append({
            'name': name, 'icon': info['icon'], 'source': 'Browser',
            'state': 'Running', 'count': info['count'], 'pid': None, 'pids': [],
            'cwd': '', 'project': '', 'uptime': '', 'memMb': 0.0,
            'browser': info['browser'],
        })
    return rows


def focus_browser(cls_substr=''):
    try:
        raw = subprocess.check_output(['hyprctl', 'clients', '-j'], text=True, timeout=2)
        clients = json.loads(raw)
    except Exception as e:
        return {'ok': False, 'error': str(e)}
    needle = (cls_substr or '').lower()

    def _cls_match(c):
        for field in ('class', 'initialClass'):
            v = (c.get(field) or '').lower()
            if v and (needle in v or v in needle):
                return True
        return False

    matches = [c for c in clients if _cls_match(c)]
    if not matches:
        return {'ok': False, 'error': 'No browser window found'}
    # Most recently focused matching window wins.
    best = max(matches, key=lambda c: c.get('focusHistoryID') or 0)
    addr = best.get('address')
    if not addr:
        return {'ok': False, 'error': 'No window address'}
    subprocess.run(['hyprctl', 'dispatch', f'hl.dsp.focus({{ window = "address:{addr}" }})'],
                   capture_output=True, text=True, timeout=2)
    return {'ok': True, 'address': addr}


def get_agy_status():
    import time
    state_dir = Path('/tmp/agy_state')
    if not state_dir.exists():
        return None
    latest_state = None
    latest_time = 0
    for f in state_dir.glob('*.json'):
        try:
            data = json.loads(f.read_text())
            if data['timestamp'] > latest_time:
                latest_time = data['timestamp']
                latest_state = data['state']
        except Exception:
            continue
    if latest_time < time.time() - 86400:
        return None
    return latest_state


def ancestors(pid, processes):
    seen = {pid}
    parent = processes[pid]['ppid']
    while parent in processes and parent not in seen:
        seen.add(parent)
        yield processes[parent]
        parent = processes[parent]['ppid']


CPU_STATE_PATH = Path('/tmp') / f'agent-status-cpu-{os.getuid()}.json'
# jiffies/s across the session subtree above which a session counts as working.
# Idle TUI redraws measure ~0.8-1.5; an actively working session is typically 3+.
CPU_WORKING_RATE = 2.5


def _load_cpu_state():
    try:
        return json.loads(CPU_STATE_PATH.read_text())
    except Exception:
        return {}


def _save_cpu_state(state):
    try:
        CPU_STATE_PATH.write_text(json.dumps(state))
    except Exception:
        pass


def _subtree_jiffies(pid, children_map, processes):
    total = 0
    stack = [pid]
    seen = set()
    while stack:
        p = stack.pop()
        if p in seen:
            continue
        seen.add(p)
        proc = processes.get(p)
        if proc is None:
            continue
        total += proc['jiffies']
        stack.extend(children_map.get(p, []))
    return total


def summarize(processes, deck_pids=None):
    agy_status = get_agy_status()
    now = time.time()
    cpu_prev = _load_cpu_state()
    cpu_next = {}
    children_map = {}
    for c_pid, c_proc in processes.items():
        children_map.setdefault(c_proc['ppid'], []).append(c_pid)

    rows = []
    for pid, process in processes.items():
        agent = process['agent']
        if not agent:
            continue
        if deck_pids and _has_deck_ancestor(pid, processes, deck_pids):
            continue  # deck panes are reported from the API instead.
        parents = list(ancestors(pid, processes))
        if any(parent['agent'] == agent for parent in parents):
            continue  # Node launcher + native child count as a single session.
        chain = [process] + parents
        editor = any(re.search(r'(?:/|^)(?:code|code-insiders|codium|cursor|antigravity|windsurf|devin-desktop)(?:/|$)', p['exe'].lower())
                     or any(part in p['exe'].lower() for part in ('/.vscode/', '/.vscode-insiders/', '/extensions/'))
                     or '--app=/opt/devin-desktop/' in p['args'][0]
                     for p in chain)
        service = (not process['tty']) and (
            editor or 'app-server' in process['args'][1:]
            or Path(process['exe']).name.startswith(('language_server', 'copilot-language-server')))
        source = ('Editor terminal' if editor else 'Terminal') if process['tty'] else ('Editor' if editor else 'Background')

        if source == 'Background':
            continue

        name, icon = agent
        # A session is "working" when it spawned a real work subprocess —
        # a descendant that is not the same agent identity (helper children
        # like devin's own `devin` subprocess don't count; their children do).
        stack = list(children_map.get(pid, []))
        seen = set()
        has_active_child = False
        while stack:
            child = stack.pop()
            if child in seen:
                continue
            seen.add(child)
            cproc = processes.get(child)
            if cproc is None:
                continue
            if cproc['agent'] == agent:
                stack.extend(children_map.get(child, []))
                continue
            has_active_child = True
            break
        # In-process work (API streaming, thinking, rendering) spawns no child,
        # so also measure CPU burn of the whole subtree since the last poll.
        jkey = f"{pid}:{process['startJiffies']}"
        total_jiff = _subtree_jiffies(pid, children_map, processes)
        cpu_next[jkey] = [total_jiff, now]
        cpu_rate = 0.0
        prev = cpu_prev.get(jkey)
        if prev and prev[0] <= total_jiff and now > prev[1]:
            cpu_rate = (total_jiff - prev[0]) / (now - prev[1])
        if service:
            state = 'Service'
        elif name == 'Antigravity':
            if agy_status == 'running':
                state = 'Working'
            elif agy_status == 'idle':
                state = 'Waiting'
            else:
                state = 'Running'
        elif name in ('Claude Code', 'Codex', 'Gemini', 'OpenCode', 'Devin',
                      'Copilot', 'Aider', 'Cursor', 'Windsurf'):
            state = 'Working' if (has_active_child or cpu_rate >= CPU_WORKING_RATE) else 'Waiting'
        else:
            state = 'Running'

        cwd = process.get('cwd', '')
        project = Path(cwd.rstrip('/')).name if cwd and cwd not in ('/', '~') else ''

        rows.append({
            'name': name,
            'icon': icon,
            'source': source,
            'state': state,
            'count': 1,
            'pid': pid,
            'pids': [pid],
            'cwd': cwd,
            'project': project,
            'uptime': _format_uptime(process.get('uptimeSecs', 0)),
            'memMb': round(process.get('memMb', 0.0), 1),
        })

    _save_cpu_state(cpu_next)
    order = {'Working': 0, 'Waiting': 1, 'Running': 1, 'Service': 2}
    return sorted(rows, key=lambda row: (order.get(row['state'], 1), row['name'], row['source'], row['cwd']))


def focus_pid(pid_str):
    if not str(pid_str).isdigit():
        return {'ok': False, 'error': 'Invalid PID'}
    target_pid = int(pid_str)
    processes = read_processes()
    if target_pid not in processes:
        return {'ok': False, 'error': f'Process {target_pid} not found'}

    # Build ancestor chain from target_pid up to init
    chain = [target_pid]
    cur = target_pid
    seen = {cur}
    while cur in processes:
        ppid = processes[cur]['ppid']
        if ppid in seen or ppid <= 1:
            break
        seen.add(ppid)
        chain.append(ppid)
        cur = ppid

    try:
        raw = subprocess.check_output(['hyprctl', 'clients', '-j'], text=True, timeout=2)
        clients = json.loads(raw)
    except Exception as e:
        return {'ok': False, 'error': str(e)}

    client_by_pid = {c.get('pid'): c for c in clients if c.get('pid')}
    for p in chain:
        if p in client_by_pid:
            addr = client_by_pid[p].get('address')
            if addr:
                subprocess.run(['hyprctl', 'dispatch', f'hl.dsp.focus({{ window = "address:{addr}" }})'],
                               capture_output=True, text=True, timeout=2)
                return {'ok': True, 'address': addr}

    return {'ok': False, 'error': 'No matching window found'}


def fetch_deck_state(url=DECK_API, timeout=0.5):
    """Fetch live pane state from the deck multiplexer, or None when offline."""
    try:
        import urllib.request
        with urllib.request.urlopen(url, timeout=timeout) as r:
            data = json.loads(r.read().decode('utf-8', 'replace'))
        return data if data.get('ok') else None
    except Exception:
        return None


def _deck_server_pids(processes):
    """PIDs of deck's server/TUI processes — their PTY children are panes."""
    pids = set()
    for pid, proc in processes.items():
        if DECK_PROC_RE.search(' '.join(proc['args'])):
            pids.add(pid)
    return pids


def _listen_port_by_inode():
    """socket inode -> TCP port for all LISTEN sockets."""
    ports = {}
    for table in ('/proc/net/tcp', '/proc/net/tcp6'):
        try:
            lines = Path(table).read_text().splitlines()[1:]
        except OSError:
            continue
        for line in lines:
            p = line.split()
            if len(p) > 9 and p[3] == '0A':
                ports[p[9]] = int(p[1].rsplit(':', 1)[1], 16)
    return ports


def _pid_listen_ports(pid, port_by_inode):
    """TCP ports a process has bound in LISTEN state."""
    out = set()
    try:
        fds = (Path('/proc') / str(pid) / 'fd').iterdir()
        for fd in fds:
            try:
                link = os.readlink(fd)
            except OSError:
                continue
            if link.startswith('socket:['):
                port = port_by_inode.get(link[8:-1])
                if port:
                    out.add(port)
    except OSError:
        pass
    return out


def _deck_api_ports(deck_pids):
    """Map deck API port -> owning deck pid, probing every deck process."""
    port_by_inode = _listen_port_by_inode()
    ports = {}
    for dpid in deck_pids:
        for port in _pid_listen_ports(dpid, port_by_inode):
            if DECK_API_PORT_START <= port <= DECK_API_PORT_MAX:
                ports[port] = dpid
    return ports


def _has_deck_ancestor(pid, processes, deck_pids):
    seen = {pid}
    cur = processes[pid]['ppid']
    while cur in processes and cur not in seen:
        if cur in deck_pids:
            return True
        seen.add(cur)
        cur = processes[cur]['ppid']
    return False


def deck_pane_rows(state, now, running_subs=None):
    """Convert deck panes into agent-status rows (richer than proc detection)."""
    running_subs = running_subs or {}
    port = state.get('_port') or DECK_API_PORT_START
    rows = []
    for p in state.get('panes') or []:
        if not isinstance(p, dict):
            continue
        agent = (p.get('agent') or 'shell').lower()
        raw_status = (p.get('status') or '').lower()
        if p.get('done') or raw_status == 'done':
            state_str = 'Done'
        elif raw_status == 'stopped':
            state_str = 'Stopped'
        elif raw_status in ('waiting', 'ready', 'idle'):
            state_str = 'Waiting'
        else:
            state_str = 'Working'
        cwd = (p.get('cwd') or '').rstrip('/')
        created = p.get('createdAt') or 0
        group_meta = p.get('groupMeta')
        group_meta = group_meta if isinstance(group_meta, dict) else {}
        usage = p.get('usage')
        usage = usage if isinstance(usage, dict) else {}
        bg_jobs = p.get('bgJobs')
        bg_jobs = bg_jobs if isinstance(bg_jobs, list) else []
        rows.append({
            'name': p.get('role') or f"pane {p.get('num')}",
            'icon': DECK_AGENT_ICONS.get(agent, ''),
            'source': 'Deck',
            'state': state_str,
            'count': 1,
            'pid': None,
            'pids': [],
            'cwd': cwd,
            'project': Path(cwd).name if cwd else '',
            'uptime': _format_uptime(now - created / 1000.0) if created else '',
            'memMb': 0.0,
            'deck': True,
            'paneId': p.get('id'),
            'deckAgent': agent,
            'deckPort': port,
            'runningSubs': (running_subs.get((port, p.get('id'))) or {}).get('running', 0),
            'subagentCount': (running_subs.get((port, p.get('id'))) or {}).get('count', 0),
            'subagentList': (running_subs.get((port, p.get('id'))) or {}).get('list', []),
            'group': p.get('group') or 'isolated',
            'groupLabel': group_meta.get('label', ''),
            'groupColor': group_meta.get('color', ''),
            'branch': p.get('branch') or '',
            'lastLine': (p.get('lastLine') or '').strip(),
            'queueLength': p.get('queueLength') or 0,
            'paneNum': p.get('num') or 0,
            'paneRole': p.get('role') or '',
            'attention': bool(p.get('attention')),
            'remoteControl': bool(p.get('remoteControl')),
            'tokensIn': usage.get('in') or 0,
            'tokensOut': usage.get('out') or 0,
            'turns': usage.get('turns') or 0,
            'bgJobs': bg_jobs,
            'outputBytes': p.get('outputBytes') or 0,
        })
    return rows


def _resumed_session(pid):
    """Session id a `devin --resume` process logged, or '' (last one wins)."""
    try:
        logs = sorted(DEVIN_LOG_DIR.glob(f'devin_*_{pid}.log'), key=lambda f: f.stat().st_mtime)
        found = RESUMED_RE.findall(logs[-1].read_text(errors='replace')) if logs else []
    except OSError:
        return ''
    return found[-1] if found else ''


def _proc_sessions(devin_procs, sessions, taken):
    """('pid', pid) -> session id for devin processes running outside deck.

    A resumed session is named in the process log. A fresh one is the session
    in the same directory created right after the process started; failing
    that, the one with activity since the process started."""
    by_id = {sid: (cwd, created, active) for sid, cwd, created, active in sessions}
    out = {}
    for pid, cwd, started in devin_procs:
        sid = _resumed_session(pid)
        if sid in by_id and sid not in taken:
            out[('pid', pid)] = sid
            taken.add(sid)
    for pid, cwd, started in devin_procs:
        if ('pid', pid) in out:
            continue
        same_dir = [(sid, c, a) for sid, (d, c, a) in by_id.items() if d == cwd and sid not in taken]
        fresh = [(abs(c - started), sid) for sid, c, a in same_dir if abs(c - started) <= 600]
        active = [(-a, sid) for sid, c, a in same_dir if a >= started]
        pick = min(fresh or active, default=None)
        if pick:
            out[('pid', pid)] = pick[1]
            taken.add(pick[1])
    return out


def _devin_subagent_data(deck_states, devin_procs=()):
    """key -> {count, running, list} — real subagents per devin session.

    Keys are (port, pane_id) for deck panes and ('pid', pid) for the
    `devin_procs` (pid, absolute cwd, start time) running outside deck.

    deck's own `subagents` field is cumulative scrollback regex scrapes (stale
    fragments, never pruned). The real list — matching devin's own "Subagents N"
    tab — is `subagent_heads` in sessions.db. An agent is "running" while its
    agent_id lacks an `agent_id=<id> completed` message in message_nodes.
    Titles/profiles come from the spawning run_subagent call: agent_id ->
    tool_call_id (tool-result metadata) -> tool_call_state.tool_call_json."""
    devin_panes = []
    for st in deck_states:
        for p in st.get('panes') or []:
            if isinstance(p, dict) and (p.get('agent') or '').lower() == 'devin':
                devin_panes.append((st.get('_port'), p))
    if not devin_panes and not devin_procs:
        return {}
    try:
        con = sqlite3.connect(f'file:{DEVIN_DB}?mode=ro', uri=True, timeout=1)
    except sqlite3.Error:
        return {}
    try:
        proc_rows = con.execute(
            "select id, working_directory, created_at, last_activity_at from sessions where hidden=0").fetchall()
        sessions = [r[:3] for r in proc_rows]
        heads = con.execute(
            'select session_id, agent_id, updated_at from subagent_heads').fetchall()
        if not sessions or not heads:
            return {}
        by_cwd = {}
        for sid, cwd, created in sessions:
            by_cwd.setdefault(cwd or '', []).append((created or 0, sid))
        # Assign each session to at most one pane (closest createdAt wins).
        # A pane with a single same-cwd candidate accepts it at any delta (it
        # may be a resumed `devin -c` session); ambiguous panes need <= 1 h.
        match_pool = []
        for port, p in devin_panes:
            cands = by_cwd.get((p.get('cwd') or '').rstrip('/') or '')
            if not cands:
                continue
            pane_s = (p.get('createdAt') or 0) / 1000.0
            ambiguous = len(cands) > 1
            for created, sid in cands:
                match_pool.append((abs(created - pane_s), ambiguous, port, p.get('id'), sid))
        match_pool.sort()
        used_sessions = set()
        pane_session = {}
        for delta, ambiguous, port, pane_id, sid in match_pool:
            if sid in used_sessions or (port, pane_id) in pane_session:
                continue
            if ambiguous and delta > 3600:
                continue
            used_sessions.add(sid)
            pane_session[(port, pane_id)] = sid
        proc_session = _proc_sessions(devin_procs, proc_rows, used_sessions)
        pane_session.update(proc_session)
        # A subagent that never finished and was last touched before its devin
        # process started died with the previous process; devin drops it too.
        proc_started = {pid: started for pid, cwd, started in devin_procs}
        orphan_before = {sid: proc_started[key[1]] for key, sid in proc_session.items()}
        sids = set(pane_session.values())
        if not sids:
            return {}
        heads = [h for h in heads if h[0] in sids]
        ph = ','.join('?' * len(sids))
        done_ids = set()
        aid_tcid = {}
        aid_tcid_any = {}
        for (msg,) in con.execute(
                f"select chat_message from message_nodes "
                f"where session_id in ({ph}) and chat_message like '%agent_id=%'",
                tuple(sids)):
            done_ids.update(AGENT_DONE_RE.findall(msg))
            m = AGENT_META_RE.search(msg)
            t = TCID_RE.search(msg)
            if m and t:
                # Prefer the run_subagent result (carries the call's title);
                # read_subagent results also carry agent_id but no title.
                if 'subagent started' in msg or 'completed successfully' in msg or 'failed to start' in msg:
                    aid_tcid.setdefault(m.group(1), t.group(1))
                else:
                    aid_tcid_any.setdefault(m.group(1), t.group(1))
        for aid, tcid in aid_tcid_any.items():
            aid_tcid.setdefault(aid, tcid)
        titles = {}
        if aid_tcid:
            tcid_aid = {}
            for aid, tcid in aid_tcid.items():
                tcid_aid.setdefault(tcid, aid)
            tcids = list(tcid_aid)
            ph2 = ','.join('?' * len(tcids))
            for tcid, cj in con.execute(
                    f"select tool_call_id, tool_call_json from tool_call_state "
                    f"where tool_call_id in ({ph2})", tcids):
                if not cj:
                    continue
                try:
                    raw = json.loads(cj).get('rawInput') or {}
                except (ValueError, TypeError, AttributeError):
                    continue
                titles[tcid_aid[tcid]] = (raw.get('title') or '', raw.get('profile') or '')
        by_session = {}
        for sid, aid, updated in heads:
            updated = updated if isinstance(updated, (int, float)) else 0
            if aid not in done_ids and updated < orphan_before.get(sid, 0):
                continue
            ent = by_session.setdefault(sid, [])
            tcid = aid_tcid.get(aid)
            title, profile = titles.get(aid, ('', ''))
            ent.append({
                't': title or f'subagent {aid}',
                'p': profile,
                'run': aid not in done_ids,
                'u': updated,
            })
        for ent in by_session.values():
            ent.sort(key=lambda e: (not e['run'], -e['u']))
        out = {}
        for key, sid in pane_session.items():
            ent = by_session.get(sid, [])
            out[key] = {
                'count': len(ent),
                'running': sum(1 for e in ent if e['run']),
                'list': [{'t': e['t'], 'p': e['p'], 'run': e['run']} for e in ent],
            }
        return out
    except Exception:
        return {}
    finally:
        con.close()


def _kitty_pid_for_deck_port(port):
    """PID of the kitty window owner that hosts the deck serving `port`."""
    try:
        processes = read_processes()
        port_map = _deck_api_ports(_deck_server_pids(processes))
        cur = port_map.get(int(port))
        seen = set()
        while cur in processes and cur not in seen:
            seen.add(cur)
            if Path(processes[cur]['exe']).name.startswith('kitty'):
                return cur
            cur = processes[cur]['ppid']
    except Exception:
        pass
    return None


def focus_deck(arg=''):
    """Focus the kitty window hosting deck; otherwise open a new tab.

    `arg` may be "pane-id" or "pane-id:port" — the port picks which deck
    instance's window to raise when several are running."""
    kitty_pid = None
    if ':' in (arg or ''):
        _, _, port = arg.rpartition(':')
        if port:
            kitty_pid = _kitty_pid_for_deck_port(port)
    try:
        raw = subprocess.check_output(['hyprctl', 'clients', '-j'], text=True, timeout=2)
        clients = json.loads(raw)
        best = None
        pid_best = None
        for c in clients:
            cls = (c.get('class') or c.get('initialClass') or '').lower()
            title = (c.get('title') or '').lower()
            if 'kitty' not in cls:
                continue
            if 'deck' in title or '/deck' in (c.get('initialTitle') or '').lower():
                if kitty_pid:
                    if c.get('pid') != kitty_pid:
                        continue
                    if pid_best is None or (c.get('focusHistoryID') or 0) > (pid_best.get('focusHistoryID') or 0):
                        pid_best = c
                    continue
                if best is None or (c.get('focusHistoryID') or 0) > (best.get('focusHistoryID') or 0):
                    best = c
        if kitty_pid and pid_best:
            best = pid_best
        if best and best.get('address'):
            subprocess.run(['hyprctl', 'dispatch', f'hl.dsp.focus({{ window = "address:{best["address"]}" }})'],
                           capture_output=True, text=True, timeout=2)
            return {'ok': True, 'address': best['address']}
    except Exception:
        pass
    try:
        subprocess.Popen(['deck', 'open', '--tab'],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return {'ok': True, 'opened': True}
    except Exception as e:
        return {'ok': False, 'error': str(e)}


def close_deck_pane(pane_id, port=None):
    if not pane_id:
        return {'ok': False, 'error': 'Missing pane id'}
    try:
        port = int(port) if port else DECK_API_PORT_START
    except (TypeError, ValueError):
        return {'ok': False, 'error': 'Invalid port'}
    if not DECK_API_PORT_START <= port <= DECK_API_PORT_MAX:
        return {'ok': False, 'error': 'Port out of deck range'}
    try:
        import urllib.request
        from urllib.parse import quote
        req = urllib.request.Request(
            f'http://127.0.0.1:{port}/api/panes/' + quote(str(pane_id), safe=''), method='DELETE')
        with urllib.request.urlopen(req, timeout=1.5) as r:
            data = json.loads(r.read().decode('utf-8', 'replace'))
        return {'ok': bool(data.get('ok'))}
    except Exception as e:
        return {'ok': False, 'error': str(e)}


def kill_pid(pid_str):
    if not str(pid_str).isdigit():
        return {'ok': False, 'error': 'Invalid PID'}
    pid = int(pid_str)
    try:
        os.kill(pid, signal.SIGTERM)
    except ProcessLookupError:
        return {'ok': True}
    except PermissionError:
        return {'ok': False, 'error': f'Permission denied for PID {pid}'}
    for _ in range(10):
        time.sleep(0.1)
        try:
            os.kill(pid, 0)
        except ProcessLookupError:
            return {'ok': True}
    try:
        os.kill(pid, signal.SIGKILL)
    except ProcessLookupError:
        pass
    return {'ok': True}


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else 'status'
    if mode == 'focus':
        target = sys.argv[2] if len(sys.argv) > 2 else ''
        print(json.dumps(focus_pid(target)))
        return
    if mode == 'kill':
        target = sys.argv[2] if len(sys.argv) > 2 else ''
        print(json.dumps(kill_pid(target)))
        return
    if mode == 'focus-browser':
        target = sys.argv[2] if len(sys.argv) > 2 else ''
        print(json.dumps(focus_browser(target)))
        return
    if mode == 'focus-deck':
        print(json.dumps(focus_deck(sys.argv[2] if len(sys.argv) > 2 else '')))
        return
    if mode == 'close-deck-pane':
        # Accepts "pane-id" or "pane-id:port" (multiple deck servers share ids).
        target = sys.argv[2] if len(sys.argv) > 2 else ''
        pane_id, _, port = target.rpartition(':')
        if not pane_id:
            pane_id, port = target, ''
        print(json.dumps(close_deck_pane(pane_id, port or None)))
        return
    try:
        processes = read_processes()
        deck_pids = _deck_server_pids(processes)
        # Every deck instance binds its own API port (4777+); probe the whole
        # range so panes from secondary decks are not missed.
        port_map = _deck_api_ports(deck_pids)
        deck_states = []
        covered_deck_pids = set()
        for port in range(DECK_API_PORT_START, DECK_API_PORT_END):
            st = fetch_deck_state(f'http://127.0.0.1:{port}/api/state')
            if st:
                st['_port'] = port
                deck_states.append(st)
                owner = port_map.get(port)
                covered_deck_pids.update(deck_pids if owner is None else {owner})
        agents = summarize(processes, covered_deck_pids)
        agents += browser_agent_tabs(processes)
        now = time.time()
        devin_procs = []
        for row in agents:
            if row['name'] != 'Devin' or not row.get('pid'):
                continue
            try:
                devin_procs.append((row['pid'], os.readlink(f"/proc/{row['pid']}/cwd"),
                                    now - processes[row['pid']]['uptimeSecs']))
            except (OSError, KeyError):
                pass
        running_subs = _devin_subagent_data(deck_states, devin_procs)
        for row in agents:
            subs = running_subs.get(('pid', row.get('pid')))
            if subs:
                row.update(runningSubs=subs['running'], subagentCount=subs['count'], subagentList=subs['list'])
        for deck_state in deck_states:
            agents += deck_pane_rows(deck_state, now, running_subs)
        order = {'Working': 0, 'Waiting': 1, 'Done': 2, 'Running': 2, 'Service': 3}
        agents.sort(key=lambda row: (order.get(row['state'], 1), row['name'], row['source'], row['cwd']))
        print(json.dumps({'available': bool(processes), 'agents': agents}))
    except OSError:
        print(json.dumps({'available': False, 'agents': []}))


if __name__ == '__main__':
    main()
