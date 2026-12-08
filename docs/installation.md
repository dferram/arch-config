# Installation Guide

This document describes the steps required to install and configure the Arch Linux dotfiles
included in this repository. Follow the steps in the order presented.

## Prerequisites

- A functioning Arch Linux installation (or an Arch‑based distribution such as EndeavourOS,
  System76 POP!_OS, or ArcoLinux).
- Access to a terminal with `sudo` privileges.
- An active internet connection for package installation.

## Dependencies

Install the required system packages before running the installation script:

```bash
sudo pacman -S git eza bat zoxide fzf mako kitty

# Desktop stack (compositor, wallpaper, idle/lock, auth agent, helpers)
sudo pacman -S hyprland hyprpaper hypridle hyprlock hyprpolkitagent \
    wl-clip-persist fd ripgrep btop dolphin playerctl
```

If you intend to use AUR‑helper tools (e.g., `yay` or `paru`) for additional applications,
install them first:

```bash
yay -S quickshell lazydocker dust
```

## Repository Cloning

Clone the repository into your personal directory:

```bash
git clone https://github.com/dferram/arch-config.git ~/Personal/dotfiles
```

Change to the newly created directory:

```bash
cd ~/Personal/dotfiles
```

## Make the Installation Script Executable

```bash
chmod +x install.sh
```

## Run the Installation Script

The `install.sh` script performs the following actions:

- Creates symbolic links from the repository to your home directory.
- Backs up any existing configuration files to `~/.dotfiles_backup/<timestamp>/`.
- Installs configuration for `~/.bashrc`, `~/.gitconfig`, and all directories under `~/.config/`.
- Links custom scripts in `~/.local/bin/` and icons in `~/.local/share/icons/`.
- Sets up systemd user services where applicable.

Execute the script:

```bash
./install.sh
```

You should see output similar to:

```
Starting dotfiles installation process...
Creating symlink: /home/username/.bashrc -> /home/username/Personal/dotfiles/.bashrc
Creating symlink: /home/username/.config/hypr -> /home/username/Personal/dotfiles/.config/hypr
...
Installation complete.
All system configurations and developer tools are now linked.
```

## Post‑Installation Configuration

1. Reload the bash configuration to activate aliases and environment variables:

   ```bash
   source ~/.bashrc
   ```

2. If you are using Hyprland, reload the compositor to apply any changes to the window
   manager configuration:

   ```bash
   hyprctl reload
   ```

3. Restart the QuickShell status bar to load the new theme:

   ```bash
   systemctl --user restart quickshell.service
   ```

4. Verify that the services are active:

   ```bash
   systemctl --user is-active quickshell.service
   # → active
   journalctl --user -u quickshell.service -n 8
   # → INFO: Configuration Loaded
   ```

## Troubleshooting

- **Symlink conflicts**: If a file already exists and is not the expected symlink, the
  installation script will move it to `~/.dotfiles_backup/<timestamp>/` before creating
  the new link.
- **Missing packages**: If a command such as `eza` or `bat` is not found, install it
  via `pacman` or your AUR helper before re‑running `install.sh`.
- **Hyprland bind issues**: Modifying `hypr/hyprland.lua` may cause duplicate binds if
  `hl.bind` is used without reloading. Always run `hyprctl reload` after editing the
  Lua configuration.
