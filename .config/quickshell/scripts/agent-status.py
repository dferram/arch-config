#!/usr/bin/env python3
"""List local agent sessions by executable identity, without exposing arguments."""
import json
import os
import re
import signal
import subprocess
import sys
import time
from pathlib import Path

AGENTS = {
    'codex': ('Codex', 'chatgpt.svg'), 'openai-codex': ('Codex', 'chatgpt.svg'),
    'claude': ('Claude Code', 'claude.svg'), 'claude-code': ('Claude Code', 'claude.svg'),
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
DECK_API = 'http://127.0.0.1:4777/api/state'
DECK_PANES_API = 'http://127.0.0.1:4777/api/panes/'
DECK_AGENT_ICONS = {
    'devin': 'devin-desktop.png', 'claude': 'claude.svg',
    'agy': 'antigravity.png', 'antigravity': 'antigravity.png',
    'opencode': 'opencode.png', 'gemini': 'gemini.svg',
    'shell': 'kitty.svg', 'terminal': 'kitty.svg',
}
DECK_PROC_RE = re.compile(r'(?:^|[/\\])deck(?:\.js)?(?:\s|$)|deck[/\\](?:server|tui)\.js')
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


def fetch_deck_state(timeout=0.5):
    """Fetch live pane state from the deck multiplexer, or None when offline."""
    try:
        import urllib.request
        with urllib.request.urlopen(DECK_API, timeout=timeout) as r:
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


def _has_deck_ancestor(pid, processes, deck_pids):
    seen = {pid}
    cur = processes[pid]['ppid']
    while cur in processes and cur not in seen:
        if cur in deck_pids:
            return True
        seen.add(cur)
        cur = processes[cur]['ppid']
    return False


def deck_pane_rows(state, now):
    """Convert deck panes into agent-status rows (richer than proc detection)."""
    rows = []
    for p in state.get('panes') or []:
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
        group_meta = p.get('groupMeta') or {}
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
            'group': p.get('group') or 'isolated',
            'groupLabel': group_meta.get('label', ''),
            'groupColor': group_meta.get('color', ''),
            'branch': p.get('branch') or '',
            'lastLine': (p.get('lastLine') or '').strip(),
            'queueLength': p.get('queueLength') or 0,
        })
    return rows


def focus_deck(_arg=''):
    """Focus the kitty window hosting deck; otherwise open a new tab."""
    try:
        raw = subprocess.check_output(['hyprctl', 'clients', '-j'], text=True, timeout=2)
        clients = json.loads(raw)
        best = None
        for c in clients:
            cls = (c.get('class') or c.get('initialClass') or '').lower()
            title = (c.get('title') or '').lower()
            if 'kitty' not in cls:
                continue
            if 'deck' in title or '/deck' in (c.get('initialTitle') or '').lower():
                if best is None or (c.get('focusHistoryID') or 0) > (best.get('focusHistoryID') or 0):
                    best = c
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


def close_deck_pane(pane_id):
    if not pane_id:
        return {'ok': False, 'error': 'Missing pane id'}
    try:
        import urllib.request
        req = urllib.request.Request(
            DECK_PANES_API + str(pane_id), method='DELETE')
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
        target = sys.argv[2] if len(sys.argv) > 2 else ''
        print(json.dumps(close_deck_pane(target)))
        return
    try:
        processes = read_processes()
        deck_state = fetch_deck_state()
        deck_pids = _deck_server_pids(processes) if deck_state else set()
        agents = summarize(processes, deck_pids)
        agents += browser_agent_tabs(processes)
        if deck_state:
            agents += deck_pane_rows(deck_state, time.time())
        order = {'Working': 0, 'Waiting': 1, 'Done': 2, 'Running': 2, 'Service': 3}
        agents.sort(key=lambda row: (order.get(row['state'], 1), row['name'], row['source'], row['cwd']))
        print(json.dumps({'available': bool(processes), 'agents': agents}))
    except OSError:
        print(json.dumps({'available': False, 'agents': []}))


if __name__ == '__main__':
    main()
