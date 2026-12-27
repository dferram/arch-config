# Shell configuration

The terminal side of the setup: Bash, the Starship prompt, fzf and kitty.

| File | Linked to | Purpose |
|---|---|---|
| [`.bashrc`](../.bashrc) | `~/.bashrc` | Interactive Bash setup. |
| [`.config/starship.toml`](../.config/starship.toml) | `~/.config/starship.toml` | Prompt. |
| [`.config/kitty/kitty.conf`](../.config/kitty/kitty.conf) | `~/.config/kitty/` | Terminal. |
| `.config/kitty/theme-mode.conf` | `~/.config/kitty/` | Colour override, rewritten by `system-theme`. |
| [`.config/fastfetch/config.jsonc`](../.config/fastfetch/config.jsonc) | `~/.config/fastfetch/` | fastfetch layout. |
| [`.gitconfig`](../.gitconfig) | `~/.gitconfig` | Git defaults; includes `~/.gitconfig-local`, which is not tracked. |

## `.bashrc`

The file returns at once in a non-interactive shell. Every tool integration is
guarded with `command -v`, so a missing tool is skipped.

### Shell behaviour

| Setting | Value |
|---|---|
| History | `HISTSIZE=50000`, `HISTFILESIZE=100000`, `HISTCONTROL=ignoreboth:erasedups`, `histappend`; `history -a` in `PROMPT_COMMAND` shares history between open shells. |
| `shopt` | `checkwinsize`, `cdspell`, `dirspell`, `globstar` |
| Readline | Case-insensitive completion, show all matches when ambiguous, coloured completion stats |
| `SSH_AUTH_SOCK` | `$XDG_RUNTIME_DIR/ssh-agent.socket` |
| ble.sh | Sourced from `~/.local/share/blesh/ble.sh` when present |
| zoxide | `eval "$(zoxide init bash)"` |
| pkgfile | "command not found" hints from `/usr/share/doc/pkgfile/command-not-found.bash` |
| Completion | `bash-completion` when installed |
| `PATH` | `~/.local/bin` is put first |

### Aliases

| Alias | Runs |
|---|---|
| `ls` | `eza --icons --group-directories-first` (plain `ls --color=auto` without eza) |
| `ll` | `eza -la --icons --group-directories-first --git` |
| `tree` | `eza --tree --icons --level=2` (only with eza) |
| `cat` | `bat --paging=never` (only with bat) |
| `grep`, `diff`, `ip` | The same commands with colour |
| `top`, `htop` | `btop` (only with btop) |
| `..`, `...`, `....`, `.....` | `cd` up one to four levels |
| `clip`, `paste` | `wl-copy`, `wl-paste` |
| `lr` | `laptop-report` |
| `ld` | `lazydocker` |
| `d` | `dust` |
| `kp` | `killport` |
| `reload` | `source ~/.bashrc` |

`ld` shadows the system linker in interactive shells.

### Functions

| Function | What it does |
|---|---|
| `p` | Picks a directory one level under `~/Personal`, `~/Projects` or `~/Colgate-Palmolive` with `fd` and `fzf`, and changes to it. |
| `v [file…]` | Opens the files in `$EDITOR` (default `nvim`); with no argument, picks one with `fzf` and a `bat` preview. |
| `vc [file…]` | The same with `code`. |
| `rgf [pattern]` | `rg` results through `fzf` with a preview; opens the match at its line in `$EDITOR`. |
| `fkill [signal]` | Picks processes with `fzf` (Tab selects several) and kills them; signal 9 by default. |
| `mkcd <dir>` | `mkdir -p` and `cd`. |
| `extract <archive>` | `bsdtar -xf`. |
| `loc [port]` | Opens `http://localhost:<port>` in Chromium; port 3000 by default. |
| `web [url or words]` | Opens Chromium; a URL or `localhost…` directly, anything else as a Google search. |

### Workspace banners

Three `PROMPT_COMMAND` hooks print a banner each time the working directory
changes to a path inside a matching tree.

| Hook | Directory pattern | Command |
|---|---|---|
| `_check_colgate_workspace` | `…/Colgate-Palmolive` and below | `colpal-banner` |
| `_check_troyanos_workspace` | `…/UAQ`, `…/Troyanos`, `…/troyanos` and below | `troyanos-banner` |
| `_check_honatu_workspace` | `…/Honatu`, `…/Honatu-Hidroponia` and below | `honatu-banner` |

## Starship

`.config/starship.toml` defines a one-line prompt with no blank line before it:
Python virtualenv, conda environment, `user@host:`, directory, git branch, git
status, command duration (from 2 s), background jobs, and `$` as the prompt
character.

The accent follows the wallpaper without touching the tracked file.
`hypr-wallpaper` writes `~/.cache/starship-accent.toml`, a copy of
`starship.toml` with the accent colours replaced. `.bashrc` exports
`STARSHIP_CONFIG` to that copy when it exists, then runs `starship init bash`.
Without the copy, the tracked file is used as it is.

## fzf

`.bashrc` loads the fzf key bindings (`fzf --bash`: Ctrl + R for history,
Ctrl + T for files) and sets `FZF_DEFAULT_OPTS`: 45 % height, reverse layout,
border, and a dark colour scheme.

Two colours in that scheme come from variables. `.bashrc` sets defaults
(`FZF_ACCENT`, `FZF_ACCENT_LIGHT`) and then sources `~/.cache/fzf-accent.sh` when
it exists. `hypr-wallpaper` writes that file with the wallpaper accent.

With `bat` installed, Ctrl + T shows a file preview (`FZF_CTRL_T_OPTS`).

A new accent reaches the prompt and fzf in shells opened after the wallpaper
change, or after `reload`.

## kitty

| Area | Setting |
|---|---|
| Font | JetBrainsMono Nerd Font, 11 pt |
| Window | Padding 12 16, `background_opacity 0.75`, `dynamic_background_opacity yes`, no close confirmation, no audio bell |
| Remote control | `allow_remote_control yes`, `listen_on unix:/tmp/kitty-rc` |
| Cursor | Beam with a cursor trail |
| Tabs | Powerline, slanted |
| Colours | A dark scheme in `kitty.conf`, then `include theme-mode.conf` |

`theme-mode.conf` is managed by `system-theme light|dark`, which the shell runs
when the colour mode changes. Light mode gives a slate grey background
(`#2e3440`), not white. kitty does not read the wallpaper accent files.

Key maps:

| Keys | Action |
|---|---|
| Ctrl + Shift + T | New tab in the current directory |
| Ctrl + Shift + Enter | New window in the current directory |
| Ctrl + Shift + W | Close window |
| Ctrl + Shift + ] / [ | Next / previous tab |
| Ctrl + Shift + arrows | Move to the neighbouring window |
| Ctrl + Shift + K / J | Scroll one line up / down |
| Ctrl + Shift + U / D | Scroll one page up / down |
| Ctrl + Shift + Home / End | Scroll to top / bottom |
| Ctrl + Shift + E | Hints kitten |
| Ctrl + Shift + P, then F / L / W / H | Hints for a path, line, word or hash, inserted at the prompt |

The terminal opacity mode (`Super + Shift + O`) is a Hyprland submap; see
[hyprland-configuration.md](hyprland-configuration.md#submaps).

## Git

`.gitconfig` sets `nvim` as editor, `autocrlf = input`, `main` as default branch,
`pull.rebase = true`, `push.autoSetupRemote = true`, and `gh auth git-credential`
as the credential helper for GitHub. It includes `~/.gitconfig-local`, which is
not tracked.
