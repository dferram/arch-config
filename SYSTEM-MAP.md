# System map

What is in this repo, what each piece does, and where its state lives. For the
details of any piece, follow the link to its page in [docs/](docs/README.md).

## Three layers

1. **Hyprland** is the compositor: windows, workspaces, keybinds. Its config is
   Lua, in `.config/hypr/hyprland.lua`.
2. **Quickshell** draws the interface: bar, desktop widgets, lock screen,
   notifications, OSD, launcher. Its code is QML, in `.config/quickshell/`.
3. **Scripts** in `~/.local/bin/` do the work. The interface and the keybinds
   call them.

`~/.config/hypr` and `~/.config/quickshell` are symlinks into the repo, so an edit
there is an edit here.

## How a session starts

`hyprland.lua` runs these on `hyprland.start`: `hyprpaper`, `quickshell`,
`hyprpolkitagent` and `hypridle` as user units, then `hypr-wallpaper-slideshow`,
`hypr-clipboard daemon`, `wl-clip-persist`, `hypr-capslock` and
`hypr-login-sound`.

## Directory map

```
.
├── README.md                  overview
├── SYSTEM-MAP.md              this file
├── AGENTS.md                  conventions and hardware notes for agents
├── install.sh                 symlinks user files into $HOME
├── .bashrc                    interactive Bash setup
├── .gitconfig                 git defaults
├── assets/                    arch-linux.svg
├── docs/                      documentation
├── hwdb/                      99-huawei-tts.hwdb (keyboard mapping)
├── system/
│   ├── install-system.sh      applies root-owned config (sudo)
│   └── etc/                   files copied to /etc
├── .config/
│   ├── hypr/                  Hyprland, hypridle, hyprlock, sound maps, shader
│   ├── quickshell/            the shell
│   │   ├── shell.qml              root: bar, services, IPC
│   │   ├── settings_hub.qml       Settings window
│   │   ├── battery_sounds_picker.qml   Sound & Alert Preferences window
│   │   ├── DESIGN.md              design authority
│   │   ├── components/            QML components and JS helpers
│   │   ├── theme/                 Theme, Palette, Paths, Season
│   │   ├── scripts/               Python helpers and tests/
│   │   ├── icons/                 shell icons, f1-teams/, nba-teams/, nba-teams-retro/
│   │   ├── assets/                widget artwork, fonts/
│   │   └── sounds/                f1 and nba sounds
│   ├── kitty/                 kitty.conf, theme-mode.conf
│   ├── starship.toml          prompt
│   ├── fastfetch/             config.jsonc
│   ├── pipewire/              sample rates, speaker boost filter chain
│   ├── cava/                  quickshell.conf
│   ├── systemd/user/          user services
│   ├── environment.d/         qt.conf (not linked by install.sh)
│   ├── kdeglobals             KDE colour settings for Qt apps
│   └── mako/                  unused; mako is masked
└── .local/
    ├── bin/                   user scripts
    └── share/icons/           icons linked into ~/.local/share/icons
```

## What lives where

### Hyprland (`.config/hypr/`)

| File | Role | Page |
|---|---|---|
| `hyprland.lua` | Monitors, autostart, look, input, binds, rules | [hyprland-configuration.md](docs/hyprland-configuration.md) |
| `monitors.lua` | External monitor layout, written by `hypr-display-manager` | same |
| `accent.lua` | Border colours from the wallpaper; generated, untracked | [scripts-reference.md](docs/scripts-reference.md#hypr-wallpaper) |
| `hyprpaper.conf` | Current wallpaper; generated, untracked | same |
| `hypridle.conf` | Idle chain | [systemd-services-reference.md](docs/systemd-services-reference.md#power-and-idle) |
| `hyprlock.conf` | Fallback lock screen | [quickshell-widget-catalog.md](docs/quickshell-widget-catalog.md#lock-screen) |
| `notification-sounds.json`, `battery-sounds.json` | Sounds per category and battery event | [quickshell-widget-catalog.md](docs/quickshell-widget-catalog.md#notifications) |
| `kitty-opacity.lua` | Opacity window rule for kitty | [hyprland-configuration.md](docs/hyprland-configuration.md#files-in-confighypr) |
| `shaders/night-mode.frag` | Warm-tint shader, not loaded by the current scripts | same |

### Quickshell (`.config/quickshell/`)

| Piece | File | Opened by |
|---|---|---|
| Bar and popups | `shell.qml`, `components/*Widget.qml`, `components/HostBadge.qml` | always on; `hypr-bar` hides it |
| Desktop widgets | `components/DesktopWidgetsOverlay.qml`, `components/Desktop*Widget.qml` | always on; `Super + Shift + W` edits |
| Lock screen | `components/LockScreen.qml`, `LockContext.qml`, `LockSurface.qml` | `Super + L`, `lock-screen` |
| Standby clock | `components/StandbyClockOverlay.qml` | host badge popup, Settings |
| Notifications | `components/NotificationOverlay.qml` | any notification |
| OSD | `components/OsdOverlay.qml` | volume, brightness, microphone, night light, Caps Lock, DND |
| Launcher | `components/AppLauncher.qml` | `Super + R` |
| Freeze overlay | `components/FreezeOverlay.qml` | `hypr-screenshot`, `hypr-freeze` |
| Capture bar | `components/CaptureOverlay.qml`, `CaptureSurface.qml`, `CaptureState.qml` | `Print`, `F11` |
| Recording indicator | `components/RecordingPill.qml`, `RecordingState.qml` | a running `hypr-record` |
| Settings | `settings_hub.qml` | `Super + comma`, `settings` |
| Sound picker | `battery_sounds_picker.qml` | `notif-sounds` |
| Theme | `theme/Theme.qml`, `Palette.qml`, `Paths.qml`, `Season.qml` | used by every component |

All of it is described in
[quickshell-widget-catalog.md](docs/quickshell-widget-catalog.md).

### Scripts (`.local/bin/`)

| Group | Scripts |
|---|---|
| Lock and power | `lock-screen`, `lock`, `hypr-freeze` (`freeze`), `lid-workspace`, `reboot-windows`, `hypr-battery-alert`, `hypr-login-sound` |
| Shell control | `settings`, `notif-sounds`, `hypr-bar` (`bar`, `toggle-bar`), `desktop-widgets`, `widgets-edit`, `widgets-done`, `widgets-on`, `widgets-off`, `cmds`, `system-theme`, `test-all-notifications` |
| Wallpaper and display | `hypr-wallpaper`, `hypr-wallpaper-slideshow`, `hypr-display-manager`, `hypr-night-mode`, `hypr-pip`, `hypr-screenshot`, `hypr-record` |
| Audio and input | `hypr-volume`, `hypr-mic`, `hypr-brightness`, `hypr-kbd-brightness`, `hypr-capslock`, `headphone-jack-autoswitch`, `hypr-dnd`, `hypr-clipboard`, `spotify-fav` |
| Data for the shell | `hypr-clients`, `hypr-resources`, `hypr-telemetry`, `hypr-bluetooth`, `hypr-media-palette`, `hypr-media-art`, `hypr-reminders`, `hypr-screentime`, `hypr-screentime-gui`, `ai-notify` |
| Terminal tools | `ia-usage`, `ports`, `killport`, `laptop-report`, `colpal-banner`, `honatu-banner`, `troyanos-banner` (`uaq-banner`), `wifi-guard.sh` |

Arguments are in [scripts-reference.md](docs/scripts-reference.md).

### Services

| Unit | Role |
|---|---|
| `quickshell` (user) | The whole interface. If it stops, the bar and widgets disappear and applications keep running. |
| `hyprpaper` (user) | Wallpaper. |
| `hypridle` (user) | Idle chain: lock, then suspend. |
| `hypr-reminders`, `hypr-battery-alert`, `hypr-screentime`, `headphone-jack-autoswitch`, `wifi-guard` (user) | Background daemons from this repo. |
| `sound-fix`, `intel-sof-drc` (user) | One-shot audio fixes. |
| `powertop-autotune`, `fstrim.timer`, `pkgfile-update.timer`, zram (system) | Enabled by `install-system.sh`. |

See [systemd-services-reference.md](docs/systemd-services-reference.md).

### System files (`system/etc/`)

zram swap, sysctl, journald cap, `sleep.conf.d` (hibernate 40 minutes after
suspend), `logind.conf.d` (lid close), the power-profile udev rule, reflector,
`ntsync`, `powertop-autotune.service`, Wi-Fi power save. The table is in
[systemd-services-reference.md](docs/systemd-services-reference.md#system-configuration).

## State and generated files

Generated and runtime-written files used by the desktop. Most are untracked; tracked defaults are marked.

| File | Holds | Written by |
|---|---|---|
| `~/.cache/quickshell-widget-theme` | `glass` or `retro` | shell |
| `~/.cache/quickshell-widget-color-mode` | `dark` or `light` | shell, `system-theme` |
| `~/.cache/quickshell-palette.json` | Wallpaper accent for the shell | `hypr-wallpaper` |
| `~/.config/hypr/accent.lua` | Wallpaper accent for window borders | `hypr-wallpaper` |
| `~/.cache/starship-accent.toml` | Starship config with the accent | `hypr-wallpaper` |
| `~/.cache/fzf-accent.sh` | fzf accent variables | `hypr-wallpaper` |
| `~/.config/hypr/hyprpaper.conf` | Current wallpaper | `hypr-wallpaper` |
| `~/.config/hypr/monitors.lua` | External monitor layout | `hypr-display-manager` |
| `~/.config/kitty/theme-mode.conf` | kitty colour mode | `system-theme` |
| `~/.local/state/wallpaper-rotation.json` | Slideshow list and interval | Settings |
| `~/.local/state/hypr-dnd`, `hypr-night-mode`, `hypr-night-mode-temp`, `hypr-bar`, `hypr-kbd-brightness` | Switch states | the script of the same name |
| `~/.cache/quickshell-bar-visible`, `quickshell-widgets-visible` | Bar and widget visibility | shell |
| `~/.cache/quickshell-clock-style` | Desktop clock style, 0–6 | clock widget |
| `~/.cache/quickshell-lock-clock-mode`, `-style`, `-frost`, `-blur` | Lock clock options | lock screen, Settings |
| `~/.cache/quickshell-ai-quota.json`, `quickshell-ci-status.json`, `quickshell-deploys.json`, `quickshell-health.json` | Feed caches | `ai-quota.py`, `ci-status.py`, `deploy-status.py`, `health-status.py` |
| `~/.local/share/desktop-widgets/` | Widget grid, photo config, hidden photos, notes, feed caches | `desktop-widgets-helper.py` and the feed scripts |
| `~/.local/share/hypr-reminders/` | Reminders, categories, timers | `hypr-reminders` |
| `~/.local/share/hypr-screentime/` | Screen time database | `hypr-screentime` |
| `~/.config/hypr/notification-sounds.json`, `battery-sounds.json` | Sounds (tracked) | `notif-sounds` |
| `~/Pictures/Screenshots/` | Screenshots | `hypr-screenshot` |
| `~/Pictures/Wallpapers/` | Wallpapers | `hypr-wallpaper` copies new ones here |

## Talking to the running shell

`qs ipc call <target> <function>`. Targets: `bar`, `widgets`, `theme`, `osd`,
`freeze`, `capture`, `standby`, `opacityLock`, `lock`, `launcher`. The functions are listed
in [quickshell-widget-catalog.md](docs/quickshell-widget-catalog.md#ipc-targets);
`qs ipc show` prints the live list.

## Diagnostics

```bash
systemctl --user restart quickshell   # the interface is gone or wrong
journalctl --user -u quickshell -e    # why it stopped (QML errors)
hyprctl reload                        # binds or window rules misbehave
hyprctl clients                       # which windows exist
hyprctl monitors                      # which monitors exist
qmllint <file.qml>                    # syntax check of one file
```

## Symptom, cause, fix

| Symptom | Likely cause | Fix |
|---|---|---|
| No bar and no widgets | Quickshell stopped, or they are hidden | `systemctl --user restart quickshell`; `hypr-bar show` |
| Black wallpaper | hyprpaper stopped | `systemctl --user restart hyprpaper` |
| Orange screen in daytime | Night light left on | `hypr-night-mode off` |
| No notifications | Do Not Disturb is on | `hypr-dnd status`, then `hypr-dnd off` |
| An alert has no sound | Bad path in `notification-sounds.json` | Open `notif-sounds` and assign again, or leave it empty to inherit |
| A widget is missing | It sits on another workspace or was removed | `Super + Shift + W`, then Add Widget; the gallery lists widgets per workspace |
| Binds do not respond or fire twice | Binds were added with `hyprctl eval` | `hyprctl reload` |
| The interface did not pick up a QML edit | QML error | `journalctl --user -u quickshell -n 8`; look for `Configuration Loaded` |
| Laptop never wakes from suspend | Suspend mode was set to `deep` | Hold the power button; remove `mem_sleep_default=deep` (see [power and idle](docs/systemd-services-reference.md#power-and-idle)) |
| Screen black in a fullscreen video | Auto HDR was switched back on | Keep `render.cm_auto_hdr = 0` |
| Laptop does not wake after a long sleep | It hibernated | Press the power button |
