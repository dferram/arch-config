# Documentation index

Reference for the dotfiles in this repo: Arch Linux, Hyprland with a Lua config,
and a Quickshell QML shell, on a HUAWEI MateBook D16. Start with the
[overview](../README.md) and the [system map](../SYSTEM-MAP.md).

| Page | Covers |
|---|---|
| [installation.md](installation.md) | `install.sh`, `system/install-system.sh`, the hwdb file, first login. |
| [design.md](design.md) | The two skins, tokens, the bar, shared Retro chrome, the wallpaper palette, seasons. Summary of [`DESIGN.md`](../.config/quickshell/DESIGN.md). |
| [quickshell-widget-catalog.md](quickshell-widget-catalog.md) | What the shell does: bar and popups, clock popup pages, desktop widgets, lock screen, notifications, OSD, launcher, settings, IPC targets, and every component file. |
| [scripts-reference.md](scripts-reference.md) | Every script in `.local/bin` and `.config/quickshell/scripts`, with arguments, and the unit tests. |
| [hyprland-configuration.md](hyprland-configuration.md) | `hyprland.lua`: every keybind and submap, window and layer rules, render settings, pitfalls. |
| [systemd-services-reference.md](systemd-services-reference.md) | User services, the system files installed by `install-system.sh`, suspend, hibernation, the idle chain, lid close. |
| [hardware.md](hardware.md) | MateBook D16 quirks: microphone keys and hwdb, keyboard backlight, HDR, audio, battery. |
| [shell-configuration.md](shell-configuration.md) | `.bashrc`, Starship, fzf, kitty, git. |
| [conventions.md](conventions.md) | Rules for changing the repo. |

## Finding something

| Question | Page |
|---|---|
| Which key does what? | [hyprland-configuration.md](hyprland-configuration.md#keybinds), or press `Super + H` |
| What does this script take as arguments? | [scripts-reference.md](scripts-reference.md) |
| Which file draws this part of the screen? | [quickshell-widget-catalog.md](quickshell-widget-catalog.md#component-index) |
| How do I talk to the running shell? | [quickshell-widget-catalog.md](quickshell-widget-catalog.md#ipc-targets) |
| Why did the laptop not wake up? | [systemd-services-reference.md](systemd-services-reference.md#power-and-idle) |
| Where is a setting stored? | [SYSTEM-MAP.md](../SYSTEM-MAP.md#state-and-generated-files) |

The code is the source of truth. When a page and the code disagree, fix the page.
