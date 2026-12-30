# dotfiles: Arch Linux + Hyprland + Quickshell

A personal desktop for a HUAWEI MateBook D16 (FLMH-XX), kept as dotfiles. Arch
Linux is the base, Hyprland is the compositor and is configured in Lua, and a
Quickshell shell written in QML draws everything else: the bar, desktop
widgets, lock screen, notifications, OSD, launcher and settings.

## Two skins

The shell has two skins, Retro and Glass. Every feature exists in both.

| Skin | Modes | Look |
|---|---|---|
| Retro | Light and Dark | iOS 6 and Mac OS X: a full-width glossy navigation bar, grouped cards, pinstripes, metal buttons, ON/OFF switches. |
| Glass | Dark only | Smoked glass: floating bar islands and translucent panels over a blurred wallpaper, with an accent taken from the wallpaper. |

Switch in Settings → Appearance (`Super + comma`), with the widget edit bar
(`Super + Shift + W`) or
`qs ipc call theme setTheme retro|glass`. The rules are in
[`.config/quickshell/DESIGN.md`](.config/quickshell/DESIGN.md), summarised in
[docs/design.md](docs/design.md).

## Features

| Area | What there is |
|---|---|
| Bar | Arch host badge, workspaces with app, brand and hero emblems, media pill, clock, CPU/RAM, storage, Bluetooth, Wi-Fi, battery. Each opens a popup on hover. |
| Clock popup | Six pages: Today, Calendar with reminders, Timers, Weather, GitHub, AI Agents. |
| Desktop widgets | A 6 × 4 grid per workspace with 30 widget types plus any number of photo widgets: clock, weather, now playing, notes, reminders, agenda, GitHub, CI, deployed sites, system health, git repos, dev ports, AI agents and usage, markets, F1, NBA, countdowns and more. An edit mode moves, resizes, adds and removes them. |
| Lock screen | Quickshell session lock with a glass or flip clock in 24 styles, password panel, now-playing line, cover art backdrop for Spotify and Stremio, optional blur. `hyprlock` is the fallback. |
| Notifications and OSD | Quickshell is the notification server, with per-category sounds and Do Not Disturb. Volume, brightness, microphone, Caps Lock and night light show a Mac OS X style bezel. |
| Launcher | `Super + R`: applications, arithmetic, and web search prefixes. |
| Settings | `Super + comma`: wallpaper and slideshow, displays, sounds, night light, power profile, lock clock. |
| Wallpaper accent | `hypr-wallpaper` takes an accent from the wallpaper and applies it to the shell, window borders, the Starship prompt and fzf through generated, untracked files. |
| Seasons | Christmas decoration from December 1 to 25 and a gold New Year look from December 26 to January 6. |
| Command palette | `Super + H` opens `cmds`, a searchable list of keybinds and commands. |
| Power | Lock at 5 minutes idle, lock clock lit for 30 minutes, suspend at 35 minutes, hibernate 40 minutes later. Suspend stays on s2idle. |
| Terminal | Bash with Starship, fzf, zoxide, eza and bat; kitty. |

The complete inventories are in
[docs/quickshell-widget-catalog.md](docs/quickshell-widget-catalog.md),
[docs/hyprland-configuration.md](docs/hyprland-configuration.md) and
[docs/scripts-reference.md](docs/scripts-reference.md).

## Where things live

| Path | Contents |
|---|---|
| `.config/hypr/` | Hyprland (`hyprland.lua`), `hypridle.conf`, `hyprlock.conf`, sound maps. |
| `.config/quickshell/` | The shell: `shell.qml`, `components/`, `theme/`, `scripts/`, `icons/`, `assets/`, and `DESIGN.md`. |
| `.local/bin/` | User scripts (`hypr-*`, `cmds`, `settings`, `lock-screen`, …). |
| `.config/systemd/user/` | User services. |
| `system/` | Root-owned configuration and `install-system.sh`. |
| `hwdb/` | Keyboard mapping for the MateBook. |
| `.bashrc`, `.blerc`, `.config/starship.toml`, `.config/kitty/` | Terminal setup. |
| `docs/` | Documentation. |

[SYSTEM-MAP.md](SYSTEM-MAP.md) is the full map, with state files and a
troubleshooting table.

## Install

```bash
git clone https://github.com/dferram/arch-config.git ~/Personal/dotfiles
cd ~/Personal/dotfiles
./install.sh                    # symlinks into $HOME, backs up what it replaces
./system/install-system.sh      # optional, sudo: zram, sysctl, sleep, lid, power
```

`install.sh` links the config directories, scripts, icons and user services and
moves anything it replaces to `~/.dotfiles_backup/<timestamp>/`. The system script
edits `/etc`; read [docs/installation.md](docs/installation.md) before running it.
The repo is expected at `~/Personal/dotfiles`.

## Documentation

| Page | Covers |
|---|---|
| [docs/README.md](docs/README.md) | Index of the documentation. |
| [docs/installation.md](docs/installation.md) | Both install scripts, step by step. |
| [docs/design.md](docs/design.md) | Skins, tokens, shared chrome, palette, seasons. |
| [docs/quickshell-widget-catalog.md](docs/quickshell-widget-catalog.md) | Shell functions, widgets, lock screen, IPC, every component. |
| [docs/scripts-reference.md](docs/scripts-reference.md) | Every script with its arguments; tests. |
| [docs/hyprland-configuration.md](docs/hyprland-configuration.md) | Keybinds, rules, render settings, pitfalls. |
| [docs/systemd-services-reference.md](docs/systemd-services-reference.md) | Services, system files, power and idle. |
| [docs/hardware.md](docs/hardware.md) | MateBook D16 quirks. |
| [docs/shell-configuration.md](docs/shell-configuration.md) | Bash, Starship, fzf, kitty. |
| [docs/conventions.md](docs/conventions.md) | Rules for changes. |
| [SYSTEM-MAP.md](SYSTEM-MAP.md) | Directory map, state files, troubleshooting. |
| [AGENTS.md](AGENTS.md) | Conventions and hardware notes for coding agents. |
