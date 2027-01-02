# AGENTS.md — dotfiles (Arch + Hyprland + Quickshell, HUAWEI MateBook D16 FLMH-XX)

## Conventions

- **All system/distro UI text in English**: notifications, OSD titles/bodies,
  script output, labels, prompts. The user chats in Spanish, but everything
  the system shows must be English.
- Scripts live in `.local/bin/` (hypr-* convention) and get individually
  symlinked to `~/.local/bin/` by `install.sh`.
- Root-owned system config lives in `system/etc/` (zram, sysctl, udev,
  journald, reflector) and is applied by `system/install-system.sh`
  (sudo). `hwdb/` is the same idea for hwdb rules.
- Icons live in `.local/share/icons/` (same symlink mechanism).
- OSD notifications use notify-send with a fixed app name + hints:
  `string:x-canonical-private-synchronous:<key>` + `string:synchronous:<key>`
  + `-t 1200` + optional `int:value:<pct>` (see `hypr-volume`,
  `hypr-brightness`, `hypr-kbd-brightness`). mako is masked; Quickshell's
  NotificationOverlay is the notification server.
- Quickshell QML never hardcodes the home directory: use the `Paths`
  singleton from `theme/` (`Paths.icons`, `Paths.shellIcons`, `Paths.bin`,
  `Paths.sounds`, `Paths.home`).
- Use `/usr/lib/qt6/bin/qmllint`: plain `qmllint` here is the Qt 5 one and accepts
  almost anything.
- After editing QML, `qmllint` passing is not enough: check the journal for
  `Configuration Loaded` (`journalctl --user -u quickshell -n 8`). Inline
  `component X: ...` declarations do not load in this Quickshell build; use
  a separate file.
- Script tests: `python3 -m unittest discover -s .config/quickshell/scripts/tests -t .config/quickshell/scripts/tests`
- Tests of the shell's JavaScript: `QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input .config/quickshell/components/tests`
- `.github/lint.sh` checks the syntax of every script, Lua and QML file; CI runs it
  and both test suites on each push (`.github/workflows/checks.yml`).
- Hyprland config is **Lua**: `hypr/hyprland.lua`, binds via
  `hl.bind("KEY", hl.dsp.exec_cmd("..."))`.

## Hardware notes (MateBook D16 FLMH-XX)

- Dedicated voice key (above numpad) and F7 both toggle mic mute (stock).
  The voice key is routed by the firmware over EITHER the AT keyboard
  (scancode `0x74`) OR the WMI device — it alternates per press; the WMI
  leg can surface as `0x287` and/or `0x02b5`. hwdb maps `0x74` and
  `0x287` to `micmute`.
- `0x02b5` CANNOT be mapped via hwdb: the huawei-wmi sparse keymap has a
  fixed size (EVIOCSKEYCODE returns ENOSPC for new scancodes), so
  WMI-routed presses that only emit `0x02b5` are dead — journal keeps
  logging "Unknown key pressed, code: 0x02b5". Harmless.
- F7 emits BOTH atkbd `0xf7` AND WMI `0x287` on the same press, so `0xf7`
  is mapped to `reserved` — mapping both to `micmute` double-toggles
  (net zero = "key does nothing").
- **Firmware also toggles the codec/LED itself** (`platform::micmute` LED
  uses the `audio-micmute` trigger). If a key ever double-flips the real
  PipeWire mute (bind + firmware flip cancel out), bind it to
  `hypr-mic status` (read-only) instead of `toggle`.
- hwdb rules: `hwdb/99-huawei-tts.hwdb` (sudo install, see file header).
  **Deleting a hwdb rule does NOT clear the keycode already written to the
  kernel map** — stale mappings must be overwritten with a new rule (or a
  reboot). e.g. an old `0xf7->f21` survived until overwritten.
- **Hyprland bind pitfalls** (learned debugging this): `hl.bind` via
  `hyprctl eval` APPENDS — duplicates accumulate and `exec_cmd` args live
  in a shared interned table that gets cross-wired (F20 once dispatched
  hypr-mic's command). `hyprctl reload` DOES rebuild binds cleanly from
  the config file. `exec_raw` does not split args or use a shell.
- F-keys report via huawei-wmi 0x0380-0x0385 range (unknown codes).
- **Suspend must stay on s2idle.** `mem_sleep_default=deep` (S3) suspends
  but never resumes: screen stays off, fans run, only a hard power-off
  recovers it (5 of 5 deep suspends, vs 16 of 16 s2idle resumes in the
  journal). hypridle suspends after 20 min idle, so this looked like a
  freeze "after 20 minutes on the lock clock".
- **Hibernation resume is BROKEN on kernel 7.3.11** (MTL/i915): image writes
  fine to `nvme0n1p9` but resume hangs on a black screen — keyboard alive,
  only a hard reset recovers (0 successful restores in the journal, first
  seen 2026-12-30 after the Dec-25 kernel upgrade; same MTL/eDP cold-start
  family as the i915 PSR bugs upstream, candidate fix `i915.enable_psr=0`).
  **Workaround active:** `HibernateDelaySec=720h` in
  `system/etc/systemd/sleep.conf.d/` keeps the machine in s2idle. Revert to
  `40min` when a kernel resumes cleanly. Hibernate only through systemd
  (`systemctl hibernate`), never `rtcwake -m disk`: only systemd records
  where the image is. Waking from hibernation needs the power button.
- **Idle chain (owner's choice):** lock at 5 min, the lock clock stays lit
  for 30 min (no DPMS off), suspend at 35 min, hibernate leg effectively
  disabled (see above).
- **Never auto-switch the panel to HDR** (`render.cm_auto_hdr = 0`): any
  fullscreen window flipped the eDP panel to HDR and it went black.
- No `kbd_backlight` in `/sys/class/leds` — keyboard backlight is
  firmware-controlled (EC ~15s auto-off, no OS knob; check BIOS).
- Mic OSD icons fixed white(on)/red(off) — user asked for non-dynamic
  colors.
