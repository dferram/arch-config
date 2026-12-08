# Conventions

This file summarises the coding and system conventions enforced across the dotfiles repository.
All contributors must adhere to these guidelines when adding or modifying scripts, QML, or Lua configuration.

## 1. System / UI Text

- **All system‑displayed text, notifications, OSD titles/bodies, and script output must be in English**.
  The user may chat in Spanish, but the operating system uses English exclusively.

## 2. Script Location

- Scripts that live in `~/.local/bin/` follow the `hypr-*` naming convention (e.g. `hypr-volume`,
  `hypr-mic`, `hypr-brightness`).
- Each script is individually symlinked to `~/.local/bin/` by `install.sh`.

## 3. Icon Placement

- Icons reside in `~/.local/share/icons/` and are symlinked from the repository by the same
  mechanism as scripts.

## 4. Notification Format

- Notifications use `notify-send` with a fixed app name and hints:
  - `-a <app_name>` (e.g. `Volume`, `Microphone`)
  - `-i <icon>` (symbolic icon name)
  - `-t 1200` (timeout in milliseconds)
  - `-h "string:x-canonical-private-synchronous:<key>"`
  - `-h "string:synchronous:<key>"`
  - Optional `-h "int:value:<pct>"` for volume/brightness percentages.
- mako is masked; QuickShell's `NotificationOverlay` serves as the notification server.

## 5. Hyprland Configuration (Lua)

- Hyprland config is written in Lua: `hypr/hyprland.lua`.
- Bindings are created via `hl.bind("KEY", hl.dsp.exec_cmd("..."))`.
- **Important**: `hl.bind` via `hyprctl eval` **appends** — duplicates accumulate. After editing
  the config, always run `hyprctl reload` to rebuild binds cleanly from the file.
- `exec_raw` does not split arguments or use a shell; prefer `exec_cmd` when passing multiple args.
- Do not rely on `exec_raw` for commands that require argument parsing.

## 6. Hardware Notes (MateBook D16 FLMH‑XX)

- Dedicated voice key (above numpad) and F7 both toggle microphone mute (stock firmware behaviour).
- The voice key is routed by the firmware over **either** the AT keyboard (scancode `0x74`) **or**
  the WMI device — it alternates per press; the WMI leg can surface as `0x287` and/or `0x02b5`.
  `hwdb` maps `0x74` and `0x287` to `micmute`.
- `0x02b5` **cannot** be mapped via `hwdb` (see hardware.md for details).
- F7 emits **both** AT scancode `0xf7` **and** WMI `0x287` on the same press; mapping both to
  `micmute` results in a double‑toggle that cancels out (net effect: key does nothing).
- Firmware also toggles the codec/LED itself (`platform::micmute` LED uses the `audio-micmute`
  trigger). If a key ever double‑flips the real PipeWire mute (bind + firmware flip cancel out),
  bind it to `hypr-mic status` (read‑only) instead of `toggle`.
- Keyboard backlight is firmware‑controlled (EC ~15 s auto‑off); no OS knob exists. Check BIOS for
  any available settings.

## 7. QML / QuickShell Guidelines

- Read `docs/design.md` before touching any QML file. All visual changes must work in the four
  theme/widget‑mode combinations described there.
- Enforce the design tokens (colours, radii, spacing) exactly as defined; do not introduce
  arbitrary colours or fonts.
- Run `qmllint <changed files>` before restarting the service; the command must exit with code 0.
- After saving QML changes, restart QuickShell:

  ```bash
  systemctl --user restart quickshell.service
  ```

- Verify the configuration loaded:

  ```bash
  journalctl --user -u quickshell.service -n 8
  # → INFO: Configuration Loaded
  ```

## 8. Installation Script Conventions

- `install.sh` uses a `create_symlink()` function that backs up existing files to
  `~/.dotfiles_backup/<timestamp>/` before overwriting.
- The script is idempotent: running it multiple times produces the same result, provided no
  manual changes conflict.
- All configuration directories under `~/.config/` that exist in the repo are symlinked
  automatically (currently: `hypr`, `quickshell`, `mako`, `kitty`, `fastfetch`, `pipewire`,
  `cava`).
- Systemd user services under `~/.config/systemd/user/` are linked if present.

## 9. Documentation Maintenance

- Whenever a new script, binding, or configuration option is added, update the relevant
  documentation file in `docs/` (installation, design, hardware, or conventions).
- Keep README, AGENTS.md, and DESIGN.md in sync with the current state of the repository.
