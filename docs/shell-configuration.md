# Shell Configuration (bashrc) — Documentation

This file documents every alias, function, and configuration block present in `~/.bashrc`
as managed by this dotfiles repository. It is intended to serve as a permanent reference
for the user (and any future maintainer) to understand the terminal workflow without having
to read the raw script.

The baseline file is `~/.bashrc` (symlinked from `~/Personal/dotfiles/.bashrc`).

## 1. Global Bash Settings

| Setting | Purpose |
|---|---|
| `[[ $- != *i* ]] && return` | Returns early if the shell is not interactive. Prevents errors when the file is sourced non‑interactively. |
| `export SSH_AUTH_SOCK="${XDG_RUNTIME_DIR:-/run/user/$UID}/ssh-agent.socket"` | Exposes the systemd/user or manually started SSH agent socket so that `ssh`/`git` can find it automatically. |
| `[ -f ~/.local/share/blesh/ble.sh ] && source ~/.local/share/blesh/ble.sh` | Enables **ble.sh**, an interactive bash line‑editor enhancement (syntax highlighting, suggestions). |
| `export PATH="/home/ferram/.local/bin:$PATH"` (via "Added by Antigravity CLI installer") | Prepends `~/.local/bin` to `$PATH` so custom scripts take priority over system binaries. |

## 2. Command Aliases

All aliases are defined only if the corresponding binary is present (`command -v … &>/dev/null`),
unless noted otherwise. They are grouped by functional area.

### 2.1 Core Utilities (always active if binaries exist)

| Alias | Command | Description |
|---|---|---|
| `ls` | `eza --icons --group-directories-first` | Modern `ls` with icons and directory grouping. Falls back to `ls --color=auto` if `eza` is absent. |
| `ll` | `eza -la --icons --group-directories-first --git` | Long listing with icons, hidden files, and Git status. |
| `tree` | `eza --tree --icons --level=2` | Depth‑2 file tree with icons. |
| `grep` | `grep --color=auto` | Enables colored grep output. |
| `diff` | `diff --color=auto` | Colored diff output. |
| `ip` | `ip -color=auto` | Colored IP address output. |

### 2.2 Modern Replacements

| Alias | Command | Description |
|---|---|---|
| `cat` | `bat --paging=never` | Uses `bat` as a `cat` replacement with syntax highlighting; disables pager. |
| `top` / `htop` | `btop` | Replaces `top`/`htop` with the `btop` resource monitor. |

### 2.3 Directory Navigation

| Alias | Target | Description |
|---|---|---|
| `..` | `cd ..` | Go up one level. |
| `...` | `cd ../..` | Go up two levels. |
| `....` | `cd ../../..` | Go up three levels. |
| `.....` | `cd ../../../..` | Go up four levels. |
| `p` | `cd "$(fd -t d -d 1 . ~/Personal ~/Projects ~/Colgate-Palmolive 2>/dev/null | fzf --height 40% --reverse --prompt="Project > ")"` **[with condition]** | Fuzzy‑select a project directory and `cd` into it. |
| `mkcd` | `mkdir -p "$1" && cd "$1"` | Create directory and immediately enter it. |

### 2.4 File Operations & Viewing

| Alias | Command | Description |
|---|---|---|
| `v` | `${EDITOR:-nvim} "$@"` or `fzf + nvim` | Opens a file (or fzf‑selected file) in `nvim`. If no argument, presents an fzf preview with `bat`. |
| `vc` | `code "$@"` or `fzf + code` | Opens a file or fzf‑selected file in **Antigravity IDE** (`code`). Preview uses `bat`. |
| `rgf` | Complex function: `rg … | fzf … --preview 'bat …'` | Searches ripgrep results with fzf and opens the selected match at the exact line in `nvim`. |
| `extract` | `bsdtar -xf "$1"` | Extracts any archive (`bsdtar` handles many formats). |
| `clip` | `wl-copy` | Copies stdin to the Wayland clipboard. |
| `paste` | `wl-paste` | Pastes from the Wayland clipboard. |

### 2.5 Process Management

| Alias | Command | Description |
|---|---|---|
| `fkill` | `ps -f -u "$USER" | sed 1d | fzf -m … | awk '{print $2}' | xargs kill -${1:-9}` | Interactively select one or more processes (TAB multi‑select) and kill them. |
| `kp` | `killport` | (Alias for the `killport` script.) Kills a process listening on a given port. |
| `ld` | `lazydocker` | launches the `lazydocker` TUI for Docker management. |
| `lr` | `laptop-report` | Generates a system diagnostics report (see `laptop-report` script). |

### 2.6 Quick Access to Development Tools

| Alias | Command | Description |
|---|---|---|
| `d` | `dust` | Disk‑usage utility (modern `du` replacement). |

### 2.7 Web & Localhost

| Alias | Command | Description |
|---|---|---|
| `loc` | `chromium "http://localhost:$port" &>/dev/null &` | Opens `localhost` at a given port (default 3000). |
| `web` | Various: opens Chromium to a URL, a Google search, or `localhost`. | If no argument → open Chromium default. If argument looks like `http://` or `localhost` → open that. Otherwise → Google search. |

### 2.8 Colgate‑Palmolive / Workspace Hooks

| Alias / Function | Description |
|---|---|
| `_check_colgate_workspace` | Internal function that detects when the PWD matches `/Colgate-Palmolive(/.*)?` and, if the directory changed, runs `colpal-banner`. |
| `_check_troyanos_workspace` | Detects `/UAQ`, `/Troyanos`, or `/troyanos` and runs `troyanos-banner`. |
| `_check_honatu_workspace` | Detects `/Honatu` or `/Honatu-Hidroponia` and runs `honatu-banner`. |

These workspace hooks are driven by `PROMPT_COMMAND`; they execute a banner command every time the prompt is displayed when the shell is inside one of the tracked project directories.

## 3. Functions (Full Signatures)

### 3.1 `p()` – Project Jump

```bash
p() {
    local target
    target=$(fd -t d -d 1 . ~/Personal ~/Projects ~/Colgate-Palmolive 2>/dev/null | fzf --height 40% --reverse --prompt="Project > ")
    [ -n "$target" ] && cd "$target"
}
```
- Uses `fd` to list immediate subdirectories inside `~/Personal`, `~/Projects`, `~/Colgate-Palmolive`.
- Pipes through `fzf` for interactive selection.
- `cd`s into the chosen directory.

### 3.2 `v()` – Interactive File Editor

```bash
v() {
    local target
    if [ $# -gt 0 ]; then
        ${EDITOR:-nvim} "$@"
    else
        target=$(fzf --preview 'bat --color=always --style=numbers,changes --line-range :300 {} 2>/dev/null || cat {} 2>/dev/null')
        [ -n "$target" ] && ${EDITOR:-nvim} "$target"
    fi
}
```
- If arguments are given, opens them directly with `${EDITOR}` (default `nvim`).
- If no arguments, presents an fzf preview window showing file content (via `bat`) and opens the selected file.

### 3.3 `vc()` – Antigravity IDE Open

```bash
vc() {
    local target
    if [ $# -gt 0 ]; then
        code "$@"
    else
        target=$(fzf --preview 'bat --color=always --style=numbers,changes --line-range :300 {} 2>/dev/null || cat {} 2>/dev/null')
        [ -n "$target" ] && code "$target"
    fi
}
```
- Analogous to `v()` but opens in `code` (VS Code / Antigravity IDE).

### 3.4 `rgf()` – Ripgrep + Fzf Jump‑to‑Line

```bash
rgf() {
    local match
    match=$(rg --column --line-number --no-heading --color=always --smart-case "${*:-}" 2>/dev/null | \
        fzf --ansi \
            --delimiter : \
            --preview 'bat --color=always --style=numbers,changes --highlight-line {2} {1} 2>/dev/null' \
            --preview-window 'right:60%:+{2}-5' \
            --prompt="Code search > ")

    if [ -n "$match" ]; then
        local file=$(echo "$match" | cut -d: -f1)
        local line=$(echo "$match" | cut -d: -f2)
        ${EDITOR:-nvim} "+$line" "$file"
    fi
}
```
- Runs `rg` (ripgrep) with column and line numbers.
- Presents results in `fzf` with a `bat` preview that highlights the selected line.
- Extracts the filename and line number, then opens the file in `nvim` at that line.

### 3.5 `fkill()` – Interactive Process Kill

```bash
fkill() {
    local pid
    pid=$(ps -f -u "$USER" | sed 1d | fzf -m --height 45% --reverse --prompt="Kill process > " --header='[fkill] TAB: multi-select | ENTER: kill process' | awk '{print $2}')
    if [ -n "$pid" ]; then
        echo "$pid" | xargs kill -${1:-9} 2>/dev/null && echo "Process(es) $pid terminated."
    fi
}
```
- Lists all user processes via `ps -f`.
- Uses `fzf -m` for multi‑selection (TAB).
- Sends `kill` (default SIGKILL, or the signal number passed as `$1`) to selected PIDs.

### 3.6 `loc()` – Localhost Launcher

```bash
loc() {
    local port="${1:-3000}"
    chromium "http://localhost:$port" &>/dev/null &
}
```
- Opens Chromium (or whatever `chromium` resolves to) pointing to `localhost:<port>`.
- Defaults to port 3000.

### 3.7 `web()` – Universal Web Opener

```bash
web() {
    if [ -z "$1" ]; then
        chromium &>/dev/null &
    elif [[ "$1" =~ ^https?:// ]] || [[ "$1" =~ ^localhost ]]; then
        chromium "$1" &>/dev/null &
    else
        chromium "https://www.google.com/search?q=$*" &>/dev/null &
    fi
}
```
- No argument → open Chromium home/new tab.
- Argument starts with `http://` or `https://` or `localhost` → open that URL.
- Otherwise → perform a Google search for the argument.

### 3.8 Colgate‑Palmolive / Troyanos / Honatu Workspace Checks (internal)

These are not standalone functions the user calls; they are invoked via `PROMPT_COMMAND` (see `.bashrc` lines 180‑230). Their purpose is to display a project‑specific banner the first time the shell prompt appears after changing into a tracked directory.

## 4. Environment & Path

- `export SSH_AUTH_SOCK=...` (see section 1).
- `export PATH="/home/ferram/.local/bin:$PATH"` ensures custom scripts take priority.
- Bash completion is loaded if available (lines 171‑177).
- `PROMPT_COMMAND` is appended with workspace‑check functions (lines 193‑230).

## 5. Quick Reference Summary

| Category | Key Items |
|---|---|
| **Navigation** | `..`, `...`, `....`, `.....`, `p`, `mkcd` |
| **File viewing** | `v`, `vc`, `rgf`, `extract`, `clip`, `paste` |
| **Process** | `fkill`, `kp`, `ld`, `lr` |
| **Web** | `loc`, `web` |
| **Workspace banners** | `_check_*_workspace` (triggered by PROMPT_COMMAND) |
| **CLI tools shortcuts** | `d` (dust), `ld` (lazydocker), `kp` (killport), `lr` (laptop-report) |

---
*This document was generated from `~/.bashrc` (symlinked from `~/Personal/dotfiles/.bashrc`) on 2026-12-07.*
*For the raw file, see `~/Personal/dotfiles/.bashrc`.*
