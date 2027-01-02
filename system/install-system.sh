#!/usr/bin/env bash
# install-system.sh — apply root-owned system configuration (one-time).
#
# What it does:
#   - installs zram-generator + enables an 8G zstd zram swap (prio 100)
#   - sysctl tuning: swappiness=100 (zram), page-cluster=0,
#     watermark_boost_factor=0, max_map_count for games
#   - journald capped at 200M + vacuums existing logs
#   - fstrim.timer enabled (weekly NVMe TRIM)
#   - hwdb rule: Huawei MateBook D16 mic mute key mapping
#   - reflector.conf restricted to nearby fast mirrors, retried when offline
#   - GRUB_TIMEOUT 5 -> 1 (menu still reachable by pressing a key)
#   - fstab: / remounted with noatime
#   - pacman.conf: VerbosePkgLists enabled
#
# Idempotent — safe to re-run. Requires sudo.

set -euo pipefail

SYS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

say()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m==> %s\033[0m\n' "$*"; }

install_cfg() {
    sudo install -Dm644 "$SYS_DIR/$1" "$2"
    echo "    installed $2"
}

# ---------------------------------------------------------------------------
say "Installing zram-generator, reflector, power-profiles-daemon"
sudo pacman -S --needed zram-generator reflector power-profiles-daemon

# ---------------------------------------------------------------------------
say "Installing versioned config files"
install_cfg etc/systemd/zram-generator.conf            /etc/systemd/zram-generator.conf
install_cfg etc/systemd/journald.conf.d/99-settings.conf /etc/systemd/journald.conf.d/99-settings.conf
install_cfg etc/systemd/sleep.conf.d/10-suspend-then-hibernate.conf /etc/systemd/sleep.conf.d/10-suspend-then-hibernate.conf
install_cfg etc/systemd/logind.conf.d/10-lid.conf        /etc/systemd/logind.conf.d/10-lid.conf
install_cfg etc/sysctl.d/99-swappiness.conf            /etc/sysctl.d/99-swappiness.conf
install_cfg etc/xdg/reflector/reflector.conf           /etc/xdg/reflector/reflector.conf
install_cfg etc/systemd/system/reflector.service.d/10-retry.conf /etc/systemd/system/reflector.service.d/10-retry.conf
sudo install -Dm644 "$SYS_DIR/../hwdb/99-huawei-tts.hwdb" /etc/udev/hwdb.d/99-huawei-tts.hwdb && sudo systemd-hwdb update && sudo udevadm trigger /dev/input/event* || true

# ---------------------------------------------------------------------------
say "GRUB timeout -> 1s"
if ! grep -q '^GRUB_TIMEOUT=1$' /etc/default/grub; then
    sudo sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=1/' /etc/default/grub
    sudo grub-mkconfig -o /boot/grub/grub.cfg
else
    echo "    already GRUB_TIMEOUT=1"
fi

# ---------------------------------------------------------------------------
say "fstab: / -> noatime"
sudo sed -i -E '/^[[:space:]]*[^#[:space:]]+[[:space:]]+\/[[:space:]]+ext4[[:space:]]/s/relatime/noatime/' /etc/fstab
grep -E "[[:space:]]/[[:space:]]+ext4" /etc/fstab
findmnt -no OPTIONS / | grep -qw noatime || sudo mount -o remount,noatime /

# ---------------------------------------------------------------------------
say "pacman.conf: VerbosePkgLists"
sudo sed -i 's/^#VerbosePkgLists/VerbosePkgLists/' /etc/pacman.conf

# ---------------------------------------------------------------------------
say "Reloading + activating"
sudo sysctl --system
sudo udevadm control --reload-rules
sudo systemctl daemon-reload
sudo systemctl enable --now fstrim.timer reflector.timer power-profiles-daemon.service
sudo systemctl restart systemd-journald
sudo journalctl --vacuum-size=200M
swapon --show | grep -q zram0 || sudo systemctl start systemd-zram-setup@zram0.service

# ===========================================================================
# ROUND 2 — usability & battery extras
# ===========================================================================

say "Installing man-db, man-pages, pkgfile, powertop"
sudo pacman -S --needed man-db man-pages pkgfile powertop

install_cfg etc/modules-load.d/ntsync.conf                 /etc/modules-load.d/ntsync.conf
install_cfg etc/systemd/system/powertop-autotune.service   /etc/systemd/system/powertop-autotune.service
install_cfg etc/systemd/system/pkgfile-update.service.d/10-retry.conf /etc/systemd/system/pkgfile-update.service.d/10-retry.conf
install_cfg etc/NetworkManager/conf.d/90-wifi-powersave.conf /etc/NetworkManager/conf.d/90-wifi-powersave.conf

# ---------------------------------------------------------------------------
say "makepkg.conf: parallel AUR builds (-j$(nproc))"
if ! grep -qx 'MAKEFLAGS="-j$(nproc)"' /etc/makepkg.conf; then
    sudo sed -i -E 's/^#?MAKEFLAGS=.*/MAKEFLAGS="-j$(nproc)"/' /etc/makepkg.conf
else
    echo "    already set"
fi

# ---------------------------------------------------------------------------
# S3 ("deep") never resumes on this MateBook: every deep suspend ended in a
# hard power-off, while s2idle (the kernel default here) resumed every time.
say "Kernel: suspend stays on s2idle (deep sleep does not resume on this laptop)"
if grep -q mem_sleep_default /etc/default/grub; then
    sudo sed -i 's/ *mem_sleep_default=[a-z0-9]*//' /etc/default/grub
    sudo grub-mkconfig -o /boot/grub/grub.cfg
    echo s2idle | sudo tee /sys/power/mem_sleep >/dev/null
else
    echo "    already on the default"
fi

# ---------------------------------------------------------------------------
say "earlyoom: end one process before the RAM runs out"
sudo pacman -S --needed earlyoom
install_cfg etc/default/earlyoom                           /etc/default/earlyoom
sudo systemctl enable earlyoom.service
sudo systemctl restart earlyoom.service

say "kernel cmdline: i915.enable_psr=0 (MTL suspend/hibernate black-screen workaround)"
install_cfg etc/default/grub                               /etc/default/grub
sudo grub-mkconfig -o /boot/grub/grub.cfg

# ---------------------------------------------------------------------------
say "Activating round 2"
sudo systemctl daemon-reload
sudo systemctl enable --now powertop-autotune.service
sudo powertop --auto-tune || true
sudo modprobe ntsync || true
sudo nmcli general reload || true
# Build pkgfile's database now, keep it fresh weekly via the timer
sudo systemctl enable --now pkgfile-update.timer 2>/dev/null || true
sudo pkgfile --update || true

say "Done. Verify with: swapon --show | free -h | findmnt -o OPTIONS /"
warn "GRUB menu now shows for 1s — press any key during that second to stop it (Windows entry still available)."
