# Arch Linux System Configuration

This repository contains personal system configuration files (dotfiles) for Arch Linux. The configurations are designed to optimize terminal workflow, improve visibility, and integrate modern command-line utilities.

## Core Components

The repository tracks the full desktop environment, system daemons, and developer workflow:

- **Shell Configuration (`~/.bashrc`)**: Aliases, modern CLI tools (`eza`, `bat`, `zoxide`, `fzf`), and a custom prompt with Git status tracking.
- **Window Management (`~/.config/hypr/`)**: Complete Hyprland setup including display configurations, workspace bindings, and floating rules for utilities such as `wifi-manager` and `blueman-manager`.
- **Desktop Status Bar (`~/.config/quickshell/`)**: Custom status bar featuring liquid glass styling, dynamic workspaces, media controls, and reactive widgets for battery, audio, and network.
- **Notification Engine (`~/.config/quickshell/`)**: QuickShell's `NotificationOverlay` is the notification server (mako is masked). Legacy mako styling remains under `~/.config/mako/`.
- **System Daemons (`~/.config/systemd/user/`)**: Background services for battery alerts, calendar reminders, and audio jack auto-switching.
- **Developer CLI Tools (`~/.local/bin/`)**: Custom utilities for battery monitoring, cheatsheets, development databases, port management, and system diagnostics.

## System Requirements

To utilize these configurations optimally, the following packages must be installed on your Arch Linux system:

- `git` (Version control and prompt integration)
- `eza` (Modern `ls` replacement)
- `bat` (Modern `cat` replacement)
- `zoxide` (Intelligent `cd` command)
- `fzf` (Command-line fuzzy finder)
- `hyprland`, `quickshell`, `mako` (Desktop environment & notification daemon)

### Installation of Dependencies

You can install the required dependencies using `pacman`:

```bash
sudo pacman -S git eza bat zoxide fzf mako kitty
```

If you are using AUR helpers for specific developer tools (such as `quickshell`, `lazydocker` or `dust`), ensure they are installed via your preferred AUR helper (e.g., `yay` or `paru`).

## Installation Instructions

The provided `install.sh` script automates the deployment of these configurations by creating symbolic links from this repository to your home directory. Existing files are backed up automatically to `~/.dotfiles_backup/`.

1. Clone this repository into your personal directory:

```bash
git clone https://github.com/dferram/arch-config.git ~/Personal/dotfiles
```

2. Navigate into the repository:

```bash
cd ~/Personal/dotfiles
```

3. Make the installation script executable:

```bash
chmod +x install.sh
```

4. Execute the installation script:

```bash
./install.sh
```

5. Apply the changes to your current session:

```bash
source ~/.bashrc
```

## Repository Structure

```
.
├── .bashrc                # Shell configuration, aliases, and custom prompt
├── .gitignore             # Git tracking exclusions
├── install.sh             # Deployment and symlink generation script
├── README.md              # Technical documentation
├── assets/                # README images and logos
├── .config/
│   ├── fastfetch/         # System info configuration
│   ├── hypr/              # Hyprland window manager & display configuration
│   ├── kitty/             # Terminal emulator settings
│   ├── mako/              # Legacy notification daemon styling (masked)
│   ├── quickshell/        # Modern top bar widgets and liquid glass theme
│   └── systemd/user/      # Background services (battery alert, reminders)
└── .local/
    └── bin/               # Custom developer scripts and monitoring daemons
```

## Documentation

For in‑depth information on design guidelines, hardware specifics, and API conventions, please refer to the `docs/` directory:

- `docs/installation.md` – Step‑by‑step installation and dependency setup.
- `docs/design.md` – Visual design tokens, theme rules, and component patterns.
- `docs/hardware.md` – Hardware integration notes for Huawei MateBook D16 FLMH‑XX.
- `docs/conventions.md` – AGENTS.md conventions, script locations, and notification formats.
- `docs/hyprland-configuration.md` – Full `hyprland.lua` reference (monitors, binds, rules).
- `docs/shell-configuration.md` – `.bashrc` aliases, functions, and workspace hooks.
- `docs/quickshell-widget-catalog.md` – Inventory of every QML widget/component.
- `docs/scripts-reference.md` – Catalog of `~/.local/bin` scripts.
- `docs/systemd-services-reference.md` – User systemd services reference.

To view the documentation, navigate to the `docs/` folder or open the individual markdown files.

---

**Generated on**: 2026-12-07
