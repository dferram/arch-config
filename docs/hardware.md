# Hardware notes: HUAWEI MateBook D16 (FLMH-XX)

Quirks of this laptop and how the configuration deals with them. The keyboard
scancode rules live in [`hwdb/99-huawei-tts.hwdb`](../hwdb/99-huawei-tts.hwdb).

## Keyboard

### Microphone keys

The dedicated voice key (above the numpad) and F7 both toggle microphone mute, as
in the stock firmware.

| Key | What the firmware sends | hwdb mapping |
|---|---|---|
| Voice key | Either AT keyboard scancode `0x74` or the WMI device, alternating per press. The WMI leg can appear as `0x287` and/or `0x02b5`. | `0x74` → `micmute`, `0x287` → `micmute` |
| F7 | Both atkbd `0xf7` and WMI `0x287` on the same press. | `0xf7` → `reserved`, so the press toggles once |

- `0x02b5` cannot be mapped. The huawei-wmi sparse keymap has a fixed size and
  `EVIOCSKEYCODE` returns `ENOSPC` for a new scancode. A press that only emits
  `0x02b5` does nothing, and the journal logs
  `Unknown key pressed, code: 0x02b5`. Harmless.
- Mapping both `0xf7` and `0x287` to `micmute` would toggle twice, so the key
  would seem dead.
- The firmware also toggles the codec and the LED itself (`platform::micmute`
  uses the `audio-micmute` trigger). If a key ever flips the real PipeWire mute
  twice, bind it to `hypr-mic status` (read-only) instead of `toggle`.
- The F-keys report through huawei-wmi codes `0x0380`–`0x0385`, which are
  unknown codes.

### Installing the hwdb file

Root is needed. From the header of the file:

```bash
sudo cp hwdb/99-huawei-tts.hwdb /etc/udev/hwdb.d/
sudo systemd-hwdb update
sudo udevadm trigger --sysname-match="event*"
```

Deleting a hwdb rule does not clear a keycode already written to the kernel
keymap. A stale mapping must be overwritten with a new rule, or it lasts until a
reboot. An old `0xf7 → f21` mapping survived that way.

### Keyboard backlight

There is no `kbd_backlight` entry in `/sys/class/leds`. The backlight is
controlled by the firmware (the EC switches it off after about 15 s) and the OS
has no control over it. `hypr-kbd-brightness` only shows the OSD and keeps its own
0 / 50 / 100 state.

### Media keys

The volume, microphone, brightness, keyboard backlight and playback keys are bound
in `hyprland.lua`; see
[hyprland-configuration.md](hyprland-configuration.md#audio-brightness-and-media).

## Display

- Never let Hyprland switch the panel to HDR automatically
  (`render.cm_auto_hdr = 0`). Any fullscreen window flipped the eDP panel to HDR
  and it went black.
- The laptop panel is `eDP-1` with workspaces 1–5; the external monitor is
  `HDMI-A-1` with workspaces 6–10. `hypr-display-manager` places the external
  monitor.
- With the lid shut and the external monitor connected, `lid-workspace` hands
  workspaces over to the external monitor. If that monitor is unplugged while the
  lid is shut, `hyprland.lua` re-enables `eDP-1`.
- `hypr-brightness` sets the panel backlight through systemd-logind, without
  root.

## Suspend and hibernation

- Suspend must stay on s2idle. `mem_sleep_default=deep` (S3) suspends and never
  resumes on this machine.
- Hibernation to the swap partition works; waking needs the power button.

The details, the idle chain and the lid behaviour are in
[systemd-services-reference.md](systemd-services-reference.md#power-and-idle).

## Audio

| Piece | Purpose |
|---|---|
| `.config/pipewire/pipewire.conf.d/10-rates.conf` | Default clock rate 48000 Hz; allowed 44100, 48000, 88200, 96000, 192000. |
| `.config/pipewire/filter-chain.conf.d/99-matebook-speaker-boost.conf` | "MateBook Speakers (Boosted)" sink: removes sub-bass under 105 Hz, adds +9 dB make-up gain, and limits at −0.8 dB. |
| `sound-fix.service` | Disables Auto-Mute Mode and unmutes the outputs at login. |
| `intel-sof-drc.service` | Switches on the hardware DRC control of the Intel SOF codec. |
| `headphone-jack-autoswitch` | Switches between headphones and speakers on jack, Bluetooth and USB events; `Super + F8` toggles by hand. |
| `hypr-volume` | Volume on a perceptual curve. |

## Battery and power

- `hypr-battery-alert` warns at 10 % and 5 % and plays a sound when the charger
  is plugged or unplugged. It reads `/sys/class/power_supply/BAT0` and `AC0`.
- The charge limit is fixed at 80 % (charging resumes below 70 %) through UPower's
  `EnableChargeThreshold`, which UPower remembers across boots. The
  firmware drops it on resume from sleep; `hypr-battery-alert` turns it back on. No part of the UI can raise it.
- The battery popup shows health, power rate and the charge limit
  (`scripts/battery-details.py`).
- A udev rule sets the power profile to balanced on the charger and power-saver
  on battery.
- `powertop --auto-tune` runs at boot, and Wi-Fi power save is enabled.

These system pieces are installed by `system/install-system.sh`.

## Wi-Fi

`wifi-guard.service` watches the gateway round-trip time and, when the link is
bad, moves to a 5 GHz access point of the same network with a clearly stronger
signal.

## Dual boot

`reboot-windows` reboots straight into Windows once, by setting `BootNext` with
`efibootmgr`. `install-system.sh` sets the GRUB menu timeout to 1 s.
