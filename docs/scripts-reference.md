# Scripts reference

Two sets of scripts live in the repo:

- [`.local/bin/`](../.local/bin): user commands. `install.sh` links every
  executable file to `~/.local/bin/`.
- [`.config/quickshell/scripts/`](../.config/quickshell/scripts): Python helpers
  that the shell runs as processes and that print JSON.

The arguments below come from each script's source or `--help`. A command with no
argument listed takes none.

## `.local/bin`

### Session, lock and power

| Script | Purpose | Arguments |
|---|---|---|
| `lock-screen` | The one lock entry point (Super + L, `hypridle` `lock_cmd`). Calls `qs ipc call lock lock`, retrying 12 times at 0.25 s; if Quickshell does not answer it links the current wallpaper to `~/.cache/hyprlock-bg` and runs `hyprlock`. | `is-locked` exits 0 when the Quickshell lock or `hyprlock` is active |
| `lock` | Back-compat alias for `lock-screen`. | passed through |
| `hypr-freeze` | Freezes the screen behind a full-screen frame on every monitor (`qs ipc call freeze lock`) and enters the `frozen` submap. | `toggle` (default), `on`, `off`, `status` |
| `freeze` | Symlink to `hypr-freeze`. | |
| `lid-workspace` | Clamshell handoff. `close`: with `HDMI-A-1` connected and the session unlocked, disables `eDP-1` and focuses workspace 1. `open`: re-enables `eDP-1` and focuses workspace 6 when the external monitor is connected. | `close`, `open` |
| `reboot-windows` | Sets a one-shot `BootNext` to "Windows Boot Manager" with `efibootmgr` (uses `sudo`) and reboots. | |
| `hypr-battery-alert` | Battery daemon: alerts with sound at 10 % and 5 %, and on charger plug/unplug; keeps the charge limit at 80 %. Sounds come from `~/.config/hypr/battery-sounds.json`. | `daemon`, `status` (default), `test [10\|5]`, `help` |
| `hypr-login-sound` | Waits 1.5 s and plays the `login` entry of `~/.config/hypr/notification-sounds.json` with `pw-play` (`none` plays nothing). | |

### Shell control

| Script | Purpose | Arguments |
|---|---|---|
| `settings` | Opens the settings hub (`quickshell -p settings_hub.qml`) after killing any earlier instance. | passed to `quickshell` |
| `notif-sounds` | Opens the Sound & Alert Preferences picker (`quickshell -p battery_sounds_picker.qml`), single instance. | passed to `quickshell` |
| `hypr-bar` | Shows or hides the bar and the desktop widgets together through the `bar` and `widgets` IPC targets, and sends a notification. | `status`, `show`, `hide`, `toggle` (default) |
| `bar`, `toggle-bar` | Symlinks to `hypr-bar`. | |
| `desktop-widgets` | CLI for the desktop widget grid, on top of `desktop-widgets-helper.py` and the `widgets` IPC target. Its own `AVAILABLE_WIDGETS` table (clock, battery, calendar, reminders, weather, media, notes, photo1–photo5) only supplies default sizes; `add` gives any other key 1 × 1 unless a size is passed. | `customize`, `list`, `add <key> [col] [row] [w] [h]`, `remove <key>`, `move <key> <col> <row>`, `resize <key> <w> <h>`, `reset`, `toggle`, `set-albums <id> <dirs…>`, `recursive <id>`, `shuffle <id>`, `fit <id> <crop\|fit>`, `interval <id> <secs>` |
| `widgets-edit`, `widgets-done`, `widgets-on`, `widgets-off` | One-line wrappers that run `desktop-widgets edit`, `done`, `on` and `off`. `edit` and `done` enter and leave the grid editor; `on` and `off` show and hide the widgets. | |
| `cmds` | Command reference for the whole desktop (keybinds, scripts, shell functions). Super + H opens it as a palette. Its entries are a hand-kept list inside the script. | `[query…]` filters; `--popup` opens the browsable guide with search |
| `system-theme` | Writes the colour mode to `~/.cache/quickshell-widget-color-mode`, keeps GTK on `prefer-dark`, and rewrites `~/.config/kitty/theme-mode.conf`. The shell calls it when the colour mode changes. | `light` or `dark` |
| `test-all-notifications` | Sends one sample notification per category to check the notification styling. | |

### Wallpaper and display

| Script | Purpose | Arguments |
|---|---|---|
| `hypr-wallpaper` | Sets the wallpaper on every monitor through hyprpaper IPC and derives an accent from the image. See [below](#hypr-wallpaper). | `<image path>`, `random`, `list`; with no argument it applies `~/Pictures/spiderman.jpg` or `~/Pictures/wallpaper.png` |
| `kitty-opacity` | Terminal opacity mode (Super + Shift + O). Sets kitty's background opacity live and saves it to `~/.config/kitty/opacity.conf`. | `enter`, `up`, `down`, `exit` |
| `kitty-notify` | Action for kitty's `notify_on_cmd_finish`: one desktop notification per long command with the workspace kitty icon. Skips AI CLIs (devin, claude, codex, gemini, antigravity) so their own notification doesn't double up. | `<cmdline…> <exit code>` (called by kitty) |
| `hypr-cursor` | Mouse cursor theme per widget theme — `Chicago95_Big` at 40 (pixelated Win95 look, glyph heights normalized to the hand's) in retro, `Glass_Cursor` at 24 in glass. Runs `hyprctl setcursor` + writes `~/.icons/default` + `XCURSOR_THEME` session env. Called by `setTheme`. | `glass` or `retro` |
| `cursor-glass-build` | Builds `~/.local/share/icons/Glass_Cursor`: Bibata-Original-Classic everywhere — sharp black arrow, border stripped. The hand/dnd names (incl. hash-named legacy aliases) are replaced by the arrow itself, so the pointer never turns into a hand. All symlinks dereferenced. Run once after installing `bibata-cursor-theme-bin`. | |
| `cursor-pixel2x` | Rebuilds `Chicago95_Cursor_White` into `~/.local/share/icons/Chicago95_Big` with every bitmap doubled/tripled (nearest-neighbor — crisp pixels). Only needed if the retro cursor should be bigger than stock. | |
| `hypr-wallpaper-slideshow` | Rotation loop started at login. Reads `~/.local/state/wallpaper-rotation.json` (`enabled`, `interval_min`, `list`, `index`), which the settings hub writes, and calls `hypr-wallpaper <path>`. One instance, enforced with `flock`. | |
| `hypr-display-manager` | Places the external monitor and saves the choice to `~/.config/hypr/monitors.lua`. | `--json` / `--status`, `--set <left\|right\|top\|bottom\|mirror>` (or the position alone), `--gui` (Zenity; also the default) |
| `hypr-night-mode` | Night light through hyprsunset. State in `~/.local/state/hypr-night-mode` and `hypr-night-mode-temp`. | `on`, `off`, `toggle` (default), `status`, `temp [2500–6500]` |
| `hypr-pip` | Picture-in-picture: floats and pins the active window at 16:9 in the bottom-right corner, or puts it back. | `toggle` (default), `grow`, `shrink`, `reset` |
| `hypr-screenshot` | Screenshots with `grim`, `ffmpeg` and `swappy`. Saves to `~/Pictures/Screenshots/Screenshot_<timestamp>.png`, copies to the clipboard and notifies. `area` and `edit` freeze the screen and open the capture bar (`capture` IPC target), falling back to `slurp`; `area` stops a running recording instead. `crop <token> <monitor> <x> <y> <w> <h> [edit]` `discard <token>` and `color <hex>` (copy and notify) are what the capture bar calls. | `area` (default), `full`, `window`, `edit` |
| `hypr-record` | Screen recording with `wf-recorder` (VAAPI H.264, `libx264` fallback, up to 60 fps) to `~/Videos/Recordings/Recording_<timestamp>.mp4`; the file is put on the clipboard. Coordinates are logical pixels relative to the monitor. | `start <monitor> <x> <y> <w> <h> <audio 0\|1>`, `stop`, `toggle`, `status` (JSON) |

### Audio, brightness and input

| Script | Purpose | Arguments |
|---|---|---|
| `hypr-volume` | Volume on a perceptual curve, with OSD. | `up [step]`, `down [step]`, `mute`, `set <pct>`, `get` |
| `hypr-mic` | Microphone mute with OSD. `status` only reports, for keys the firmware already toggles (see [hardware.md](hardware.md#keyboard)). | `toggle` (default), `on`, `off`, `status` |
| `hypr-brightness` | Screen backlight through systemd-logind, with OSD; also drives an external monitor over DDC. | `up [step]`, `down [step]`, `set <pct>`, `get` |
| `hypr-kbd-brightness` | OSD for the keyboard backlight keys. Uses a `kbd_backlight` sysfs entry when one exists, otherwise cycles 0 → 50 → 100 in `~/.local/state/hypr-kbd-brightness`. | `up`, `down`, `cycle` (default) |
| `hypr-capslock` | Watches the Caps Lock LED in sysfs and sends an OSD notification on change. Started at login. | |
| `headphone-jack-autoswitch` | Watches jack, Bluetooth and USB audio devices and switches between headphones and speakers. Runs as a user service. | no argument (daemon), `headphones`, `speaker`, `toggle`, `status` |
| `hypr-dnd` | Do Not Disturb. State in `~/.local/state/hypr-dnd`; the notification overlay reads it. | `status`, `on`, `off`, `toggle` (default) |
| `hypr-clipboard` | Clipboard history with `cliphist`, `wl-clipboard` and `rofi`. | `menu`, `clear`, `daemon` |
| `spotify-fav` | Favourite list for the playing track, kept in `~/.local/share/quickshell/favorites.json`. | `check`, `toggle`, `list` |

### Data for the shell

| Script | Purpose | Arguments |
|---|---|---|
| `hypr-clients` | Prints the windows of each workspace as JSON (class, title, detected app or CLI tool) for the workspace bar. | |
| `hypr-resources` | Prints CPU, memory and process data as JSON for the resources pill; caches for 0.85 s in `/tmp/hypr_resources_cache.json`. | |
| `hypr-telemetry` | Prints kernel, uptime, package count, CPU and RAM as JSON for the host badge popup. | |
| `hypr-bluetooth` | Bluetooth backend for the Bluetooth pill, plus a Rofi menu. | `status-json`, `scan-json`, `scan`, `connect <mac>`, `disconnect <mac>`, `pair <mac>`, `remove <mac>`, `toggle`, `menu` |
| `hypr-media-palette` | Prints a colour palette taken from cover art for the media widgets. | `<art url> [title] [album]`; flags `--with-art`, `--check-art`, `--resolve-poster` |
| `hypr-media-art` | Finds a larger YouTube thumbnail for a track and prints its URL only when it matches the MPRIS thumbnail. | `<current art file> <search query>` |
| `hypr-reminders` | Reminders and calendar backend and daemon. Data in `~/.local/share/hypr-reminders/`. Also stores the clock popup timers. | `list [--date] [--category] [--all]`, `add <title> [--date --time --category --notes --photo --repeat --repeat-days --repeat-until --logo]`, `edit <id> …`, `toggle <id>`, `delete <id>`, `categories`, `add-category <name> [--color --icon]`, `timers-list`, `timers-save --data <json>`, `sync [--dry-run]`, `gcal-status`, `sync-nba [--days N]`, `sync-f1`, `check`, `daemon` |
| `hypr-screentime` | Screen time tracker. Listens on the Hyprland event socket; data in `~/.local/share/hypr-screentime/` (`screentime.db`, `stats.json`), rules in `~/.config/hypr-screentime/rules.json`. | no argument or `daemon` runs the tracker; `stats [--json]`; `gui` |
| `hypr-screentime-gui` | Screen time dashboard, a GTK 3 + WebKit2 window (Super + T). | |
| `ai-notify` | Notification hook for AI coding CLIs; drops repeats inside 10 s. The title names the agent and the project folder, plus "needs you" for an approval or question; the body shows when the pointer is over the card. | `claude [event]`, `devin [event]`, `codex <json>`, `deck\|antigravity\|agy [event]`; the payload is read from stdin |

### Terminal tools

| Script | Purpose | Arguments |
|---|---|---|
| `ia-usage` | Dashboard of local AI CLI usage and provider quotas. Does not send prompts to models. | `--days N` (0 = today), `--offline`, `--json`, `--color auto\|always\|never`, `--watch SECONDS` (60 or more) |
| `ports` | Lists listening ports with their process. | none (TCP), `-a` (TCP and UDP), `<query>` |
| `killport` | Stops the process that holds a port. | `<port> [port…]`, `-f <port>` (SIGKILL) |
| `laptop-report` | Prints a health report: machine, battery (charge, health, cycles, draw, charge cap), memory, disk. | |
| `colpal-banner`, `honatu-banner`, `troyanos-banner` | Print a workspace banner. `.bashrc` runs them when the shell enters a matching directory. | |
| `uaq-banner` | Symlink to `troyanos-banner`. | |
| `wifi-guard.sh` | Every 30 s checks the gateway round-trip time; after four bad checks it rescans and moves to a 5 GHz access point of the same SSID that is at least 10 points stronger. Runs as `wifi-guard.service`. | |

### hypr-wallpaper

For the image it is given, `hypr-wallpaper`:

1. Samples the image with `ffmpeg` and derives four colours: accent, light, deep
   and muted.
2. Copies the image to `~/Pictures/Wallpapers/` unless it is already inside that
   tree, then writes `~/.config/hypr/hyprpaper.conf` and applies the wallpaper per
   monitor with `hyprctl hyprpaper wallpaper`, 2.5 s later while Quickshell runs,
   which dissolves into the new image on top. If that fails it restarts
   `hyprpaper.service`.
3. Writes the four colours to `~/.cache/quickshell-palette.json`. The `Palette`
   singleton watches that file, so the shell recolours without a restart.
4. Applies the border gradient with `hyprctl eval` and writes it to
   `~/.config/hypr/accent.lua`, which `hyprland.lua` loads at start.
5. Writes `~/.cache/starship-accent.toml`, a copy of `~/.config/starship.toml`
   with the accent swapped in.
6. Writes `~/.cache/fzf-accent.sh` with `FZF_ACCENT` and `FZF_ACCENT_LIGHT`.

All of these outputs are generated and untracked. The tracked configs only include
them, so changing the wallpaper does not dirty the repo or reload Hyprland.
`random` picks from `~/Pictures/Wallpapers` (recursive) and loose images in
`~/Pictures`, never the current one. `list` prints the same candidates.

### Referenced but not in the repo

`hyprland.lua` binds call `deck`, which lives in its own repository and is not
tracked here. `.gitignore` also excludes `.local/bin/bluetuith` and
`.local/bin/cava` (installed from packages).

## `.config/quickshell/scripts`

The shell runs these with `python3` and reads JSON from stdout.

| Script | Purpose | Arguments | Used by |
|---|---|---|---|
| `agent-status.py` | Lists running AI agent sessions by executable, without reading their arguments or prompts. | none (status), `focus <pid>`, `kill <pid>`, `focus-browser <target>`, `focus-deck <id>`, `close-deck-pane <pane[:port]>` | `DesktopAgentWidget`, clock popup AI Agents page, `LockContext` |
| `agy-state-hook.py` | Hook for Antigravity state changes; reads the payload from stdin and keeps state in `/tmp/agy_state`. On `idle` it notifies; the title ends in "failed" on an error and "stopped" on a step or token limit, and a cancelled run is silent. | `running` or `idle` | external hook |
| `ai-quota.py` | Quota left per AI provider (Devin, Claude, Codex, Antigravity), read from the credentials and logs the CLIs already keep. Caches a summary only, in `~/.cache/quickshell-ai-quota.json`. | `--force` skips the cache, `--notify` notifies when a low quota resets | `DesktopDeckQuotaWidget`; `shell.qml` polls it every 5 minutes with both flags |
| `app-launcher-scanner.py` | Indexes `.desktop` applications with launch frecency. | none (list), `launch <desktop id> <exec> <terminal true\|false>` | `AppLauncher` |
| `battery-details.py` | Battery health and telemetry from `/sys/class/power_supply`. | | `BatteryWidget`, `DesktopBatteryWidget` |
| `ci-status.py` | GitHub Actions state of every local repo with a GitHub remote, through the `gh` CLI session: the latest run of each workflow, reduced to the worst one. Finds repos with `git_repos.py`. Cache: `~/.cache/quickshell-ci-status.json`, 300 s. | `get [--force]` | `DesktopCiWidget` |
| `deploy-status.py` | Whether the deployed sites answer, how fast, and when their certificates expire. Finds them in the GitHub repo homepages (`gh`), the Azure workflows of local repos and `~/.config/quickshell-deploys.json` (below). Cache: `~/.cache/quickshell-deploys.json`, 300 s; discovery 6 h. With `--notify`, reports a site down on two checks in a row, its recovery, and a certificate with 14 days or less. | `get [--force] [--notify]` | `DesktopDeploysWidget`, `shell.qml` |
| `health-status.py` | Failed units, crashes and out-of-memory kills of the last 24 h, disk usage, battery charge limit and pending restart, without root. Cache: `~/.cache/quickshell-health.json`, 60 s. With `--notify`, reports each new problem once. | `get [--force] [--notify]` | `DesktopHealthWidget`, `shell.qml` |
| `desktop-widgets-helper.py` | Backend for the widget grid, photo widgets, notes, and the F1 and NBA data. Data in `~/.local/share/desktop-widgets/`. | `grid-get`, `grid-save <json>`, `grid-add`, `grid-remove`, `grid-move`, `grid-resize`, `grid-reset`; `photos-get`, `photos-next`, `photos-prev`, `photos-hide <id> <photo>`, `photos-unhide-last <id>`, `photos-unhide-all <id>`, `photos-pick-album`, `photos-pick-files`, `photos-set-folder`, `photos-set-albums`, `photos-toggle-album`, `photos-open-dolphin`, `photos-toggle-recursive`, `photos-toggle-shuffle`, `photos-set-fit`, `photos-set-interval`, `albums-list`; `notes-get`, `notes-save`; `f1-data`, `f1-calendar`, `nba-data` | `DesktopWidgetsOverlay`, `DesktopPhotoWidget`, `DesktopNotesWidget`, `DesktopF1Widget`, `DesktopNbaWidget`, `ClockWidget`, `desktop-widgets` |
| `dev-env-status.py` | Listening dev ports and Docker containers, or the state of local git repos. | `ports` (default), `git`, `pull <path>` (fast-forward only), `kill-port <port>`, `stop-container <id>` | `DesktopDevPortsWidget`, `DesktopGitWorkspaceWidget` |
| `disk-partitions.py` | Disks, partitions, swap and drive hardware. | | `StorageWidget` |
| `frame-pixels.py` | Exact pixels of a frozen frame (PPM) around a point, for the color picker. Reads `x y` lines from stdin. | `<file.ppm> <cells>` | `ColorLoupe` |
| `git_repos.py` | Finds the local git repos in `~/Personal`, `~/Colgate-Palmolive` and `~/Projects`, up to four levels deep, except the names in `IGNORED_REPOS`; reads their GitHub slug. | module, not run directly | `ci-status.py`, `deploy-status.py`, `dev-env-status.py` |
| `github-activity.py` | Pull requests, notifications (with an optional token in `~/.local/share/desktop-widgets/github_token`) and public activity. | `get` or `fetch` (forces a refresh), `[username]` | `DesktopGithubPrWidget` |
| `github-contributions.py` | Contribution calendar for a year, cached. | `get` or `fetch`, `[username] [year]` | `DesktopGithubWidget`, clock popup GitHub page |
| `goals.py` | Habit log, weekly plan, evening steps, savings and milestones, in `~/.local/share/desktop-widgets/goals.json`. | `get`, `sync`, `toggle`, `toggle-month`, `savings-set`, `savings-period`, `savings-month`, `savings-adjust`, `milestone <id> <name> <date> [note] [icon] [chip]`, `milestone-remove <id>` | the goal widgets |
| `leetcode-stats.py` | Public LeetCode profile and the daily challenge; 30-minute cache. | `get` or `fetch`, `[username]` | `DesktopLeetcodeWidget` |
| `macros.py` | Calories and macros per day, in `~/.local/share/desktop-widgets/macros.json`. | `get`, `set <date> <kcal> <protein> <carbs> <fat>`, `add [date] [meal] <kcal> <protein> <carbs> <fat>`, `edit <date> <index> [meal] <kcal> <protein> <carbs> <fat>`, `remove <date> <index>`, `goal <kcal> <protein> <carbs> <fat>`, `goal off` | `DesktopMacrosWidget` |
| `pinterest.py` | Public Pinterest boards as photo albums in `~/.local/share/desktop-widgets/pinterest/`; no account needed. | `add <board link>`, `sync`, `remove <album name>` | `DesktopPhotoWidget` |
| `peripherals-status.py` | Detects the external monitor, mouse and the Terport TR69N keyboard, and reads the keyboard's LED configuration (read-only). | | `DesktopSetupWidget` |
| `spectrum.py` | 24-band stereo spectrum from `pw-record` for the media visualiser. Needs `numpy`. | | `MediaWidget`, `DesktopMediaWidget` |
| `stocks-feed.py` | Stocks (Yahoo Finance chart API), crypto (Coinbase Exchange) and FX (frankfurter.app), no API key. | | `DesktopStocksWidget` |
| `tech-qro-feed.py` | Upcoming tech events in Querétaro and Mexico City plus top Hacker News stories. | | `DesktopTechQroWidget` |
| `weather-fetch.py` | Weather in wttr.in `j1` format, falling back to Open-Meteo. | | `WeatherService`, `DesktopWeatherWidget` |
| `wifi-connect.py` | Connects or disconnects Wi-Fi through NetworkManager. | `connect <ssid> [password]`, `disconnect <interface>` | `WifiWidget` |
| `wifi-details.py` | Wi-Fi link details and nearby networks. | | `WifiWidget` |
| `f1_tracks.json` | Track data for the F1 widget. | | data file |

### Deploy sites config

`~/.config/quickshell-deploys.json` is optional and written by hand. `add` lists
extra sites and `hide` drops found ones, by URL or name. A malformed file is ignored.

```json
{"add": [{"name": "Blog", "url": "https://blog.example.com"}], "hide": ["old-demo"]}
```

## Tests

The unit tests cover `ai-notify`, `agy-state-hook.py`, `agent-status.py`, `ai-quota.py`, `ci-status.py`, `git_repos.py`,
`deploy-status.py`, `health-status.py`, the git modes of `dev-env-status.py` and the photo hiding in `desktop-widgets-helper.py`. `tests/_load.py` loads a hyphenated script as
a module. GitHub Actions runs them on every push (`.github/workflows/checks.yml`), together with
`.github/lint.sh`, which checks the syntax of every script, Lua and QML file. Run them from the repo root:

```bash
python3 -m unittest discover -s .config/quickshell/scripts/tests -t .config/quickshell/scripts/tests
```

| File | Covers |
|---|---|
| `tests/test_frame_pixels.py` | Reading pixels of a frozen frame, edges, other formats. |
| `tests/test_agent_status.py` | Matching processes to sessions, uptime formatting. |
| `tests/test_ai_notify.py` | Notification titles of `ai-notify` and `agy-state-hook.py`. |
| `tests/test_ai_quota.py` | Time parsing, pool building, provider rows, reset notifications, cache privacy. |
| `tests/test_ci_status.py` | Remote URL parsing, run states, sorting, cache and error handling. |
| `tests/test_deploy_status.py` | Site states, offline handling, notifications, config file, Azure host discovery. |
| `tests/test_health_status.py` | Parsing of each check, failure isolation, ordering, notifications. |
| `tests/test_goals.py`, `tests/test_macros.py` | Streaks, savings, daily totals, targets, rejected input, private files. |
| `tests/test_reminders.py` | `hypr-reminders`: recurrence, Google Calendar format, two-way sync against a fake calendar. |
| `tests/test_wallpaper.py` | `hypr-wallpaper`: when hyprpaper swaps, every monitor, the restart fallback. |
| `tests/test_repo.py` | Quotes and signatures, widget gallery and catalog, icons, script paths, executable bits. |
| `../components/tests/tst_logic.qml` | `DayClock.js`, `ReminderUtils.js` and `PomodoroLogic.js`, with `qmltestrunner`. |
| `tests/test_pinterest.py` | Board links, album updates, pins taken off, errors, image hosts. |
| `tests/test_photo_hiding.py` | Hide, restore last, restore all; image files are never deleted. |

## Conventions

- OSD scripts send `notify-send` with a fixed app name, `-t 1200` and the hints
  `string:x-canonical-private-synchronous:<key>` and `string:synchronous:<key>`,
  plus `int:value:<pct>` for levels. The notification overlay turns these into the
  OSD. See [conventions.md](conventions.md).
- Everything a script shows to the user is in English.
