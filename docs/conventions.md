# Conventions

Rules for changing this repo. The working copy for agents is
[`AGENTS.md`](../AGENTS.md); this page restates it with pointers into the docs.

## Language

Everything the system shows is in English: notifications, OSD titles and bodies,
script output, labels and prompts.

## Where things go

| Kind | Location | Installed by |
|---|---|---|
| User scripts | `.local/bin/`, named `hypr-*` when they belong to the desktop | `install.sh`, one symlink per script |
| Icons | `.local/share/icons/` | `install.sh`, one symlink per file |
| Shell QML | `.config/quickshell/` | `install.sh`, directory symlink |
| Shell helpers | `.config/quickshell/scripts/` | with the directory above |
| Hyprland | `.config/hypr/` | `install.sh`, directory symlink |
| User services | `.config/systemd/user/` | `install.sh`, one symlink per unit |
| Root-owned config | `system/etc/` | `system/install-system.sh` (sudo) |
| hwdb rules | `hwdb/` | by hand (sudo); see [hardware.md](hardware.md#keyboard) |

Generated files are not tracked: `.config/hypr/accent.lua`,
`.config/hypr/hyprpaper.conf`, and everything under `~/.cache`. A script that
needs to change a colour or a setting at runtime writes a generated file that a
tracked config includes; it does not rewrite the tracked config.

## OSD notifications

OSD feedback goes through `notify-send` with a fixed app name and these hints:

```
-t 1200
-h string:x-canonical-private-synchronous:<key>
-h string:synchronous:<key>
-h int:value:<pct>        # optional, for levels
```

`hypr-volume`, `hypr-brightness` and `hypr-kbd-brightness` are the reference
implementations. Quickshell's `NotificationOverlay` is the notification server and
turns these into the OSD. mako is masked.

The microphone OSD icon is white when the microphone is on and red when it is
muted, in both skins; these colours are fixed on purpose.

## Quickshell QML

- Read [`DESIGN.md`](../.config/quickshell/DESIGN.md) before touching QML. A
  summary is in [design.md](design.md).
- Every feature needs a Retro version and a Glass version, checked in Retro
  Light, Retro Dark and Glass.
- Never hardcode the home directory. Use the `Paths` singleton from `theme/`:
  `Paths.icons`, `Paths.shellIcons`, `Paths.bin`, `Paths.sounds`, `Paths.home`.
- Inline `component X: …` declarations do not load in this Quickshell build. Use
  a separate file.
- `qmllint` passing is not enough. After a change, check the journal for
  `Configuration Loaded`:

  ```bash
  journalctl --user -u quickshell -n 8
  ```

## Hyprland

- The config is Lua: `.config/hypr/hyprland.lua`. Binds are
  `hl.bind("KEY", hl.dsp.exec_cmd("..."))`.
- `hl.bind` through `hyprctl eval` appends, so duplicates pile up and `exec_cmd`
  arguments can get cross-wired. `hyprctl reload` rebuilds the binds from the
  file.
- `exec_raw` does not split arguments and does not use a shell.
- Keep `render.cm_auto_hdr = 0`.

More in [hyprland-configuration.md](hyprland-configuration.md#pitfalls).

## Power

Suspend stays on s2idle. Hibernate through systemd only. See
[systemd-services-reference.md](systemd-services-reference.md#power-and-idle).

## Tests

The Python helpers of the shell have unit tests:

```bash
python3 -m unittest discover -s .config/quickshell/scripts/tests -t .config/quickshell/scripts/tests
```

The JavaScript of the widgets has its own:

```bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input .config/quickshell/components/tests
```

## Documentation

When a script, bind, widget or setting changes, update the page that lists it:

| Change | Page |
|---|---|
| Keybind, window rule, Hyprland setting | [hyprland-configuration.md](hyprland-configuration.md), and the list inside `cmds` |
| Script or its arguments | [scripts-reference.md](scripts-reference.md) |
| Widget, popup, IPC function, QML component | [quickshell-widget-catalog.md](quickshell-widget-catalog.md) |
| Look | `DESIGN.md` first, then [design.md](design.md) |
| Service, system file, idle or sleep | [systemd-services-reference.md](systemd-services-reference.md) |
| Directory layout | [SYSTEM-MAP.md](../SYSTEM-MAP.md) |
