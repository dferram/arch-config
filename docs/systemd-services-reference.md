# systemd User Services Reference

This document lists every **user‑level systemd service** that is installed and enabled by the
dotfiles `install.sh`. All services are symlinked from
`~/Personal/dotfiles/.config/systemd/user/` to `~/.config/systemd/user/` and activated with
`systemctl --user ...`.

The services are categorised by function, and each entry includes:

* **Service file name** (as it appears in `~/.config/systemd/user/`).
* **Description** of what it does.
* **ExecStart** command (the script or binary launched).
* **Restart policy** (as defined in the unit file).
* **Enablement status** (whether `install.sh` enables it via `WantedBy=default.target`).
* **Convention / notes** (referencing `docs/conventions.md` and `docs/hardware.md` where relevant).

---

## 1. Battery & Idle Management

| Service file | Description | ExecStart | Restart | Enabled |
|---|---|---|---|---|
| `hypr-battery-alert.service` | Monitors battery level and sends OSD notifications at 10 % and 5 % remaining. | `/home/ferram/.local/bin/hypr-battery-alert daemon` | `always` with `RestartSec=5` | Yes (via `WantedBy=default.target`). |
| `hypr-reminders.service` | Runs the `hypr-reminders` daemon; shows reminder notifications at user‑defined times. | `/home/ferram/.local/bin/hypr-reminders` | `always` with `RestartSec=5` | Yes. |

## 2. Audio & Hardware Handling

| Service file | Description | ExecStart | Restart | Enabled |
|---|---|---|---|---|
| `headphone-jack-autoswitch.service` | Watches ALSA/JACK events and automatically routes audio between internal speakers, headphones, and Bluetooth sinks. | `/home/ferram/.local/bin/headphone-jack-autoswitch` | `always` with `RestartSec=5` | Yes. |
| `intel-sof-drc.service` | Enables Intel Smart Sound Technology (SOF) DRC (dynamic range control) for improved audio quality on the MateBook. | `/usr/bin/amixer -c 0 cset numid=36 on` | none (one‑shot) | Yes – MateBook‑specific; safe to remove on non‑SOF hardware. |

## 3. QuickShell & UI

| Service file | Description | ExecStart | Restart | Enabled |
|---|---|---|---|---|
| `quickshell.service` | The main QuickShell status bar compositor. Renders the liquid‑glass top bar, handles widget updates, and acts as the notification server (replacing mako). | `/usr/bin/quickshell` | `always` with `RestartSec=3` | Yes – **essential**; the whole UI depends on it (`WantedBy=graphical-session.target`). |

## 4. Miscellaneous / Utility

| Service file | Description | ExecStart | Restart | Enabled |
|---|---|---|---|---|
| `sound-fix.service` | Unmutes ALSA outputs, sets hardware gain to 100 %, and disables Auto‑Mute at session start. | `/usr/bin/amixer -c 0 sset "Auto-Mute Mode" Disabled` + `sset "Headphone"/"Speaker"/"Master" unmute 100%` | none (one‑shot) | Yes (run at session start). |
| `wifi-guard.service` | Guards the Wi‑Fi connection: if the link drops, it attempts reconnection. | `%h/.local/bin/wifi-guard.sh` (shell script) | `always` | Yes (especially for laptop users). |
| `hypr-screentime.service` | Zero‑overhead screen‑time tracker; feeds `DesktopScreenTimeWidget` and `hypr-screentime-gui`. | `/home/ferram/.local/bin/hypr-screentime` | `always` with `RestartSec=3` | Yes (`WantedBy=graphical-session.target`). |

---

## 5. How to Manage These Services

### 5.1 Enable / Disable a Service

```bash
# Enable (create symlink + start)
systemctl --user enable <service-name>.service

# Disable (remove symlink, do not stop)
systemctl --user disable <service-name>.service

# Start immediately (without enabling)
systemctl --user start <service-name>.service

# Stop
systemctl --user stop <service-name>.service

# View status
systemctl --user status <service-name>.service
```

### 5.2 View Logs

```bash
journalctl --user -u <service-name>.service -n 8
# Example:
journalctl --user -u hypr-battery-alert.service -n 8
# → INFO: Battery at 15%
```

### 5.3 Customising ExecStart

If you need to change the command a service runs, edit the corresponding file in
`~/Personal/dotfiles/.config/systemd/user/` and reload:

```bash
systemctl --user daemon-reload
systemctl --user restart <service-name>.service
```

---

## 6. Known Behaviours & Pitfalls

| Service | Note |
|---|---|
| `hypr-battery-alert` | The daemon respects the `hypr-battery-alert` hwdb scancode mapping; if you change the battery‑threshold percentages, edit the Python script (`hypr-battery-alert`) and restart the service. |
| `headphone-jack-autoswitch` | On the Huawei MateBook D16, the script also toggles the `platform::micmute` LED (see `hardware.md`). If you experience stale mute state, run `pactl set-default-sink` manually after headphone plug/unplug. |
| `wifi-guard` | Designed for setups where the Wi‑Fi interface may be disabled by the kernel firmware; if you never experience disconnects, you may safely disable it. |
| `quickshell.service` | **Do not** run two instances simultaneously. If you must debug, use `systemctl --user stop quickshell.service` first, then `systemctl --user start quickshell.service`. After any QML change, always `systemctl --user restart quickshell.service` and verify `journalctl --user -u quickshell.service -n 8` shows `INFO: Configuration Loaded`. |
| `intel-sof-drc.service` | Only present on systems with Intel SOF support. On AMD/ARM laptops the unit file does nothing; removing it avoids unnecessary startup overhead. |

---

## 7. Quick Checklist after Adding/Removing a Service

1. Edit the `.service` file (or the underlying script) in `~/Personal/dotfiles/.config/systemd/user/`.
2. Run `systemctl --user daemon-reload`.
3. Enable/disable/restart as needed:
   ```bash
   systemctl --user enable --now <service-name>.service
   ```
4. Verify:
   ```bash
   systemctl --user is-enabled <service-name>.service
   # → enabled
   journalctl --user -u <service-name>.service -n 8
   # → relevant INFO line
   ```
5. If the service is a daemon (e.g., `hypr-battery-alert`), send it a SIGHUP to reload config:
   ```bash
   kill -SIGHUP $(systemctl --user pid <service-name>.service)
   ```

---
*Reference generated from `~/Personal/dotfiles/.config/systemd/user/` on 2026-12-07.*
*For the raw unit files, see `~/Personal/dotfiles/.config/systemd/user/`.*
