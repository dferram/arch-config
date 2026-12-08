# Hardware Integration Notes

This document records hardware‑specific configurations and known quirks for the Huawei MateBook
D16 model FLMH‑XX. It is intended for the maintainer and contributors who customise key mappings,
daemon behaviour, and system integration.

## 1. Keyboard Mappings (hwdb)

The kernel hardware database file `hwdb/99-huawei-tts.hwdb` must be installed with root privileges:

```bash
sudo cp hwdb/99-huawei-tts.hwdb /usr/share/hwdb/
sudo hwdb --update
```

### Known Mappings

- Scancode `0x74` and `0x287` are mapped to `micmute` via the `hwdb` rule.
- Scancode `0x02b5` **cannot** be mapped through `hwdb`: the Huawei WMI sparse keymap has a
  fixed size, and `EVIOCSKEYCODE` returns `ENOSPC` for new scancodes. Presses that only emit
  `0x02b5` are effectively dead; the journal logs `Unknown key pressed, code: 0x02b5` but this is
  harmless.
- The F7 key emits **both** AT keyboard scancode `0xf7` **and** WMI scancode `0x287` on the same
  press. Mapping both to `micmute` results in a double‑toggle that cancels out (net effect: key does
  nothing).
- The firmware itself toggles the codec/LED (`platform::micmute` LED uses the `audio-micmute`
  trigger). If a key ever double‑flips the real PipeWire mute (bind + firmware flip cancel out),
  bind it to `hypr-mic status` (read‑only) instead of `toggle`.

### Recommendations

- Do **not** delete a hwdb rule expecting the kernel map to clear; stale mappings persist until a
  new rule overwrites them or a reboot occurs. For example, an old `0xf7 → f21` mapping survived
  until it was explicitly overwritten.
- If the voice key (above numpad) or F7 must toggle microphone mute, use the `hypr-mic toggle`
  command and rely on the perceptual volume/mic scripts to handle the state.

## 2. Multimedia Keys

All F‑key and media‑key bindings are handled by scripts in `~/.local/bin/`. The following table
summarises the correspondence:

| Key | Script | Notes |
|-----|--------|-------|
| `XF86AudioRaiseVolume` | `hypr-volume up` | Perceptual volume curve; OSD feedback via `notify-send`. |
| `XF86AudioLowerVolume` | `hypr-volume down` | Same as above. |
| `XF86AudioMute` | `hypr-volume mute` | Toggles sink mute; OSD updates muted/unmuted state. |
| `XF86AudioMicMute` | `hypr-mic toggle` | Toggles microphone mute; OSD shows `Microphone Muted` / `Microphone Active`. |
| `XF86MonBrightnessUp` | `hypr-brightness up` | Adjusts display brightness; OSD with liquid‑glass styling. |
| `XF86MonBrightnessDown` | `hypr-brightness down` | Same as above. |
| `XF86KbdBrightnessUp` | `hypr-kbd-brightness up` | Keyboard backlight (firmware‑controlled; no OS knobs). |
| `XF86KbdBrightnessDown` | `hypr-kbd-brightness down` | Same as above. |
| `XF86KbdLightOnOff` | `hypr-kbd-brightness cycle` | Cycles through available states (if supported). |

## 3. Lid‑Workspace Switching

Scripts `lid-workspace close` and `lid-workspace open` manage the behaviour when the lid is
closed or opened while an external HDMI monitor is connected.

- **Clamshell + HDMI**: external monitor takes workspace 1.
- **Lid open**: return to the default workspace (usually 6).

Ensure the associated systemd services are enabled if you want these actions to occur automatically
at login.

## 4. Battery and Thermal Monitoring

- The `hypr-battery-alert` daemon (`systemd --user service`) monitors battery level and issues
  notifications at 10 % and 5 %.
- Battery sounds are configured via `battery_sounds_picker.qml`; the set of available WAV/OGA
  files lives in `~/.config/quickshell/assets/sounds/`.
- Scripts such as `battery-details.py` and `peripherals-status.py` provide programmatic access
  to battery health, charge rate, and temperature readings.

## 5. Audio Jack Auto‑Switching

The `headphone-jack-autoswitch` systemd user service watches for jack‑plug events and routes audio
between the internal speakers, headphones, and Bluetooth sinks. It is deployed via `install.sh`
and linked to `~/.config/systemd/user/headphone-jack-autoswitch.service`.

## 6. Telemetry (Optional)

A script named `hypr-telemetry` is present in `~/.local/bin/`. Its current purpose and data
collection scope should be reviewed before enabling it on privacy‑sensitive installations. If not
required, the script may be left unused or removed.

---

**Maintainer**: `dferram`

**Last reviewed**: 2026-12-07
