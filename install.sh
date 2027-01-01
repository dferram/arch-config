#!/usr/bin/env bash

set -e

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="${HOME}/.dotfiles_backup/$(date +%Y%m%d_%H%M%S)"

echo "Starting dotfiles installation process..."

create_symlink() {
    local source_file="$1"
    local target_file="$2"

    if [ -e "$target_file" ] || [ -L "$target_file" ]; then
        if [ "$(readlink "$target_file")" = "$source_file" ]; then
            echo "Symlink for $target_file already exists and is correct. Skipping."
            return
        fi
        
        mkdir -p "$BACKUP_DIR"
        local base dest n
        base="$(basename "$target_file")"
        dest="$BACKUP_DIR/$base"
        n=1
        while [ -e "$dest" ] || [ -L "$dest" ]; do
            dest="$BACKUP_DIR/${base}.${n}"
            n=$((n + 1))
        done
        echo "Backing up existing file: $target_file -> $dest"
        mv "$target_file" "$dest"
    fi

    echo "Creating symlink: $target_file -> $source_file"
    ln -s "$source_file" "$target_file"
}

# Install .bashrc and git configs
create_symlink "$DOTFILES_DIR/.bashrc" "$HOME/.bashrc"
create_symlink "$DOTFILES_DIR/.blerc" "$HOME/.blerc"
create_symlink "$DOTFILES_DIR/.gitconfig" "$HOME/.gitconfig"
if [ -f "$DOTFILES_DIR/.gitconfig-local" ]; then
    create_symlink "$DOTFILES_DIR/.gitconfig-local" "$HOME/.gitconfig-local"
fi

# Install .config directories
mkdir -p "$HOME/.config"
for dir in hypr quickshell kitty fastfetch pipewire cava environment.d; do
    if [ -d "$DOTFILES_DIR/.config/$dir" ]; then
        create_symlink "$DOTFILES_DIR/.config/$dir" "$HOME/.config/$dir"
    fi
done

# Install starship.toml
if [ -f "$DOTFILES_DIR/.config/starship.toml" ]; then
    create_symlink "$DOTFILES_DIR/.config/starship.toml" "$HOME/.config/starship.toml"
fi

# Install kdeglobals
if [ -f "$DOTFILES_DIR/.config/kdeglobals" ]; then
    create_symlink "$DOTFILES_DIR/.config/kdeglobals" "$HOME/.config/kdeglobals"
fi

# Install systemd user services and timers
mkdir -p "$HOME/.config/systemd/user"
if [ -d "$DOTFILES_DIR/.config/systemd/user" ]; then
    for svc in "$DOTFILES_DIR/.config/systemd/user"/*.service "$DOTFILES_DIR/.config/systemd/user"/*.timer; do
        [ -f "$svc" ] || continue
        svc_name="$(basename "$svc")"
        create_symlink "$svc" "$HOME/.config/systemd/user/$svc_name"
    done
    systemctl --user daemon-reload 2>/dev/null || true
fi

# Install custom scripts in .local/bin
mkdir -p "$HOME/.local/bin"
if [ -d "$DOTFILES_DIR/.local/bin" ]; then
    for script in "$DOTFILES_DIR/.local/bin"/*; do
        [ -f "$script" ] || continue
        case "$(basename "$script")" in
            *.pyc|*__pycache__*) continue ;;
        esac
        if [ ! -x "$script" ]; then
            echo "Skipping non-executable file: $script"
            continue
        fi
        script_name="$(basename "$script")"
        create_symlink "$script" "$HOME/.local/bin/$script_name"
    done
fi

# Prune stale dangling symlinks in ~/.local/bin pointing into this repo
for f in "$HOME/.local/bin"/*; do
    if [ -L "$f" ] && [ ! -e "$f" ]; then
        case "$(readlink "$f" 2>/dev/null)" in
            "$DOTFILES_DIR"/*)
                echo "Removing stale symlink: $f"
                rm -f "$f"
                ;;
        esac
    fi
done

# Verification: every executable script in the repo must be linked correctly
_unlinked=0
for script in "$DOTFILES_DIR/.local/bin"/*; do
    [ -f "$script" ] && [ -x "$script" ] || continue
    script_name="$(basename "$script")"
    target="$HOME/.local/bin/$script_name"
    if [ "$(readlink "$target" 2>/dev/null)" != "$script" ]; then
        echo "WARNING: $script_name is not symlinked at ~/.local/bin/$script_name"
        _unlinked=$((_unlinked + 1))
    fi
done
[ "$_unlinked" -eq 0 ] && echo "All repo scripts are linked in ~/.local/bin."

# Install icons in .local/share/icons
mkdir -p "$HOME/.local/share/icons"
if [ -d "$DOTFILES_DIR/.local/share/icons" ]; then
    for icon in "$DOTFILES_DIR/.local/share/icons"/*; do
        [ -f "$icon" ] || continue
        create_symlink "$icon" "$HOME/.local/share/icons/$(basename "$icon")"
    done
fi
# Ensure quickshell standalone icons are also reachable in system icons path
if [ -d "$DOTFILES_DIR/.config/quickshell/icons" ]; then
    for icon in "$DOTFILES_DIR/.config/quickshell/icons"/*; do
        [ -f "$icon" ] || continue
        icon_name="$(basename "$icon")"
        target="$HOME/.local/share/icons/$icon_name"
        if [ -L "$target" ] && [ ! -e "$target" ]; then
            case "$(readlink "$target" 2>/dev/null)" in
                "$DOTFILES_DIR"/*) create_symlink "$icon" "$target" ;;
            esac
        elif [ ! -e "$target" ] && [ ! -L "$target" ]; then
            ln -s "$icon" "$target"
        fi
    done
fi

echo "Installation complete."
echo "All system configurations and developer tools are now linked."
