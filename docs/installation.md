# Installation

Two scripts install the configuration. `install.sh` links user files into the
home directory and needs no root. `system/install-system.sh` applies system
settings and needs `sudo`.

The repo is expected at `~/Personal/dotfiles`: several scripts and Hyprland binds
use that path or `/home/ferram/.local/bin` literally (`settings`, `notif-sounds`,
`desktop-widgets`, the keyboard backlight binds).

## What the configuration calls

There is no package list in the repo. These are the programs the configs and
scripts run, grouped by where they are used:

| Area | Commands |
|---|---|
| Session | `Hyprland`, `quickshell` (`qs`), `hyprpaper`, `hypridle`, `hyprlock`, `hyprsunset`, `hyprpolkitagent`, `wl-clip-persist` |
| Applications bound to keys | `kitty`, `chromium`, `dolphin`, `spotify`, `btop` |
| Scripts | `python3`, `grim`, `slurp`, `swappy`, `wf-recorder`, `jq`, `wl-copy` / `wl-paste`, `cliphist`, `rofi`, `playerctl`, `ffmpeg`, `zenity`, `notify-send`, `pw-play`, `nmcli`, `powerprofilesctl`, `checkupdates`, `gh`, `efibootmgr` |
| Shell | `starship`, `fzf`, `eza`, `bat`, `zoxide`, `fd`, `rg`, `nvim`, `bsdtar` |
| System script | `pacman`, `grub-mkconfig`, `powertop`, `pkgfile` |

`spectrum.py` needs the Python `numpy` module, and `hypr-screentime-gui` needs
PyGObject with GTK 3 and WebKit2.

## 1. Clone

```bash
git clone https://github.com/dferram/arch-config.git ~/Personal/dotfiles
cd ~/Personal/dotfiles
```

## 2. `install.sh`

```bash
./install.sh
```

The script creates symlinks from the home directory into the repo. For each
target it does one of three things: skips it when the link is already correct;
moves an existing file or link to `~/.dotfiles_backup/<YYYYMMDD_HHMMSS>/` and then
links; or just links.

| Step | Links |
|---|---|
| Shell and git | `.bashrc`, `.gitconfig`, and `.gitconfig-local` when it exists |
| Config directories | `hypr`, `quickshell`, `mako`, `kitty`, `fastfetch`, `pipewire`, `cava` under `~/.config/`, each as one directory link |
| Single files | `~/.config/starship.toml`, `~/.config/kdeglobals` |
| User services | Each `.config/systemd/user/*.service` into `~/.config/systemd/user/` |
| Scripts | Each executable file in `.local/bin/` into `~/.local/bin/`; non-executable files are skipped with a message |
| Check | Warns about any repo script that is not linked, or prints "All repo scripts are linked in ~/.local/bin." |
| Icons | Each file in `.local/share/icons/` into `~/.local/share/icons/`; then each file in `.config/quickshell/icons/` that is not there yet |

Because `~/.config/hypr` and `~/.config/quickshell` are links to the repo, an edit
in either place is the same edit.

What `install.sh` does not do:

- It does not link `.config/environment.d/qt.conf`.
- It does not enable or start the user services.
- It does not install packages or sounds. The sound files referenced in
  `notification-sounds.json` live in `~/.local/share/sounds/`, outside the repo.

## 3. Enable the user services

```bash
systemctl --user daemon-reload
systemctl --user enable --now hypr-battery-alert hypr-reminders hypr-screentime \
    headphone-jack-autoswitch wifi-guard sound-fix intel-sof-drc
systemctl --user enable quickshell
```

Hyprland starts `quickshell`, `hyprpaper`, `hyprpolkitagent` and `hypridle` at
login. See [systemd-services-reference.md](systemd-services-reference.md).

## 4. `system/install-system.sh`

```bash
./system/install-system.sh
```

It installs the files under `system/etc/` to `/etc`, changes GRUB, fstab,
`pacman.conf` and `makepkg.conf`, and enables a few system units. The full list
is in
[systemd-services-reference.md](systemd-services-reference.md#system-configuration).
Read it before running: the script edits `/etc/default/grub` and `/etc/fstab`.

It keeps suspend on s2idle.

## 5. Keyboard hwdb

```bash
sudo cp hwdb/99-huawei-tts.hwdb /etc/udev/hwdb.d/
sudo systemd-hwdb update
sudo udevadm trigger --sysname-match="event*"
```

See [hardware.md](hardware.md#keyboard).

## 6. First login

1. Start Hyprland. The bar, widgets and notifications come from Quickshell.
2. Check the shell loaded: `journalctl --user -u quickshell -n 8` should show
   `Configuration Loaded`.
3. Set a wallpaper: `hypr-wallpaper <image>`. This creates the generated accent
   files (`~/.config/hypr/accent.lua`, `~/.cache/quickshell-palette.json`,
   `~/.cache/starship-accent.toml`, `~/.cache/fzf-accent.sh`). Until then the
   defaults in the tracked files apply.
4. Open Settings with `Super + comma` and the command palette with `Super + H`.

## Updating

`git pull`, then run `./install.sh` again when files were added. Quickshell
reloads QML on change; `hyprctl reload` reloads Hyprland.

## Removing

Delete the symlinks and restore files from `~/.dotfiles_backup/<timestamp>/`.
`install-system.sh` has no uninstall step.
