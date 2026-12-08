# Documentation Index

This directory contains the complete technical documentation for the Arch Linux dotfiles
repository (`~/Personal/dotfiles`). Each file is intended to serve as a permanent reference,
so that in 10 years (or after a fresh start) you can quickly locate any setting, script, or
widget without having to hunt through the raw source.

## Available Documentation

| File | Purpose |
|------|---------|
| `installation.md` | Step‑by‑step guide to clone, install, and post‑configure the dotfiles. |
| `design.md` | Visual design tokens, colour palettes, component patterns, and “hard don’ts”. |
| `hardware.md` | Huawei MateBook D16 FLMH‑XX specific notes (hwdb, key mappings, battery, audio). |
| `conventions.md` | System‑wide conventions: English UI, script locations, notification format, Hyprland binds. |
| `shell-configuration.md` | Full documentation of `~/.bashrc` aliases, functions, and workspace hooks. |
| `hyprland-configuration.md` | Exhaustive description of `hyprland.lua` sections (monitors, autostart, env, look, keybinds, window rules). |
| `quickshell-widget-catalog.md` | Inventory of every QML widget and component used by QuickShell, with purpose and design‑rule notes. |
| `scripts-reference.md` | Catalog of all scripts in `~/.local/bin/`, their arguments, output format, and conventions. |
| `systemd-services-reference.md` | Reference for all user systemd services, their commands, restart policies, and enablement status. |

## How to Use This Index

1. **Identify the area you want to modify or understand** (e.g., “change the volume OSD colour”, “add a new widget”, “debug a keybind”).
2. **Consult the relevant documentation file** from the table above.
3. **Follow the design‑rule guards** mentioned in `design.md` and `conventions.md` to keep visual consistency.
4. **Run the recommended validation commands** (usually `qmllint` + `systemctl --user restart quickshell.service`).
5. **Restart the affected service** and verify with `journalctl --user -u <service>.service -n 8`.

---

*Generated on 2026-12-07. For the raw repository, see `~/Personal/dotfiles/`.*
