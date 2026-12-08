# Scripts Reference (`.local/bin/`)

This document catalogs every executable script and symlink residing in
`~/.local/bin/` (symlinked from `~/Personal/dotfiles/.local/bin/`). Each entry includes:

* **File name** (and whether it is a real script or a symlink).
* **One‑line purpose**.
* **Typical command‑line arguments** (if any).
* **Output format** (what it prints to stdout, if anything).
* **Design / convention notes** (referencing `docs/conventions.md` and `docs/design.md` where applicable).

The list is ordered alphabetically for easy lookup.

---

## Alphabetical Script Catalog

| File | Type | Purpose & Arguments | Typical Output | Conventions |
|------|------|-------------------|----------------|-------------|
| `ai-notify` | Python script | Sends a custom notification (used by the AI assistant integration). | `notify-send` with app name `AI`. | Follows `conventions.md` notification format (`-a AI`, `-t 1200`, synchronous hints). |
| `bar` | Symlink → `hypr-bar` | Toggles the QuickShell top bar visibility. | Toggles `quickshell` service on/off. | Uses `systemctl --user restart quickshell.service`. |
| `bluetuith` | Binary (Curses) | Terminal UI for Bluetooth audio devices (not directly invoked by hotkeys). | N/A (run interactively). | — |
| `cava` | Binary | Audio visualizer for terminal (often started by `hypr-volume` or key). | Draws ASCII bars synced to audio. | — |
| `cmds` | Script | Cheatsheet / quick command reference. `cmds` alone prints a list; `cmds <topic>` filters. | Text list of commands. | Useful cheatsheet for frequently used keybinds. |
| `colpal-banner` | Script | Displays a Colgate‑Palmolive themed banner when entering that workspace. | ASCII art + brand colours. | Triggered by `PROMPT_COMMAND` in `.bashrc`. |
| `desktop-widgets` | Script | Entry point for the desktop‑widgets customization UI. `desktop-widgets customize` launches it. | Starts a Qt/QML customization panel. | Controlled by Hyprbind `Super+Shift+W`. |
| `freeze` | Symlink → `hypr-freeze` | Toggles “freeze” mode (blocks window moves/resizes). | Toggles internal flag; no stdout. | Bound to `Super+Shift+L`. |
| `headphone-jack-autoswitch` | Script | Watches ALSA/JACK events and routes audio (internal speakers, headphones, Bluetooth). | No stdout; runs as systemd user service. | Service: `headphone-jack-autoswitch.service`. |
| `honatu-banner` | Script | Shows a banner for the Honatu/Hidroponia workspace. | ASCII art. | Triggered by workspace PROMPT_COMMAND. |
| `hypr-battery-alert` | Python script | Daemon that monitors battery level and sends notifications at 10 % and 5 %. | Prints status line to stderr (optional). | Runs as `hypr-battery-alert.service`; restarts automatically. |
| `hypr-bluetooth` | Script | Handles Bluetooth pairing/toggling UI (often called by hotkey). | Outputs device info or toggles power. | Uses `bluetoothctl` under the hood. |
| `hypr-brightness` | Python script | Adjusts display brightness (via `wpctl` or `xbacklight`). `up`, `down`, or `cycle` args. | New brightness percentage (optionally). | Colours obey `design.md` OSD rules (always dark). |
| `hypr-capslock` | Script | Custom Caps‑Lock behaviour (e.g., disable, or make it an additional Ctrl). | May print current state. | launched on Hyprland start. |
| `hypr-clients` | Script | Emits per‑workspace client info (class, title, resolved app/tool name) as JSON for the bar's `WorkspacesWidget`. | JSON array. | Polls `hyprctl clients`; injects MPRIS now‑playing titles for Stremio. |
| `hypr-clipboard` | Script (daemon) | Clipboard manager daemon; syncs between Wayland and XWayland. | No stdout in normal operation; logs to `~/.local/share/hypr-clipboard`. | Started by `hl.on("hyprland.start")`. |
| `hypr-display-manager` | Script | Handles external display detection and `hyprctl monitor` reconfiguration. | May output current monitor layout. | Called on lid events. |
| `hypr-dnd` | Script | Toggles Do‑Not‑Disturb mode (blocks notifications). | Prints `DND ON` / `DND OFF`. | Bound to `Super+F9` / `Super+D`. |
| `hypr-freeze` | Script | See `freeze` symlink; this is the actual implementation. | Toggles freeze state. | See `freeze`. |
| `hypr-kbd-brightness` | Python script | Adjusts keyboard backlight (firmware‑controlled). `up`, `down`, `cycle` args. | May print current level or `unsupported`. | Note: no OS knobs; behaviour depends on EC (see `hardware.md`). |
| `hypr-mic` | Python script | Toggles microphone mute and shows OSD. `toggle`, `on`, `off`, `status` args. | Prints `MUTED` / `ACTIVE` to stdout. | Follows `conventions.md` notification format. |
| `hypr-media-palette` | Script | Generates/refreshes the media palette used by `MediaWidget.qml`. | Outputs JSON colour palette. | Referenced by media widgets. |
| `hyprlock-date` / `hyprlock-header` / `hyprlock-prompt` | Bash scripts | Emit formatted text blocks for the `hyprlock` screen (date, header, prompt). | Single formatted line each. | Referenced by `~/.config/hypr/hyprlock.conf`. |
| `hypr-night-mode` | Script | Toggles night‑mode (blue‑light filter) for the whole session. | Prints `NIGHT ON` / `NIGHT OFF`. | Bound to `Super+F10` / `Super+Pause`. |
| `hypr-pip` | Script | Picture‑in‑PiP window management (grow/shrink). `grow`, `shrink` args. | Moves/resizes the PiP window. | Bound to `Super+Ctrl++`/`-`. |
| `hypr-reminders` | Python script | Daemon that shows reminder notifications (integrated with `hypr-reminders.service`). | No stdout; runs in background. | Service `hypr-reminders.service`. |
| `hypr-resources` | Script | Displays system resource usage (CPU, RAM, GPU) in a compact format. | Text line like `CPU: 45% RAM: 3.2G`. | Often used in widget footers. |
| `hypr-screenshot` | Script | Takes screenshots (area, full, edit). `area`, `full`, `edit` args. | Saves file to `~/Pictures/Screenshots/`, prints path. | Bound to `Print`, `Shift+Print`, etc. |
| `hypr-screentime` | Script (daemon) | Zero‑overhead screen‑time tracker; shows day/week totals. | Prints `Day: 2h 15m Week: 15h 30m`. | Runs as `hypr-screentime.service`. |
| `hypr-screentime-gui` | Script | Graphical UI for screen‑time stats (Qt window). | Launches a small window. | Related to `hypr-screentime`. |
| `hypr-telemetry` | Script | (Optional) Collects anonymous usage statistics. | Prints minimal aggregated data. | **Privacy note**: review before enabling; see `hardware.md`. |
| `hypr-volume` | Python script | Controls volume with perceptual curve + OSD. `up`, `down`, `mute`, `set <pct>`, `get`. | Prints `MUTED 0%` or `67%` to stdout; shows OSD. | Follows `conventions.md` notification format (`int:value`). |
| `hypr-wallpaper` | Script | `random` – sets a random wallpaper; `menu` – shows wallpaper picker. | Changes `wpctl`/`swaybg` config. | Bound to `Super+Alt+W` / `Super+Ctrl+W`. |
| `ia-usage` | Script | Shows Intel (or AMD) iGPU usage (if applicable). | Prints `%` usage. | Optional; depends on hardware. |
| `killport` | Script | Kills the process listening on a given TCP port. `port` argument. | `Killed process on port 8080`. | Alias `kp`. |
| `laptop-report` | Script | Generates a full diagnostic report (hostname, kernel, packages, battery, etc.). `> laptop-report.txt`. | Writes a long text file; may also print summary. | Used by alias `lr`. |
| `lid-workspace` | Script | `close` / `open` – reassigns workspaces when lid is closed/open with HDMI. | No stdout; changes Hyprland workspace rules. | Triggered by lid‑switch udev rules. |
| `lock` | Bash script | Locks the session via the Quickshell lock screen, falling back to `hyprlock`. | `qs ipc call lock lock` (or `hyprlock`). | No stdout. |
| `net-speed.sh` | Shell script | Prints current network transfer rates (KB/s). | `↓ 1.2 MB/s ↑ 3.4 MB/s`. | Often used in widget footers. |
| `ports` | Script | Lists open listening ports with associated PIDs. | `port/proto PID/Program name`. | Useful for debugging. |
| `system-theme` | Script | Applies the user’s chosen GTK/Qt theme (dark/light). | May run `gtk-theme-switch` or `qconf`. | Called on login. |
| `test-all-notifications` | Script | Sends a suite of test notifications to verify OSD styling. | Prints `OK` if all sent. | Useful after design changes. |
| `troyanos-banner` | Script | Shows a banner for the Troyanos/UAQ workspace. | ASCII art. | Triggered by PROMPT_COMMAND. |
| `uaq-banner` | Symlink → `troyanos-banner` | Same as above, shorter name. | — | — |
| `wifi-guard.sh` | Shell script (daemon) | Guards the Wi‑Fi link; reconnects on drop. | No stdout; runs as `wifi-guard.service`. | Service: `wifi-guard.service`. |
| `widgets-done` / `widgets-edit` / `widgets-off` / `widgets-on` | Small control scripts | Toggle the “widgets” layer (enable/disable the QuickShell bar). | Simple yes/no output. | Used during development/iteration. |

---

## Symlink Quick‑Reference

| Symlink Target | Real File | Purpose |
|----------------|-----------|---------|
| `bar` → `hypr-bar` | `hypr-bar` | Toggles the top bar. |
| `freeze` → `hypr-freeze` | `hypr-freeze` | Toggles freeze mode. |
| `uaq-banner` → `troyanos-banner` | `troyanos-banner` | Workspace banner (shorter name). |
| `toggle-bar` → `hypr-bar` | `hypr-bar` | Alternative name for bar toggle. |

---

## How to Inspect or Modify a Script

1. **Locate the file**: `~/Personal/dotfiles/.local/bin/<name>` (real) or the symlink in `~/.local/bin/`.
2. **Read the first lines** (`head -n 20`) to see the shebang (`#!/usr/bin/env python3` or `bash`) and docstring.
3. **Run manually** to verify output, e.g.:
   ```bash
   ~/Personal/dotfiles/.local/bin/hypr-volume up
   ```
4. **After editing**, remember to:
   * Make it executable: `chmod +x <file>`.
   * Restart the related service (if a daemon): `systemctl --user restart <service-name>.service`.
   * Run `qmllint` if QML is involved: `qmllint ~/Personal/dotfiles/.config/quickshell/*.qml`.
   * Restart QuickShell: `systemctl --user restart quickshell.service`.

---
*Reference generated from `~/Personal/dotfiles/.local/bin/` on 2026-12-07.*
*For the raw files, see `~/Personal/dotfiles/.local/bin/`.*
