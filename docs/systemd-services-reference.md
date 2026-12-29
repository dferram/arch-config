# Services, power and idle

This page covers the user services in
[`.config/systemd/user/`](../.config/systemd/user), the system configuration in
[`system/`](../system), and how idle, suspend and hibernation fit together.

## User services

`install.sh` links every `*.service` file into `~/.config/systemd/user/`. It does
not enable or start them; do that with `systemctl --user enable --now <unit>`.

| Unit | Runs | Restart | Wanted by |
|---|---|---|---|
| `quickshell.service` | `/usr/bin/quickshell`: the whole shell, including the notification server. `PartOf` and `Requires` `graphical-session.target`, needs `WAYLAND_DISPLAY`, start limit 8 in 60 s. | `always`, 3 s | `graphical-session.target` |
| `hypr-battery-alert.service` | `hypr-battery-alert daemon`: alerts at 10 % and 5 %, charger sounds. | `always`, 5 s | `default.target` |
| `hypr-reminders.service` | `hypr-reminders daemon`: reminder notifications. | `always`, 5 s | `default.target` |
| `hypr-screentime.service` | `hypr-screentime`: screen time tracker. Needs `WAYLAND_DISPLAY`. | `always`, 3 s | `graphical-session.target` |
| `headphone-jack-autoswitch.service` | `headphone-jack-autoswitch`: switches between headphones and speakers. Starts after PipeWire, WirePlumber and `filter-chain.service`. | `always`, 3 s | `default.target` |
| `wifi-guard.service` | `wifi-guard.sh`: roams to a better 5 GHz access point of the same network. | `always` | `default.target` |
| `sound-fix.service` | One shot: `amixer` disables Auto-Mute Mode, unmutes Headphone, Speaker and Master, and sets Speaker and Master to 100 %. | none | `default.target` |
| `intel-sof-drc.service` | One shot: `amixer -c 0 cset numid=36 on` (hardware DRC of the Intel SOF codec). | none | `default.target` |

Hyprland also starts four units at login (`hyprland.lua`, `hyprland.start`):
`hyprpaper`, `quickshell`, `hyprpolkitagent` and `hypridle`. Only the
`quickshell` unit is in this repo.

The notification server is Quickshell (`NotificationOverlay.qml`). mako is masked;
`.config/mako/config` is still linked by `install.sh` but nothing uses it.

Useful commands:

```bash
systemctl --user status quickshell
journalctl --user -u quickshell -n 8      # expect "Configuration Loaded"
systemctl --user daemon-reload            # after editing a unit file
```

## System configuration

`system/install-system.sh` applies the root-owned configuration. It needs `sudo`,
is written to be re-run safely, and is separate from `install.sh`.

### Files it installs

| Source under `system/etc/` | Installed to | Effect |
|---|---|---|
| `systemd/zram-generator.conf` | `/etc/systemd/zram-generator.conf` | zram swap, `min(ram / 2, 8192)` MB, zstd, priority 100. |
| `sysctl.d/99-swappiness.conf` | `/etc/sysctl.d/` | `vm.swappiness=100`, `vm.page-cluster=0`, `vm.watermark_boost_factor=0`, `vm.max_map_count=1048576`. |
| `systemd/journald.conf.d/99-settings.conf` | `/etc/systemd/journald.conf.d/` | Journal capped at 200M, 50M per file. |
| `systemd/sleep.conf.d/10-suspend-then-hibernate.conf` | `/etc/systemd/sleep.conf.d/` | `HibernateDelaySec=40min`. |
| `systemd/logind.conf.d/10-lid.conf` | `/etc/systemd/logind.conf.d/` | Lid close runs `suspend-then-hibernate`, on battery and on external power. |
| `udev/rules.d/99-power-profile.rules` | `/etc/udev/rules.d/` | Charger plugged in → `powerprofilesctl set balanced`; on battery → `power-saver`. |
| `xdg/reflector/reflector.conf` | `/etc/xdg/reflector/` | Mirrors from Mexico and the United States, HTTPS, synced in the last 12 h, the 10 fastest of the 20 most recent. |
| `systemd/system/reflector.service.d/10-retry.conf` | `/etc/systemd/system/reflector.service.d/` | Retries every 2 minutes, up to 6 starts in 30 minutes, when the refresh runs before the network is up. |
| `systemd/system/pkgfile-update.service.d/10-retry.conf` | `/etc/systemd/system/pkgfile-update.service.d/` | The same retries for the `pkgfile` database. |
| `default/earlyoom` | `/etc/default/` | `earlyoom` ends the largest single process below 5 % available RAM and 60 % free swap (zram full), browsers and Node first; Hyprland, Quickshell, kitty and audio are avoided. |
| `modules-load.d/ntsync.conf` | `/etc/modules-load.d/` | Loads the `ntsync` module (Wine/Proton). |
| `systemd/system/powertop-autotune.service` | `/etc/systemd/system/` | `powertop --auto-tune` once at boot. |
| `NetworkManager/conf.d/90-wifi-powersave.conf` | `/etc/NetworkManager/conf.d/` | `wifi.powersave=3` (enabled). |

### Other steps of the script

| Step | What it does |
|---|---|
| Packages | Installs `zram-generator`, `man-db`, `man-pages`, `pkgfile`, `powertop` with `pacman -S --needed`. |
| GRUB | Sets `GRUB_TIMEOUT=1` and regenerates `grub.cfg`. |
| fstab | Changes `relatime` to `noatime` on the ext4 root and remounts it. |
| pacman | Enables `VerbosePkgLists`. |
| makepkg | Sets `MAKEFLAGS="-j$(nproc)"`. |
| Suspend mode | Removes any `mem_sleep_default=` from the GRUB command line and writes `s2idle` to `/sys/power/mem_sleep`. |
| Activation | Reloads sysctl and udev, enables `fstrim.timer`, restarts journald and vacuums it to 200M, starts the zram device, enables `powertop-autotune.service` and `pkgfile-update.timer`, loads `ntsync`, reloads NetworkManager, updates the `pkgfile` database. |

The keyboard hwdb file is installed by hand; see
[hardware.md](hardware.md#keyboard).

## Power and idle

### Suspend stays on s2idle

Do not set `mem_sleep_default=deep`. On this laptop S3 ("deep") suspends but never
resumes: the screen stays off, the fans run, and only a hard power-off recovers
it. `install-system.sh` removes the parameter if it finds it.

### Hibernation

Hibernation works. The image goes to the swap partition (`nvme0n1p9`, 18 GB), and
no `resume=` kernel parameter is needed with the systemd initramfs. Hibernate
through systemd (`systemctl hibernate`), never with `rtcwake -m disk`, because
only systemd records where the image is. Waking from hibernation needs the power
button.

Suspend drains the battery in s2idle and hibernation does not, so the system
suspends first and hibernates 40 minutes later (`suspend-then-hibernate`,
`HibernateDelaySec=40min`).

### Idle chain

Defined in [`.config/hypr/hypridle.conf`](../.config/hypr/hypridle.conf):

| After | Action |
|---|---|
| 5 minutes idle | `loginctl lock-session`, which runs `lock_cmd` = `lock-screen`. |
| 5 to 35 minutes | The lock clock stays lit on purpose. There is no screen-off step. |
| 35 minutes idle (2100 s) | `systemctl suspend-then-hibernate`. |
| 40 minutes asleep | systemd hibernates. |

`before_sleep_cmd = loginctl lock-session` locks before any suspend.

What changes the chain:

- A fullscreen window inhibits idle (`fullscreen-inhibits-idle` in
  `hyprland.lua`), so a film is not locked or suspended.
- On the lock screen, the wallpaper-only view and a focused countdown hold the
  screen awake for at most 15 minutes (`LockContext.qml`).
- Settings → System → Auto-Lock on Idle stops or starts `hypridle`.

### Lid close

`logind` runs `suspend-then-hibernate` on lid close, on battery and on external
power (`system/etc/systemd/logind.conf.d/10-lid.conf`), the same path as the idle
timeout.

Hyprland also reacts to the lid switch: with the external monitor connected and
the session unlocked, `lid-workspace close` disables the laptop panel and moves
focus to workspace 1, and `lid-workspace open` restores it. See
[hyprland-configuration.md](hyprland-configuration.md#lid-switch).

### Power profile

The udev rule switches the profile when the charger is plugged or unplugged. A
manual choice (battery popup, Settings → System, or `powerprofilesctl set`) holds
until the next plug or unplug.
