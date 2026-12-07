# Quickshell UI Design Guide (for AI agents)

Read this before you touch any QML in `~/.config/quickshell`. It describes the look the owner wants, and the rules that came out of many rounds of feedback.

## 1. Themes

There are two theme axes. Every visual change must work in **all four combinations**:

| `widgetTheme` | `widgetColorMode` | Look |
|---|---|---|
| `retro` | `light` | **iOS 6 (iPhone 4 era)**: glossy blue nav bars, white grouped cards, white text on blue. This is the main target. |
| `retro` | `dark` | Same iOS 6 structure with slate/charcoal surfaces instead of white. |
| `glass` / `dynamic` | `light`/`dark` | Modern frosted "liquid glass". Don't break it when you edit Retro. |

- In widgets: `root.isRetro`, `root.isLight` (or `root.widgetTheme === "retro"`).
- In bar popups: `root.parentWindow.isRetro`, `theme.isLight`.
- Always guard Retro-only visuals with `visible: root.isRetro` or a ternary.

## 2. Overall look: minimalist iOS 6

- **Minimalist.** Few colors. Body text is black (`#0f172a`) in Light and white in Dark. Avoid rainbow fonts and colored badges.
- **One accent color: iOS 6 blue.** Use it for headers, the bar, and active states.
- Keep **brand colors only for logos** (Spotify green, F1 red, Stremio purple, etc.). Logos are never recolored. Exception: the media pill keeps its dynamic album-art color logic.
- Never use pure white for big backgrounds outside cards (terminal light mode = slate grey `#2e3440`). IDEs/GTK always stay dark (`prefer-dark`).

## 3. Color tokens (Retro)

### iOS 6 blue: headers, top bar, nav bars
```
#9ebae0 → #6e93c2 (0.49) → #5b81b3 (0.50) → #4c70a1
border / separator: #43648f (Light) · #32527e (pills)
```
The hard stop at 0.49/0.50 creates the classic glossy "split" highlight. Keep it.

### Bar pills (inside the blue bar)
```
idle:   #84a6d1 → #5b83b6 → #4870a6 → #3f6599   border #32527e
active: #4a73a8 → #355a8c → #294975 → #325585   border #1e3759
text + monochrome icons: #ffffff
```

### Dark Retro header
```
#334357 → #222f40 → #1a2533 → #131c27
```

### Grouped cards (iOS 6 "table" cells)
| | Light | Dark |
|---|---|---|
| card bg | `#ffffff` | `#151e2b` |
| card border (1px) | `#b9c2ce` | `#243244` |
| row divider (1px) | `#e2e6ec` | `#233042` |
| row hover | `#eef2f8` | `#1d293a` |
| section label | `#4c566c` | `#8fa1b5` |
| chevron `>` | `#9aa5b4` | `#64748b` |
| active/checked text | `#324f85` | `#60a5fa` |

Card radius is **10**. Rows are 32–42 px tall with no inner radius. Dividers are drawn between rows, not above the first one.

## 4. Component patterns

### Popup (bar dropdowns)
1. `PopupThemeBackdrop { retroHeaderHeight: 44 }`. It is masked with `OpacityMask`, so no square corners stick out.
2. A **44 px nav bar** with a **centered white bold title (16px)**, e.g. `"Wi-Fi"`, `"Calendar"`, `"Storage"`.
3. An optional compact `RetroMetalButton` on the right (`Scan`, `Refresh`, `Open`), with white text and radius 6.
4. Grouped cards below, with 14 px side margins and 10 px spacing.
5. If the content scrolls (`Flickable`), the nav bar must sit **outside** the Flickable so it stays pinned.

### Toggles
Use `RetroSwitch.qml` (the iOS 6 ON/OFF pill) inside a grouped row: label on the left, switch on the right. Don't add separate "Turn X off" buttons.

### Desktop widgets
- Use `WidgetThemeBackdrop`. The Retro header is always iOS 6 blue in Light. Set `retroHeaderHeight: 0` for widgets that don't need a header (e.g. Moon).
- **All text inside the blue header is white**: titles, subtitles and counters. Use `Qt.rgba(1,1,1,0.85–0.9)` for secondary text.
- Put logos in the header inside an **iOS 6 squircle**: radius 6–8, 1px light border, and a top gloss (`rgba(1,1,1,0.35–0.48)` → transparent over ~46% of the height).
- Logo backgrounds that used to be black should become header blue `#4c70a1` in Light.
- Polaroid photo frames: beige paper in Light (`#faf7f0 → #f2ede2 → #e8e1d3`, caption `#1e293b`), dark in Dark.

### Buttons
`RetroMetalButton` has **no colored borders** (`accentEdge` stays off). Primary actions (e.g. "New Event") use the blue gradient with white text.

### Notifications
iOS 6 banner: glossy gradient with a sharp highlight at 48%.
- Dark: `#2d3138 → #181b20 → #0b0d11 → #14171c`
- Light: `#ffffff → #eef4fa → #d4e0ed → #e4ecf5`

Keep the animated colored **border beam** (`borderBeamLayer`, `z: 10`, radius 10 in Retro). No extra color strips.

### Bar icons
When a widget's popup is open, its SVG icon turns `#ffffff`. Monochrome icons in Retro Light pills are white (`ColorOverlay`). Set `preserveIconColor: true` for brand logos.

### Workspaces
Retro Light uses a blue capsule with white numbers. Workspaces with an app icon get a darkened app-tinted backdrop (`Qt.darker(accent, 2.35 → 3.60)`), the same as the AppLauncher, so dark icons stay visible.

### Things that stay dark
The OSD (volume/brightness) always uses Dark styling (`isLight: false`).

## 5. Hard "don'ts" (from user feedback)

- No pointy or square corners sticking out of rounded cards. Mask with `OpacityMask`, use `clip: true` plus matching radii, and hide unmasked overlays (`RadialGradient`) in Retro.
- No colored borders on buttons, and no green status dots.
- No red/orange "festive" text or pills (Christmas colors) unless the user asks for them.
- No `theme.blue`/`theme.blueLight` for text in Retro. In Retro they map to **orange**. Use the explicit hex values above.
- Don't bring back removed items: Channel/Freq, Adapter, "Turn Wi-Fi/BT Off", clock date, swap/load/uptime, lap report.
- Utility apps (Display, Sounds) open as **small centered floating windows** (Hyprland rules in `hypr/hyprland.lua`).

## 6. Workflow

```bash
qmllint <changed files>                       # must exit 0
systemctl --user restart quickshell.service
systemctl --user is-active quickshell.service # → active
journalctl --user -u quickshell.service -n 8  # → "INFO: Configuration Loaded"
```
Watch for `id is not unique` errors when you copy and paste blocks.
