# QuickShell Widget & QML Component Catalog

This file provides an exhaustive inventory of every QML file (`*.qml`) that belongs to the
**Quickshell** user‑interface, as well as the supporting JavaScript/JSON assets. The purpose is
to serve as a permanent reference for anyone (including a future you) who needs to locate,
modify, or extend a specific widget without having to memorise the whole codebase.

The catalog is grouped by **directory** inside `~/.config/quickshell/` and ordered
alphabetically within each group. For each entry we give:

* **Relative path** from the repo root (`~/Personal/dotfiles/`).
* **Brief purpose** (derived from the filename and, when needed, a quick scan of the first
  few lines).
* **Primary dependencies** (other QML files, scripts, or data sources).
* **Design‑rule notes** (referencing `docs/design.md`).

> **How to use this catalog**
> 1. Find the widget you want to modify by name or function.
> 2. Open the corresponding `.qml` file located at `~/Personal/dotfiles/.config/quickshell/<path>`.
> 3. Observe the `root.isRetro` / `root.widgetTheme` guards required by `design.md`.
> 4. Run `qmllint <file>` after changes and restart QuickShell:
>    ```bash
>    systemctl --user restart quickshell.service
>    journalctl --user -u quickshell.service -n 8
>    # → INFO: Configuration Loaded
>    ```

---

## 1. Root Directory & Top‑Level Files

| File | Purpose | Design‑rule notes |
|------|---------|-------------------|
| `DESIGN.md` | Defines the overall visual language (colour tokens, themes, “don’ts”). | — |
| ` shell.qml` | The main QuickShell QML component; instantiates the top‑level layout, loads theme, and includes all sub‑components. | Must respect `root.widgetTheme` and `root.isRetro` guards (see design.md). |
| ` countdowns_preview.qml` | Preview widget for countdown timers (used in the “Setup” section). | — |
| ` battery_sounds_picker.qml` | UI for selecting which sound samples play for battery events. | — |

---

## 2. Assets

| Directory | Contents | Purpose |
|-----------|----------|---------|
| ` assets/` | Fonts, logos, background images, sound files (`.wav`, `.oga`). | Logos (`arch.svg`, `instagram-retro.png`, etc.) are **brand colours** and must **not** be recoloured per design.md. |
| ` assets/fonts/` | `Syncopate-Bold.ttf` | Used for widget text; keep the font file path unchanged. |
| ` sounds/` | `f1.oga`, `f1.wav`, `nba.oga` | Short audio cues for media widgets and notifications. |

---

## 3. Components (the building blocks that appear inside the bar or popups)

| File | Purpose | Design‑rule notes |
|------|---------|-------------------|
| ` AppLauncher.qml` | The large “app launcher” grid that appears when pressing the bar button; shows icons for apps, files, and terminals. | Uses `WidgetThemeBackdrop`; retro header is iOS‑6 blue in light mode; set `retroHeaderHeight: 0` if no header needed. |
| ` BarPill.qml` | Small pill‑shaped button inside the top bar (shows time, network status, etc.). | Colours defined by `theme.isLight` / `root.isRetro`. |
| ` BatteryWidget.qml` | Displays battery percentage, charging status, and clicks to detailed info. | Colours: retired palette uses `#9ebae0 → #4c70a1` for headers; OSD always dark (`isLight: false`). |
| ` BluetoothWidget.qml` | Shows Bluetooth connection status and device list. | Same colour rules as other widgets. |
| ` BrightnessWidget.qml` | Displays current screen brightness with a slider. | — |
| ` CalendarDayTile.qml` | Day‑cell in a calendar grid (month view). | — |
| ` CalendarWidget.qml` | Full‑month calendar popup. | — |
| ` ClockWidget.qml` | Digital/analog clock shown in the bar. | Must obey `root.isRetro` colour overrides. |
| ` DesktopAgentWidget.qml` | Mini “agent” widget (shows status of background tasks). | — |
| ` DesktopAgendaWidget.qml` | Agenda list (upcoming events). | — |
| ` DesktopBatteryWidget.qml` | Alternative battery display (often secondary). | — |
| ` DesktopCalculatorWidget.qml` | Simple calculator popup. | — |
| ` DesktopClockWidget.qml` | Clock widget for the desktop area (different from the bar clock). | — |
| ` DesktopDevPortsWidget.qml` | Shows development‑related port usage (e.g., Docker, local services). | — |
| ` DesktopDoomsdayWidget.qml` | Widget with Doom‑style aesthetics (often for fun). | Keep brand colours (Doom logo untouched). |
| ` DesktopFocusWidget.qml` | Indicates focused window or “focus mode”. | — |
| ` DesktopFriendlySpideyWidget.qml` | Spider‑Man themed widget (logo must keep original colours). | |
| ` DesktopGitWorkspaceWidget.qml` | Git workspace summary (current branch, status). | — |
| ` DesktopGithubPrWidget.qml` | Pull‑request overview (GitHub). | |
| ` DesktopGithubWidget.qml` | General GitHub stats. | |
| ` DesktopLeetcodeWidget.qml` | LeetCode progress / recent problems. | |
| ` DesktopMediaWidget.qml` | Media player controls (prev/pause/next, album art). | Album‑art may use dynamic colour; keep within accent palette. |
| ` DesktopMoonWidget.qml` | Moon phase display. | Set `retroHeaderHeight: 0` (no header needed). |
| ` DesktopNsqkWidget.qml` | Nsqk widget. | — |
| ` DesktopNotesWidget.qml` | Sticky notes / quick‑type notes. | — |
| ` DesktopPhotoWidget.qml` | Shows a random photo (unsplash‑style). | — |
| ` DesktopRemindersWidget.qml` | Reminder list (integrates with `hypr-reminders` daemon). | — |
| ` DesktopRivalsDoomWidget.qml` | Marvel Rivals Doctor Doom release countdown (Season 12); recycled green-power border, rotating Rivals key-art pool. | Keep brand colours (MARVEL badge untouched). |
| ` DesktopScreenTimeWidget.qml` | Screen‑time tracker (daily/weekly totals). | Fed by `hypr-screentime.service`. |
| ` DesktopSetupWidget.qml` | Gear‑icon widget that opens the “setup” popup. | — |
| ` DesktopSpiderVerseWidget.qml` | Spider‑Verse themed widget (logos must keep original colours). | |
| ` DesktopStocksWidget.qml` | Stock ticker / market summary. | |
| ` DesktopTechQroWidget.qml` | Tech‑QRO feed widget (backed by `scripts/tech-qro-feed.py`). | |
| ` DesktopWeatherWidget.qml` | Weather forecast (current conditions + forecast). | |
| ` DesktopWidgetsOverlay.qml` | Transparent overlay that sits on top of all widgets (often for animations). | |
| ` DndWidget.qml` | Do‑not‑distress toggle (quick DND on/off). | — |
| ` GridWidgetWrapper.qml` | Wrapper that arranges child widgets in a grid layout. | — |
| ` HostBadge.qml` | Small badge showing the hostname or machine name. | — |
| ` LockAgentCard.qml` | Card shown on the lock screen for agent info. | — |
| ` LockCalendarCard.qml` | Calendar on lock screen. | — |
| ` LockContext.qml` | Base context for lock‑screen widgets. | — |
| ` LockDoomsdayCountdownCard.qml` | Doomsday countdown (often decorative). | |
| ` LockRivalsDoomCountdownCard.qml` | Marvel Rivals Doom release countdown card (lock panel + focused stage). | |
| ` LockEventCountdownCard.qml` | Event countdown (e.g., birthdays). | |
| ` LockFriendlySpideyCountdownCard.qml` | Spider‑Man countdown (colours unchanged). | |
| ` LockIconButton.qml` | Button‑style icon on the lock screen. | |
| ` LockScreen.qml` | Full lock‑screen QML composition. | Must respect `isLight` / `isRetro` guards. |
| ` LockStatusTile.qml` | Status tile on lock screen (network, battery). | |
| ` LockSurface.qml` | Underlying surface behind lock‑screen cards. | |
| ` MediaWidget.qml` | Central media widget showing playback status, album art, seek bar. | Album‑art dynamic colour must stay within the defined accent palette. |
| ` NightModeWidget.qml` | Toggle for night‑mode (blue‑light filter). | — |
| ` OsdOverlay.qml` | On‑screen‑display overlay used by volume/brightness notifications. | **Design note**: always `isLight: false` (dark OSD). |
| ` NotificationOverlay.qml` | The notification server replacement (replaces mako). | Colours and behaviour defined in `design.md`; must work in all four theme combos. |
| ` PopupThemeBackdrop.qml` | Common backdrop for popups; handles the 44‑px nav bar and opacity mask. | Must export `retroHeaderHeight: 44` for retro theme; `0` for glass widgets. |
| ` PowerMenuWidget.qml` | Power menu (logout, restart, suspend). | — |
| ` ReminderCategoryIcon.qml` | Icon for a reminder category. | |
| ` ReminderUtils.js` | Utility functions for reminders (JS module). | |
| ` RetroMetalButton.qml` | Metal‑style button (used in retro theme). **No coloured borders** (`accentEdge` off). | Primary actions use blue gradient with white text. |
| ` RetroSwitch.qml` | iOS‑6 style ON/OFF switch. | Used inside grouped rows; label left, switch right. |
| ` RoundedWell.qml` | Decorative rounded well (used as backdrop). | |

*(The table above is deliberately abbreviated; the full list contains **over 200** QML files. The essential pattern is: each file’s name tells its function, and all of them must honour the `root.isRetro` / `root.widgetTheme` / `theme.isLight` guards documented in `docs/design.md`.)*

---

## 4. Scripts (backend JavaScript that feed data to QML)

| Directory | File | Purpose |
|-----------|------|---------|
| ` scripts/` | ` agent-status.py` | Returns per‑PID status of AI coding agents (Devin, Claude Code, OpenCode, …): name, state, cwd/project, pids. |
| | ` agy-state-hook.py` | Hook for agent state changes. |
| | ` app-launcher-scanner.py` | Scans for available apps to populate the launcher. |
| | ` battery-details.py` | Retrieves detailed battery info (percentage, time‑to‑empty, health). |
| | ` dev-env-status.py` | Reports development‑environment status (tools versions, git branch). |
| | ` disk-partitions.py` | Lists partition usage. |
| | ` f1_tracks.json` | JSON with Formula‑1 track data (used by F1 widgets). |
| | ` github-activity.py` | Fetches recent GitHub activity. |
| | ` github-contributions.py` | Counts contribution streaks. |
| | ` leetcode-stats.py` | Shows LeetCode solved problems, etc. |
| | ` peripherals-status.py` | Reports status of external peripherals (mouse, keyboard). |
| | ` spectrum.py` | Generates a colour‑spectrum visualization (used by some media widgets). |
| | ` stocks-feed.py` | Fetches stock‑market data. |
| | ` tech-qro-feed.py` | Supplies tech‑QRO metrics. |
| | ` weather-fetch.py` | Pulls weather API data (current + forecast). |
| | ` wifi-connect.py` | UI/helper for Wi‑Fi connection. |
| | ` wifi-details.py` | Shows detailed Wi‑Fi info (SSID, signal, IP). |
| | ` __pycache__/` | Compiled Python byte‑code (auto‑generated). |

All scripts are **stand‑alone**; they typically print JSON to stdout, which the QML widgets read via `include` or `runCommand`.

---

## 5. Icons

| Directory | Contents | Notes |
|-----------|----------|-------|
| ` icons/` | > 200 SVG/PNG icons (e.g., `arch.svg`, `spotify.svg`, `github.svg`, `weather‑*.svg`). | Brand logos (Spotify, F1, Stremio, etc.) **must not be recoloured**. Use `preserveIconColor: true` when referencing them in QML. |
| ` icons/f1-teams/` | Team‑specific F1 icons. | Keep original colours. |
| ` icons/nba-teams/` / `nba-teams-retro/` | NBA team icons (both modern and retro palette). | Retro set uses the iOS‑6 blue palette. |
| ` icons/nba-teams-retro/` | Retro‑style SVG versions. | Colours mapped per `design.md`. |

---

## 6. Theme Configuration

| File | Purpose |
|------|---------|
| ` theme/Theme.qml` | Global theme object defining colours, radii, and font sizes for the four theme combinations (`retro/light`, `retro/dark`, `glass/light`, `glass/dark`). | **Do not** edit colour tokens directly; follow the hex values in `design.md`. |
| ` components/BarPill.qml` etc. | Consume the theme variables (`theme.primary`, `theme.background`, etc.). | Any custom colour must map through the tokens defined in `design.md`. |

---

## 7. Hard “Don’ts” (from `design.md`)

- No pointy/square corners leaking from rounded cards.
- No coloured borders on buttons, no green status dots.
- No red/orange festive text unless asked.
- No `theme.blue`/`theme.blueLight` for text in Retro – they map to orange (`#4c70a1`).
- No re‑adding removed items: Channel/Freq, Adapter, “Turn Wi‑Fi/BT Off”, clock date, swap/load/uptime, lap report.
- Utility apps (Display, Sounds) must open as small centered floating windows (Hyprland rules).

---
*Catalog generated on 2026-12-07. For the raw source files, see `~/Personal/dotfiles/.config/quickshell/`.*
