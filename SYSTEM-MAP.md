# SYSTEM MAP — Tu Arch + Hyprland + Quickshell

Mapa personal de qué hay instalado, qué hace cada pieza y cómo arreglarla
cuando se rompe. No necesitas memorizar comandos — necesitas saber que las
piezas *existen*.

## La idea en 30 segundos

Tu sistema son 3 capas:

1. **Hyprland** — el compositor (dibuja ventanas, workspaces, binds).
   Config: `.config/hypr/hyprland.lua` (es Lua, no texto plano).
2. **Quickshell** — TODA la UI que ves: barra superior, widgets de
   escritorio, lock screen, notificaciones, OSD de volumen/brillo.
   Código: `.config/quickshell/` (archivos `.qml`).
3. **Scripts en `~/.local/bin/`** — el cerebro: cada herramienta bonita
   es un script Python/Bash que la UI invoca.

`~/.config/hypr` es un **symlink al repo** — lo que editas ahí queda vivo
y commiteado a la vez. Quickshell recarga los `.qml` en caliente.

## Cómo arranca

- Al iniciar sesión, `hyprland.lua` ejecuta
  `systemctl --user start quickshell` — todo lo visual vive en ese
  servicio de usuario.
- Servicios auxiliares: `hyprpaper` (wallpaper), `hyprsunset`
  (filtro nocturno), `hypridle` (detecta inactividad → bloquea).
- `Super+L` corre `qs ipc call lock lock || hyprlock` — el lock es
  Quickshell (`LockSurface.qml`); hyprlock queda de respaldo.

## Las piezas

### UI (Quickshell)

| Pieza | Qué hace | Archivo |
|---|---|---|
| `shell.qml` | Raíz de todo: crea barra, widgets, lock, notifs, OSD | `shell.qml` |
| Widgets escritorio | Grid de widgets por workspace | `components/DesktopWidgetsOverlay.qml` |
| Lock screen | Reloj vidrio, calendario, password | `components/LockSurface.qml` |
| Notificaciones | Servidor de notifs (mako está *masked* a propósito) | `components/NotificationOverlay.qml` |
| OSD | Volumen, brillo, mic mute | `components/OsdOverlay.qml` |
| App launcher | Menú de apps | `components/AppLauncher.qml` |
| Settings hub | Centro de control (apariencia, wallpaper, displays, DND, night light) | `settings_hub.qml` → `settings` |
| Sonidos | Asigna tonos por categoría con herencia | `battery_sounds_picker.qml` → `notif-sounds` |
| Displays | Posición del monitor externo | `display_settings.qml` → `display-settings` |

### Scripts que la UI usa (`~/.local/bin/`)

| Script | Para qué |
|---|---|
| `hypr-wallpaper` | Cambia wallpaper + extrae colores de acento |
| `hypr-display-manager` | `--status` / `--set left|right|top|bottom|mirror` |
| `hypr-dnd` | `status|on|off|toggle` — Do Not Disturb |
| `hypr-night-mode` | `on|off|status` + `temp 2500-6500` (hyprsunset) |
| `desktop-widgets` | `customize` = edit mode del grid |
| `hypr-screentime-gui` | Dashboard de uso por app (GTK/WebKit) |
| `hypr-volume` / `hypr-brightness` / `hypr-mic` | OSD + cambio real |
| `hypr-screenshot`, `hypr-clipboard`, `hypr-reminders` | Utilidades varias |
| `bt` / `bluetuith` | Bluetooth |
| `lock` | Bloquear |

### Estado y config (los archivos que recuerdan tus elecciones)

| Archivo | Guarda |
|---|---|
| `~/.cache/quickshell-widget-theme` | `glass` o `retro` |
| `~/.cache/quickshell-widget-color-mode` | `dark` o `light` |
| `~/.cache/quickshell-clock-style` | Estilo del reloj (0–6) |
| `~/.config/hypr/notification-sounds.json` | Sonidos por categoría (`""` = hereda) |
| `~/.local/state/hypr-dnd`, `~/.local/state/hypr-night-mode` | Switches |
| `~/.local/share/desktop-widgets/grid_positions.json` | Layout de widgets |
| `~/.local/share/sounds/alerts/` | Pack de 10 tonos generados |
| `~/.config/hypr/hyprpaper.conf` | Wallpaper actual (`path =`) |

### Servicios del sistema

| Servicio | Rol |
|---|---|
| `quickshell` (systemd **--user**) | Toda la UI. Si muere: pantalla "vacía" pero apps siguen |
| `hyprpaper` | Wallpaper |
| `hyprsunset` | Filtro nocturno (lo maneja `hypr-night-mode`) |
| `hypridle` | Bloqueo por inactividad |
| `UPower` | Telemetría de batería (widget + alertas) |
| PipeWire/WirePlumber | Audio (`pw-play` reproduce tonos) |

### IPC — cómo se habla con el shell vivo

`qs ipc call <target> <fn>` desde cualquier script:

- `launcher toggle` — menú de apps
- `widgets open/close/toggle/toggleGrid` — capa de widgets
- `theme setTheme glass|retro`, `theme setColorMode dark|light`
- `osd trigger ...`, `bar toggle`, `lock lock`, `freeze open`

## Kit de emergencia (6 comandos)

```bash
systemctl --user restart quickshell   # UI muerta/rara → renace TODO
journalctl --user -u quickshell -e    # por qué murió (errores QML)
hyprctl reload                        # binds/window_rules raros
hyprctl clients / hyprctl monitors    # qué ventanas/monitores existen
qs -p archivo.qml                     # probar un config suelto
qmllint archivo.qml                   # validar sintaxis antes de cargar
```

## Síntoma → causa → fix

| Síntoma | Causa probable | Fix |
|---|---|---|
| No hay barra ni widgets | quickshell murió | `systemctl --user restart quickshell` |
| Wallpaper negro | hyprpaper caído | `systemctl --user restart hyprpaper` |
| Pantalla naranja de día | night light pegado | `hypr-night-mode off` |
| No llegan notificaciones | DND activado | `hypr-dnd status` → `hypr-dnd off` |
| Sonido de alerta no suena | path roto en `notification-sounds.json` | abrir `notif-sounds`, re-asignar o dejar `""` (hereda) |
| Widget desapareció | se movió fuera del grid | `desktop-widgets customize` y reacomodar |
| Binds no responden | hyprland.lua con cambio a medias | `hyprctl reload` |
| Error de tipeo en un .qml | la UI no recarga / se queda vieja | `qmllint <archivo>` te dice la línea exacta |

## Regla de oro

Todo lo visible = Quickshell. Todo lo que *hace* algo = un script en
`~/.local/bin`. Todo lo que se *recuerda* = un archivo en `~/.cache`,
`~/.local/state` o `~/.local/share`. Si lo entiendes así, ya puedes
debuguear el 90% de lo que pase.
