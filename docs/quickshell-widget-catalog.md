# Quickshell: functions and component catalog

Everything visible on the desktop except application windows and the wallpaper is
drawn by Quickshell from [`.config/quickshell/`](../.config/quickshell). This page
describes what the shell does and lists every component. The look is covered in
[design.md](design.md) and in the design authority,
[`.config/quickshell/DESIGN.md`](../.config/quickshell/DESIGN.md).

Component paths below are relative to `.config/quickshell/`.

## Contents

- [Layout of the shell](#layout-of-the-shell)
- [Theme singletons](#theme-singletons)
- [Bar](#bar)
- [Clock popup](#clock-popup)
- [Desktop widgets](#desktop-widgets)
- [Lock screen](#lock-screen)
- [Standby clock](#standby-clock)
- [Notifications](#notifications)
- [OSD](#osd)
- [App launcher](#app-launcher)
- [Settings hub and sound picker](#settings-hub-and-sound-picker)
- [Freeze overlay](#freeze-overlay)
- [Capture bar and screen recording](#capture-bar-and-screen-recording)
- [IPC targets](#ipc-targets)
- [Component index](#component-index)
- [State files](#state-files)
- [Working on QML](#working-on-qml)

## Layout of the shell

`shell.qml` is the root (`ShellRoot`). It holds:

- Shared services: the OSD broker (`osdService`), `WeatherService`, and the timer
  service (`sharedTimerService`), which keeps timers through
  `hypr-reminders timers-save` and `timers-list`.
- One instance each of `NotificationOverlay`, `OsdOverlay`, `LockScreen`,
  `StandbyClockOverlay` and `AppLauncher`.
- Per screen (`Variants` over `Quickshell.screens`): the bar window, a
  `FreezeOverlay`, a `CaptureOverlay` and a `DesktopWidgetsOverlay`.
- The theme state (`widgetTheme`, `widgetColorMode`) and the IPC handlers.
- Background polls every 5 minutes of `scripts/ai-quota.py --force --notify`,
  `scripts/deploy-status.py get --notify` and `scripts/health-status.py get --notify`.

Two more windows run as separate Quickshell processes: `settings_hub.qml`
(`settings`) and `battery_sounds_picker.qml` (`notif-sounds`).

## Theme singletons

`theme/qmldir` registers one component and three singletons.

| Name | File | What it provides |
|---|---|---|
| `Theme` | `theme/Theme.qml` | Not a singleton: each window creates `Theme { isLight: … }`. Neutral colours for Dark and Light, text colours, the accent aliases (`blue`, `blueLight`, `blueDeep`, `blueMuted`, read from `Palette` in Dark), status colours, radii (`radiusSmall` 9.5, `barRadius` 10, `radius` and `radiusLarge` 12), `fontFamily`, and `urlColor()` for SVG data URIs. |
| `Palette` | `theme/Palette.qml` | The wallpaper accent: `acc`, `light`, `deep`, `muted`. Watches `~/.cache/quickshell-palette.json`, which `hypr-wallpaper` writes; fallback `#c8b234`. |
| `Paths` | `theme/Paths.qml` | `home`, `icons` (`~/.local/share/icons/`), `shellIcons` (the shell's `icons/` directory), `bin` (`~/.local/bin/`), `sounds` (`~/.local/share/sounds/`). QML never hardcodes the home directory. |
| `Season` | `theme/Season.qml` | `isChristmas` (December 1–25), `isNewYear` (December 26–January 6), `isFestive`, the gold palette (`gold`, `goldBright`, `goldDeep`, `goldDim`) and `claudeIcon`. Re-evaluated every 10 minutes. |

## Bar

One bar per screen. Its shape depends on the skin:

| | Retro | Glass |
|---|---|---|
| Shape | One full-width iOS 6 navigation bar on the top edge | Three floating islands |
| Height | 36 px | 34 px |
| Margins | none | 6 px top, 12 px left and right |

The contents are the same in both skins.

| Position | Component | Shows |
|---|---|---|
| Left | `components/HostBadge.qml` | Arch logo; the text "Arch" appears on hover. |
| Left | `components/WorkspacesWidget.qml` | Workspaces of this monitor, each with an emblem. |
| Left | `components/MediaWidget.qml` | Media pill, only while a player has a track. |
| Centre | `components/ClockWidget.qml` | Clock pill, with a timer badge when a timer runs or has finished. |
| Right | `components/SysResourceWidget.qml` | CPU icon; turns red and shows the reading after two readings in a row at CPU 85 % or RAM 88 %, or five at 100 °C. |
| Right | `components/StorageWidget.qml` | Disk icon; turns red and shows the use when the root disk is 88 % full. |
| Right | `components/BluetoothWidget.qml` | Bluetooth state and connected device. |
| Right | `components/WifiWidget.qml` | Wi-Fi state and SSID. |
| Right | `components/BatteryWidget.qml` | Battery level. |

Every item is built on `components/BarPill.qml`. A popup opens when the pointer
enters its pill and closes 400 ms after the pointer leaves both; a click pins it
open. Only one popup is open per bar (`currentPopup`). A click on the bar
background closes it.

### Workspaces

Workspaces 1–5 belong to the laptop panel and 6–10 to the external monitor; each
bar shows only the workspaces that live on its monitor. When the laptop panel is
disabled (lid shut), the remaining monitor takes over 1–5. Clicks on a workspace
are disabled: switching is by keyboard or by scrolling over the workspaces, which
goes through `hyprctl dispatch` with Lua syntax.

`hypr-clients` supplies the windows of each workspace. The emblem of a workspace
is chosen from the window class and title. The rules cover these kinds:

| Kind | Examples in the code |
|---|---|
| Content emblems | F1, NBA, Spider-Man, Miles Morales (Spider-Verse), Doctor Doom, and the heroes in `components/HeroIcons.js`: Marvel Zombies, Iron Man, Thor, Venom, Deadpool, Black Panther, Loki, Daredevil, Star Wars, Porsche, the Infinity Gauntlet, X-Men, Captain America, Fantastic Four, Avengers, Batman, Superman, The Flash, DC, and Marvel when no hero matches |
| Brand emblems for browser tabs and apps | GitHub, Git, Node.js, Swagger, Colgate-Palmolive, Troyanos UAQ, Google, Chromium, Google Cloud, AWS, Azure, VS Code, kitty, Spotify, Meta AI, NASA |
| CLI tools in a terminal | Devin, Codex, Antigravity, Gemini, Claude, ChatGPT, Ollama, Copilot, DeepSeek, OpenCode, deck, Aider, then GitHub CLI and other developer tools |
| Video players and photo viewers | Haruna, mpv, Celluloid; Gwenview, Loupe, imv. VLC keeps its own icon |
| App icon | The window's own icon |

`HeroIcons.js` is the single list of hero rules. `MediaWidget`,
`DesktopMediaWidget` and `WorkspacesWidget` all read it, so a new hero is added in
one place. Titles are normalised first because YouTube titles can arrive with
combining accents.

### Popups

| Popup id | Opened from | Contents |
|---|---|---|
| `host` | Host badge | Uptime, tiles for Night light (with a warmth slider), Standby clock, Updates (`checkupdates`) and Settings, then processor, memory, kernel and package count (from `hypr-telemetry`), Reload shell. |
| `media` | Media pill | Cover art backdrop, track, platform chip, transport controls, seek bar, audio visualiser (`scripts/spectrum.py`). Colours come from the cover (`hypr-media-palette`). |
| `clock` | Clock pill | Five pages; see [Clock popup](#clock-popup). |
| `resources` | CPU/RAM pill | CPU, memory and temperature gauges, CPU of the last 4 minutes, three top processes (click one for Close process), Open btop. Data from `hypr-resources`. |
| `storage` | Storage pill | Usage bar of the root disk (click to open), the other mounted volumes, SSD temperature, unmounted partitions, Files and Disk usage buttons. Data from `scripts/disk-partitions.py`. |
| `bluetooth` | Bluetooth pill | Power switch and status, devices with their type (click one for Connect, Disconnect or Pair, Forget and its address), Scan and Settings. Backend: `hypr-bluetooth`. |
| `wifi` | Wi-Fi pill | Power switch and status, IP address (click to copy) and security of the current link, password prompt, other networks, Scan, Disconnect and Settings (`nmtui` in a `kitty` window). Backend: `scripts/wifi-details.py` and `scripts/wifi-connect.py`. |
| `battery` | Battery pill | Battery drawing with level and time left, health, cycles and charge limit tiles, and the power profile control Saver, Balanced and Performance. Data from `scripts/battery-details.py`. |

## Clock popup

`components/ClockWidget.qml` holds the popup. In Retro its navigation bar shows the
title of the current page.

| Index | Page | Contents | Source |
|---|---|---|---|
| 0 | Calendar | Month grid, Today / previous / next, Mexican holidays, reminders of the selected day; add, edit, complete and delete reminders, with category, repeat, notes and photo. | `hypr-reminders` (`list`, `add`, `edit`, `toggle`, `delete`, `categories`, `add-category`) |
| 1 | Timers | Pomodoro dial: Focus (25 min), Short break (5), Long break (15) and Custom; play/pause, reset (again to clear), +1 min, and the next step when a phase ends (long break after 4 focus sessions, never automatic). Today's focus count; extra timers and up to 3 recents below. Custom has a wheel, label and sound. A finished timer sends a critical notification and plays its sound. | `sharedTimerService` in `shell.qml`, saved with `hypr-reminders timers-save` |
| 2 | Weather | Current conditions and the next hours. | `components/ClockWeatherPage.qml`, fed by `WeatherService` (`scripts/weather-fetch.py`, every 30 minutes) |
| 3 | GitHub | Profile, contributions today, streak, month heat map, open pull requests. | `components/ClockGithubPage.qml`, fed by `scripts/github-contributions.py` |
| 4 | AI Agents | Running agent sessions, or "No agents running". | `components/ClockAgentsPage.qml`, fed by `scripts/agent-status.py` |

## Desktop widgets

`components/DesktopWidgetsOverlay.qml` draws the widgets on the bottom layer,
above the wallpaper and behind windows, once per screen.

- The grid is 6 columns by 4 rows with a 16 px gap; margins are 12 px at the
  sides and bottom and 56 px at the top.
- Each widget belongs to one workspace and is shown only there.
- The layout is stored in `~/.local/share/desktop-widgets/grid_positions.json`
  through `scripts/desktop-widgets-helper.py` (`grid-get`, `grid-save`,
  `grid-reset`). Entries of widget types that no longer exist are dropped on load.
- A widget is created only while it is mounted and visible (`Loader`), and its
  timers pause when a tiled or fullscreen window other than a terminal covers the
  workspace (`isLive`).
- On workspaces that have widgets the wallpaper is blurred behind them
  (`WidgetWallpaperBlur.qml`); `~/.cache/quickshell-widget-wallpaper-blur` = `off`,
  or Settings → Displays → Widget Wallpaper Blur, turns it off.
- The same file dissolves from one wallpaper to the next, on every workspace while
  the widgets are on. hyprpaper alone changes it in one frame.
- Two widgets cannot overlap; a move or resize onto an occupied cell is refused.

### Registered widgets

These are the `widgetKey` values registered in `DesktopWidgetsOverlay.qml`. Size is
the default span in the gallery (columns × rows).

| `widgetKey` | Gallery name | Component | Size | Data source |
|---|---|---|---|---|
| `clock` | Clock | `DesktopClockWidget.qml` | 1×1 | System time. Seven styles, cycled by click, stored in `~/.cache/quickshell-clock-style`. |
| `battery` | Battery | `DesktopBatteryWidget.qml` | 1×1 | UPower and `scripts/battery-details.py`. Three views. |
| `calendar` | Calendar | `DesktopCalendarWidget.qml` | 1×1 | System date. |
| `weather` | Weather | `DesktopWeatherWidget.qml` | 1×1 | `scripts/weather-fetch.py`, every 20 minutes. Three views. |
| `screentime` | Screen Time | `DesktopScreenTimeWidget.qml` | 1×1 | `hypr-screentime stats --json`, every 15 s; opens `hypr-screentime-gui`. |
| `media` | Now Playing | `DesktopMediaWidget.qml` | 2×1 | MPRIS, `hypr-media-palette`, `hypr-media-art`, `scripts/spectrum.py`. |
| `reminders` | Reminders | `DesktopRemindersWidget.qml` | 1×1 | `hypr-reminders list`, every 30 s. Two views. |
| `notes` | Quick Notes | `DesktopNotesWidget.qml` | 2×1 | `desktop-widgets-helper.py notes-get` / `notes-save`. |
| `photo1`, `photo2`, … | Photos | `DesktopPhotoWidget.qml` | 2×2 | `desktop-widgets-helper.py photos-*`. Any number of instances; the gallery key is `photo`. A public Pinterest board is an album too: paste its link in the search box of the album picker (`PhotoPicker.qml`, opened with a double click; there a click adds or takes out an album and a double click leaves only that one). `scripts/pinterest.py` downloads it (refreshed every 30 minutes). |
| `f1` | Formula 1 | `DesktopF1Widget.qml` | 2×1 | `desktop-widgets-helper.py f1-data`. |
| `nba` | NBA Hub | `DesktopNbaWidget.qml` | 2×1 | `desktop-widgets-helper.py nba-data`, every minute. |
| `github` | GitHub Wall | `DesktopGithubWidget.qml` | 2×1 | `scripts/github-contributions.py`, every 30 minutes. |
| `github_prs` | GitHub Inbox | `DesktopGithubPrWidget.qml` | 2×1 | `scripts/github-activity.py`, every 5 minutes. |
| `gitrepos` | Git Repos | `DesktopGitWorkspaceWidget.qml` | 1×1 | `scripts/dev-env-status.py git`, every 30 s. A row opens `kitty` in that repo; on hover it shows buttons for Devin Desktop and, if the repo has a GitHub remote, GitHub. A click on a pending Pull count pulls, fast-forward only. |
| `ci` | CI/CD | `DesktopCiWidget.qml` | 1×1 | `scripts/ci-status.py get`, every 5 minutes. Each row shows the worst workflow and its last 5 runs. Notifies once when a repo turns to failure (`CiStateStore.js`). |
| `deploys` | Deploys | `DesktopDeploysWidget.qml` | 1×1 | `scripts/deploy-status.py get`, every 5 minutes. Down sites first, then slow ones, each with its last 8 checks. A row opens the site; a click on the header checks again. |
| `health` | System Health | `DesktopHealthWidget.qml` | 1×1 | `scripts/health-status.py get`, every minute. Failed units, crashes, out-of-memory kills, disk, charge limit and pending restart, issues first. The services, crashes, memory and disk rows open `kitty` with the matching command. |
| `devports` | Dev Ports | `DesktopDevPortsWidget.qml` | 1×1 | `scripts/dev-env-status.py ports`, every 10 s; can kill a port or stop a container. |
| `leetcode` | LeetCode | `DesktopLeetcodeWidget.qml` | 1×1 | `scripts/leetcode-stats.py`, every 30 minutes. |
| `agenda` | Today Agenda | `DesktopAgendaWidget.qml` | 1×1 | `hypr-reminders list --date <day>`, every minute. |
| `habits` | Habits | `DesktopHabitsWidget.qml` | 2×1 | `scripts/goals.py`. A tile per daily habit with its streak and the days of this week; a click logs today or takes it back. Accepted LeetCode problems are logged on their own, every 30 minutes. |
| `workouts` | Workouts | `DesktopWorkoutsWidget.qml` | 2×1 | Today's session and the week. Each day takes the `Sport` or basketball event of the calendar, or else `plan` in `goals.json`; the days in `optional` show dimmed. The check logs today through `scripts/goals.py`; a click on an earlier day logs that one. |
| `evening` | Wind Down | `DesktopEveningWidget.qml` | 2×2 | Countdown to the next step in `evening` of `goals.json`, each with its colour; purple `Sleeping` from bed to waking up. |
| `blocks` | Time Blocks | `DesktopBlocksWidget.qml` | 2×1 | `hypr-reminders list --date <today>`, every minute: the current work, tech or workout block, the next one and the time left to phone off, bed or waking up. While asleep it shows the first block of the morning. |
| `savings` | Savings | `DesktopSavingsWidget.qml` | 2×1 | `scripts/goals.py`. Each month adds itself when it ends; a click on the figures hides the amounts. Set them with `goals.py savings-set`, `savings-period` and `savings-month`. |
| `macros` | Macros | `DesktopMacrosWidget.qml` | 2×1 | `scripts/macros.py`. Calories left today, with bars for carbs, protein and fat. A click opens the day's log, grouped by breakfast, lunch, dinner and snack; each entry can be edited or removed, and a box also takes a sum (`103+20`), and without calories they come from the grams. The chart icon opens the weeks; a click on a day opens that one's log. The day starts over at midnight. Set the targets with `macros.py goal 2400 150 280 70` (calories, protein, carbs, fat). Kept in `~/.local/share/desktop-widgets/macros.json`. |
| `milestones` | Milestones | `DesktopMilestonesWidget.qml` | 2×2 | `scripts/goals.py`. Dated year goals as equal cards with live countdowns and brand-logo badges — the next one up gets the accent rail. Set them with `goals.py milestone <id> <name> <date> [note] [icon] [chip]`. |
| `quote` | Daily Quote | `DesktopQuoteWidget.qml` | 2×1 | `assets/quotes.json`, one per day in file order; a click shows the next, which stays until tomorrow moves on from it (`~/.local/share/desktop-widgets/quote.json`). Signed with `assets/signatures/`. |
| `agents` | AI Agents | `DesktopAgentWidget.qml` | 1×1 | `scripts/agent-status.py`, every 10 s. |
| `deck_quota` | AI Usage | `DesktopDeckQuotaWidget.qml` | 1×1 | `scripts/ai-quota.py`, every minute. |
| `doomsday` | Doomsday | `DesktopDoomsdayWidget.qml` | 2×1 | Countdown; date from `hypr-reminders list`, with a fallback date in the file. |
| `nsqk` | NSQK Tour | `DesktopNsqkWidget.qml` | 2×1 | Countdown; same source. The TV interference is `shaders/crt-interference.frag`; rebuild its `.qsb` with the command at the top of the file. The red button plays the tracklist video of nsqk.com (`NsqkTracklistPlayer.qml`, needs `qt6-multimedia`), downloaded once to `~/.cache/quickshell-nsqk-tracklist.mp4`. |
| `spiderverse` | Spider-Verse | `DesktopSpiderVerseWidget.qml` | 2×1 | Countdown; same source. Goes into a glitch mode while a player is playing Spider-Verse content. |
| `friendly_spidey` | Spidey S2 | `DesktopFriendlySpideyWidget.qml` | 2×1 | Countdown; same source. |
| `secretwars` | Secret Wars | `DesktopSecretWarsWidget.qml` | 2×1 | Countdown; same source. |
| `rivalsdoom` | Rivals Doom | `DesktopRivalsDoomWidget.qml` | 2×1 | Countdown; same source. |
| `setup` | Desk Setup | `DesktopSetupWidget.qml` | 2×1 | `scripts/peripherals-status.py`, every 2.5 s. Draws the keyboard with `TerportTR69N3D.qml`. |
| `stocks` | Markets | `DesktopStocksWidget.qml` | 2×1 | `scripts/stocks-feed.py`, every 5 minutes. |
| `technews` | Tech & QRO | `DesktopTechQroWidget.qml` | 2×1 | `scripts/tech-qro-feed.py`, every 15 minutes. |

The goal widgets share `GoalsCard.qml`, `GoalsCheck.qml`, `GoalsData.qml`, `GoalsNumberField.qml`, `GoalsButton.qml`, `GoalsGlyph.qml` and, in Retro, `GoalsGroup.qml` (the grouped card and its glossy pressed state). Their
habits, times, log and savings are in `~/.local/share/desktop-widgets/goals.json`, outside
the repo. The log is per date and does not touch the reminders.

The signature of Ayrton Senna is by Cookieman1.1.1 on Wikimedia Commons (CC BY-SA 4.0).

### Editing the grid

`Super + Shift + W` (`desktop-widgets customize`) toggles edit mode
(`widgets toggleGrid`). In edit mode:

- The grid cells and their coordinates are drawn, and every widget can be dragged
  and snaps to a free cell.
- Each widget has a resize handle in its bottom-right corner and a delete badge
  (`components/GridWidgetWrapper.qml`).
- A control bar at the bottom has the skin switch (Glass, Retro), the colour mode
  switch, Add Widget, and Done. `Escape` also leaves edit mode.

### Gallery

Add Widget opens the gallery. It lists the widgets that are on the desktop, in one
section per workspace ("Workspace 1", "Workspace 6", …), and then the ones that
are not placed under "Available". A click on an available widget adds it to the
current workspace in the first free slot; a click on a placed one removes it.
"Photos" always adds a new photo widget.

### Photo widget menu

A right click on a photo widget opens a menu with three entries:

| Entry | Effect |
|---|---|
| Don't show again | `photos-hide`: the current photo is left out of the rotation. |
| Restore last hidden | `photos-unhide-last`. Shown when at least one photo is hidden. |
| Restore all hidden (n) | `photos-unhide-all`. Shown when more than one is hidden. |

Hidden photos are recorded in
`~/.local/share/desktop-widgets/photos_hidden.json`. Image files are never
deleted; the unit tests check this.

## Lock screen

Files: `components/LockScreen.qml` (session lock and IPC),
`components/LockContext.qml` (state shared by all monitors),
`components/LockSurface.qml` (the UI, one per monitor). The lock uses the
`ext-session-lock` protocol (`WlSessionLock`). `hyprlock` is only the fallback
that `lock-screen` runs when Quickshell does not answer.

| Function | Behaviour |
|---|---|
| Idle view | The clock alone on the sharp wallpaper. A small bottom-left icon, shown with the password view, switches to a wallpaper-only view; the choice is kept in `~/.cache/quickshell-lock-wallpaper`. |
| Reveal | A click or a key shows the auth panel, on the laptop screen only. `Escape`, or 20 s without input, goes back to the clock. |
| Clock skin | `auto` follows the desktop skin, or `glass` / `retro` forces one (`~/.cache/quickshell-lock-clock-mode`). Retro is a flip clock (`FlipClockCard.qml`); Glass is `GlassClock.qml`. |
| Clock styles | 24 glass styles: `tahoe`, `ios_bold`, `rounded`, `baloo`, `liberation`, `noto`, `quicksand`, `syncopate`, `plex`, `cascadia`, `geist`, `iosevka`, `zed`, `martian`, `ios_thin`, `tall`, `freesans`, `serif`, `serif_italic`, `serif_light`, `outline`, `rails`, `mono`, `fira`. Chosen by clicking the clock or in Settings → System; stored in `~/.cache/quickshell-lock-clock-style`. |
| Auth panel | Avatar (`~/.face`, or the first letter of the user name), password field with a Caps Lock badge, submit button. The password field is always dark Liquid Glass with white content (`GlassCapsule.qml`); the rest of the panel follows the lock clock skin, not the desktop skin. |
| Authentication | PAM, service `hyprlock`. Fingerprint support through `fprintd` exists in `LockContext.qml` and is switched off (`fingerprintEnabled: false`). |
| Quick unlock | Two presses of Enter within one minute of locking unlock without a password, as long as nothing was typed. |
| Now-playing line | While a player has a track, the title and artist are shown under the password field. |
| Cover art backdrop | The cover of the playing track replaces the wallpaper behind the lock for Spotify and Stremio only. Stremio art is fitted, not cropped. |
| Blur option | `~/.cache/quickshell-lock-clock-blur` (`on` / `off`), set in Settings → Displays → Lock Screen Blur. Blurs the wallpaper or cover art only behind the password view; the clock, the wallpaper-only view and the standby clock stay sharp. |
| Unlocking | The lock screen dissolves into the plain wallpaper, and `UnlockVeil.qml` fades that same picture away over the desktop. A lock request in between cancels the unlock. |
| Power buttons | Restart and Shut down, two small icons at the bottom right of the password view. The first click asks, a second one within three seconds confirms; a short farewell plays before the command runs. |
| Idle inhibit | The wallpaper-only view and a focused countdown keep the screen awake for at most 15 minutes, then the normal idle chain applies. |

Countdown cards: `LockContext.qml` still tracks a focused countdown (`doomsday`,
`nsqk`, `spiderverse`, `friendly_spidey`, `secretwars`, `rivalsdoom`) and picks the
closest one from the reminders, but the lock surface has no card components for
them at the moment.

## Standby clock

`components/StandbyClockOverlay.qml` covers the laptop screen with the same clock
as the lock screen while the external monitor stays usable. It never takes the
keyboard; a click on it dismisses it. It is started from the host badge popup,
from Settings → Displays, or with `qs ipc call standby activate`.

## Notifications

`components/NotificationOverlay.qml` is the notification server; mako is masked
and its config in `.config/mako/` is unused.

- Cards appear at the top right, at most four at a time. Body text, markup and
  actions are supported.
- A card is one line: icon, summary (up to two lines), time and close button.
  The body shows under the summary (up to four lines) while the pointer is over
  the card, and the dismiss timer is paused until the pointer leaves. Without a
  summary, the body takes its place.
- The border beam, tint and icon of a card depend on the sender (AI agents,
  messaging apps, Google apps, Spotify, YouTube, GitHub, calendar categories,
  battery, system).
- Sound per category comes from `~/.config/hypr/notification-sounds.json`. An
  empty or missing key inherits: `cal_*` → `cal_general` → `default`. The value
  `none` mutes a category. Battery alerts play their own sound in
  `hypr-battery-alert`.
- With Do Not Disturb on (`hypr-dnd`), non-essential notifications such as social
  media, media and browsers are dropped.
- Notifications from the OSD scripts (volume, brightness, microphone, night light,
  Caps Lock, DND) are not shown as cards; they are passed to the OSD.

## OSD

`components/OsdOverlay.qml` shows a 184 × 184 square bezel near the bottom of the
screen, in the classic Mac OS X style with a 16-block meter. It is always dark, in
both skins, and hides after 1.5 s.

Types: `volume`, `volumemute`, `brightness`, `kbdbrightness`, `opacity`, `mic`,
`nightmode`, `capslock`, `dnd`. Scripts reach it either with a synchronous
`notify-send` (see [conventions.md](conventions.md)) or with
`qs ipc call osd trigger <type> <level> <muted> <text>`.

## App launcher

`components/AppLauncher.qml`, opened with `Super + R`.

- Lists `.desktop` applications ranked by frecency
  (`scripts/app-launcher-scanner.py`).
- Evaluates arithmetic; Enter copies the result with `wl-copy`.
- Web search prefixes: `yt:`, `g:`, `gh:`, `arch:`, `aur:`, `so:`, `npm:`, `py:`,
  `tr:`, `maps:`.
- Keys: Down, Tab, Ctrl + J or Ctrl + N move down; Up, Shift + Tab, Ctrl + K or
  Ctrl + P move up; Ctrl + U clears; Enter launches; Escape closes.

## Settings hub and sound picker

`settings_hub.qml` opens with `Super + comma` or `settings`. It remembers the last
page in `~/.cache/quickshell-settings-page`.

| Page | Functions |
|---|---|
| Appearance | Skin (Retro or Glass) and Mode (Light or Dark; Glass is dark only). |
| Wallpaper | Apply a wallpaper (`hypr-wallpaper <path>`), Random, wallpapers grouped by folder under `~/Pictures/Wallpapers`, slideshow on/off with an interval of 10 m, 15 m, 30 m, 1 h or 3 h and a per-folder selection (written to `~/.local/state/wallpaper-rotation.json`). |
| Displays | External monitor position: Left, Right, Above, Below, Mirror (`hypr-display-manager --set`); Laptop Standby Clock; Lock Screen Blur; Widget Wallpaper Blur. |
| Sound & Alerts | Opens the sound picker; Do Not Disturb; Night Light with warmth. |
| System | Host, kernel, model and uptime; CPU, memory and disk meters; Power Profile (`powerprofilesctl`); System Updates (`checkupdates`); lock screen clock mode and style; User Avatar (`~/.face`); Auto-Lock on Idle (starts or stops `hypridle`); restart Quickshell. |

`battery_sounds_picker.qml` (`notif-sounds`, window title "Sound & Alert
Preferences") assigns a sound to each battery event (`battery-sounds.json`:
10 %, 5 %, charger connected, charger disconnected) and to each notification
category (`notification-sounds.json`: login, timers, the calendar categories,
messages, AI agents, browsers and media, system, F1, critical, fallback). It can
test one category or all of them.

The skin and colour mode are switched on the Appearance page, from the widget edit bar or over IPC
(`theme setTheme`, `theme setColorMode`).

## Freeze overlay

`components/FreezeOverlay.qml` shows a still frame on each monitor. `hypr-screenshot`
uses it for the `slurp` fallback (`freeze open <token>`, frames in
`/tmp/.shot_freeze_<token>_<monitor>.ppm`), with a 10 s watchdog. `hypr-freeze`
uses it to block input (`freeze lock`).

## Capture bar and screen recording

`hypr-screenshot area` and `edit` freeze the screen with `grim` and call
`capture open <token> <edit>`. `components/CaptureOverlay.qml` hosts
`CaptureSurface.qml` on every monitor, over the dimmed frozen frame, with the
toolbar on the focused one. `CaptureState.qml` holds the shared choices.

| Control | Action | Key |
|---|---|---|
| Photo / Record / Color | What to make. Every opening starts on Photo | `P` / `R` / `C` |
| Area | Drag a rectangle; releasing captures (drags under 5 px are ignored) | `1` |
| Window | Click the highlighted window of the active workspace | `2` |
| Screen | Click a monitor, or press `Enter` | `3` |
| Sound | Record the system sound (Record only, remembered) | |
| Color | `ColorLoupe.qml` magnifies the pixels under the pointer; a click copies the hex code | arrows move one pixel, `Enter` picks |
| Close | Leave without capturing | `Esc` |

A photo goes to `hypr-screenshot crop` (to `swappy` first in `edit`), a recording
to `hypr-record start`. The overlay closes by itself after 60 s. If the IPC call
fails, the script falls back to `slurp`.

While a recording runs, `RecordingPill.qml` sits to the right of the clock with
the elapsed time; clicking it stops. `RecordingState.qml` watches
`$XDG_RUNTIME_DIR/hypr-record.json`. `Print` or `F11` also stop it.

## IPC targets

Call with `qs ipc call <target> <function> [arguments]`. The list comes from
`qs ipc show`.

| Target | Functions | Defined in |
|---|---|---|
| `bar` | `toggle()`, `open()`, `close()`, `setVisible(v: bool)`, `isVisible(): bool` | `shell.qml` |
| `widgets` | `toggle()`, `open()`, `close()`, `setVisible(v: bool)`, `isVisible(): bool`, `toggleGrid()`, `setGrid(v: bool)`, `isGridVisible(): bool`, `reloadGrid()` | `shell.qml` |
| `theme` | `setTheme(mode: string)` (`glass` or `retro`), `getTheme(): string`, `setColorMode(mode: string)` (`dark` or `light`), `getColorMode(): string` | `shell.qml` |
| `osd` | `trigger(type: string, level: int, muted: bool, text: string)` | `shell.qml` |
| `freeze` | `open(tok: string)`, `lock()`, `close()` | `shell.qml` |
| `capture` | `open(token: string, edit: string)`, `close()`, `isOpen(): bool` | `shell.qml` |
| `standby` | `activate()`, `deactivate()`, `toggle()`, `isActive(): bool` | `shell.qml` |
| `opacityLock` | `open()`, `close()`: the red "Blocked" badge of the terminal opacity mode | `shell.qml` |
| `lock` | `lock()`, `isLocked(): bool`, `isDoomsdayActive(): bool`, `agentStatus(): string` | `components/LockScreen.qml` |
| `launcher` | `toggle()`, `open()`, `close()`, `isOpen(): bool` | `components/AppLauncher.qml` |

Glass has no Light mode: `setColorMode("light")` is ignored unless the skin is
Retro, and switching to Glass resets the mode to Dark. A colour mode change also
runs `system-theme`.

## Component index

Every file in `components/`.

### Bar

| File | Role |
|---|---|
| `BarPill.qml` | Base pill for every bar item: icon, optional text, hover and active states for both skins. |
| `HostBadge.qml` | Arch badge and the `host` popup. |
| `WorkspacesWidget.qml` | Workspace strip with emblems. |
| `HeroIcons.js` | Shared hero and franchise emblem rules. |
| `MediaWidget.qml` | Media pill and the `media` popup; also the data model that the lock screen loads for cover art. |
| `ClockWidget.qml` | Clock pill and the six-page popup. |
| `ClockCalendarPage.qml` | Calendar page of the clock popup: month grid, agenda and event form. |
| `ClockTimersPage.qml` | Timers page of the clock popup. |
| `ClockWeatherPage.qml` | Weather page of the clock popup. |
| `ClockGithubPage.qml` | GitHub page of the clock popup. |
| `ClockAgentsPage.qml` | AI Agents page of the clock popup. |
| `CalendarDayTile.qml` | Small flip-calendar tile tinted with the accent; used by the clock popup. |
| `SysResourceWidget.qml` | CPU/RAM pill and the `resources` popup. |
| `StorageWidget.qml` | Storage pill and the `storage` popup. |
| `BluetoothWidget.qml` | Bluetooth pill and the `bluetooth` popup. |
| `WifiWidget.qml` | Wi-Fi pill and the `wifi` popup. |
| `BatteryWidget.qml` | Battery pill and the `battery` popup. |
| `WeatherService.qml` | Shared weather data, created once in `shell.qml`. |

### Desktop widgets

| File | Role |
|---|---|
| `DesktopWidgetsOverlay.qml` | Widget layer: grid, registration, edit bar, gallery. |
| `PhotoPicker.qml`, `PhotoSegments.qml`, `PhotoInput.qml` | Album grid and settings over a photo widget. |
| `GridWidgetWrapper.qml` | Places one widget on the grid; drag, resize, delete, the Glass finish. |
| `DesktopAgendaWidget.qml`, `DesktopAgentWidget.qml`, `DesktopBatteryWidget.qml`, `DesktopBlocksWidget.qml`, `DesktopCalendarWidget.qml`, `DesktopCiWidget.qml`, `DesktopClockWidget.qml`, `DesktopDeckQuotaWidget.qml`, `DesktopDeploysWidget.qml`, `DesktopDevPortsWidget.qml`, `DesktopDoomsdayWidget.qml`, `DesktopEveningWidget.qml`, `DesktopF1Widget.qml`, `DesktopFriendlySpideyWidget.qml`, `DesktopGithubPrWidget.qml`, `DesktopGithubWidget.qml`, `DesktopGitWorkspaceWidget.qml`, `DesktopHabitsWidget.qml`, `DesktopHealthWidget.qml`, `DesktopLeetcodeWidget.qml`, `DesktopMacrosWidget.qml`, `DesktopMediaWidget.qml`, `DesktopNbaWidget.qml`, `DesktopNotesWidget.qml`, `DesktopNsqkWidget.qml`, `DesktopPhotoWidget.qml`, `DesktopQuoteWidget.qml`, `DesktopRemindersWidget.qml`, `DesktopRivalsDoomWidget.qml`, `DesktopSavingsWidget.qml`, `DesktopScreenTimeWidget.qml`, `DesktopSecretWarsWidget.qml`, `DesktopSetupWidget.qml`, `DesktopSpiderVerseWidget.qml`, `DesktopStocksWidget.qml`, `DesktopTechQroWidget.qml`, `DesktopWeatherWidget.qml`, `DesktopWorkoutsWidget.qml` | The widgets; see [Registered widgets](#registered-widgets). |
| `CiStateStore.js` | Last CI state per repo, shared by all screens so a failure notifies once. |
| `ReminderUtils.js` | Reminder helpers: `occursOnDate`, `toDate`, `categoryKey`, `categoryColor`, `contrastTextColor`. |
| `ReminderCategoryIcon.qml` | Icon and colour of a reminder category. |
| `NotePaperDecor.qml` | Ruled lines and header band of the notes widget in Retro. |
| `TerportTR69N3D.qml` | Drawing of the Terport TR69N keyboard for the Desk Setup widget. |
| `VinylDisc.qml` | Vinyl record with the cover as label, for the Now Playing widget. |
| `DoomKrackleAura.qml` | Energy aura effect in the Now Playing widget. |
| `SpiderVerseGlitchFx.qml` | Glitch and comic overlay for Spider-Verse content. |
| `FallingDigits.qml` | Countdown digits that drop when they change. |
| `GoldGlitter.qml` | Gold glitter behind widget content in the New Year season. |

### Shared chrome

| File | Role |
|---|---|
| `RetroWidgetChrome.qml` | The Retro card of every desktop widget: pinstripes, rim, screws, optional header. |
| `WidgetThemeBackdrop.qml` | Widget background for both skins; uses `RetroWidgetChrome` in Retro. |
| `WidgetSkeleton.qml`, `SkeletonBlock.qml` | First-load placeholder of the desktop widgets that wait for data (`rows`, `table`, `cards`, `grid`, `hero` or custom blocks), with one shared light sweep per skeleton. |
| `PopupThemeBackdrop.qml` | Background of bar popups in Retro, with the 44 px header. |
| `PopupPalette.qml` | Colours shared by the pieces of the `host`, `resources`, `storage`, `battery`, `wifi` and `bluetooth` popups. |
| `PopupHeader.qml` | Tinted icon tile, title and subtitle, with room for a switch. |
| `PopupGroup.qml`, `PopupRow.qml` | Soft surface with an optional title, and its label and value rows. |
| `PopupButton.qml` | Buttons at the foot of those popups. |
| `PopupGauge.qml`, `PopupSpark.qml` | Round gauge and history line of the `resources` popup. |
| `PopupStat.qml` | Figure tile of the `battery` popup. |
| `PopupTile.qml` | Control tile of the `host` popup. |
| `PopupLink.qml` | Quiet text button inside expanded rows. |
| `PopupSwitch.qml` | Glass on/off switch of the `wifi` and `bluetooth` popups. |
| `RetroMetalButton.qml` | Raised button for Retro; flat in Glass. |
| `RetroSwitch.qml` | iOS 6 ON/OFF switch. |
| `RetroWell.qml` | Inset panel for lists inside Retro popups. |
| `RetroProgressBar.qml` | Segmented glossy progress bar; flat in Glass. |
| `RetroBatteryMeter.qml` | Segmented battery meter; flat in Glass. |
| `RetroIconTile.qml` | iOS 6 app-icon tile with a gloss cap, used by the workspace pills. |

### Lock, standby and overlays

| File | Role |
|---|---|
| `LockScreen.qml` | Session lock, idle inhibitor, `lock` IPC target. |
| `LockContext.qml` | Lock state: authentication, reveal, clock, agents, reminders, wallpaper. |
| `LockSurface.qml` | Lock UI per monitor. |
| `GlassClock.qml` | Glass clock numerals shared by the lock screen and the standby clock. |
| `FlipClockCard.qml` | Split-flap card for the Retro clock. |
| `CrossfadeImage.qml` | Image that crossfades when its source changes. |
| `WallpaperSource.qml` | Watches `hyprpaper.conf` and exposes the current wallpaper. |
| `StandbyClockOverlay.qml` | Standby clock on the laptop screen. |
| `FreezeOverlay.qml` | Frozen frame per monitor. |
| `CaptureOverlay.qml`, `CaptureSurface.qml`, `CaptureButton.qml`, `CaptureState.qml`, `ColorLoupe.qml` | Capture bar. |
| `RecordingPill.qml`, `RecordingState.qml` | Recording indicator in the bar. |
| `NotificationOverlay.qml` | Notification server and cards. |
| `OsdOverlay.qml` | OSD bezel. |
| `AppLauncher.qml` | App launcher and the `launcher` IPC target. |

### Other directories

| Path | Contents |
|---|---|
| `scripts/` | Python helpers and tests; see [scripts-reference.md](scripts-reference.md#configquickshellscripts). |
| `icons/` | Icons used by the shell (`Paths.shellIcons`). `install.sh` also links them into `~/.local/share/icons/`. |
| `assets/` | Artwork for the countdown and media widgets, and fonts. |
| `sounds/` | `f1.oga`, `f1.wav`, `nba.oga`. |

## State files

| File | Holds |
|---|---|
| `~/.cache/quickshell-widget-theme` | `glass` or `retro` |
| `~/.cache/quickshell-widget-color-mode` | `dark` or `light` |
| `~/.cache/quickshell-palette.json` | Wallpaper accent |
| `~/.cache/quickshell-bar-visible`, `~/.cache/quickshell-widgets-visible` | `true` or `false` |
| `~/.cache/quickshell-clock-style` | Desktop clock style, 0–6 |
| `~/.cache/quickshell-lock-clock-mode`, `-style`, `-frost`, `-blur` | Lock clock options |
| `~/.cache/quickshell-lock-wallpaper`, `~/.cache/quickshell-lock-focus` | Lock idle view and focused countdown |
| `~/.cache/quickshell-ai-quota.json`, `~/.cache/quickshell-ci-status.json`, `~/.cache/quickshell-deploys.json`, `~/.cache/quickshell-health.json` | Script caches |
| `~/.cache/quickshell-settings-page` | Last settings page |
| `~/.cache/quickshell-capture-audio` | `1` or `0`: record system sound |
| `$XDG_RUNTIME_DIR/hypr-record.json` | Running screen recording |
| `~/.local/share/desktop-widgets/` | Grid, photo config, hidden photos, notes, feed caches |
| `~/.local/share/hypr-reminders/` | Reminders, categories, timers |
| `~/.config/hypr/notification-sounds.json`, `battery-sounds.json` | Sounds |

## Working on QML

Read [`DESIGN.md`](../.config/quickshell/DESIGN.md) first. Then:

1. Build both skins of anything new and check Retro Light, Retro Dark and Glass
   Dark.
2. Use `Paths` for locations.
3. Do not use inline `component X: …` declarations in the shell; they do not load
   in this Quickshell build. Put the component in its own file.
4. `qmllint` passing is not enough. After a change, look for
   `Configuration Loaded` in `journalctl --user -u quickshell -n 8`.
