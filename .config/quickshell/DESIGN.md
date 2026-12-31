---
name: Quickshell desktop (Arch + Hyprland)
description: One desktop with two equal skins, Retro (iOS 6, Light and Dark) and Glass (translucent, Dark).
colors:
  retro-blue-top: "#9ebae0"
  retro-blue-mid: "#6e93c2"
  retro-blue-split: "#5b81b3"
  retro-blue-base: "#4c70a1"
  retro-blue-border: "#43648f"
  retro-pill-border: "#32527e"
  retro-card-light: "#ffffff"
  retro-card-dark: "#151e2b"
  retro-card-border-light: "#b9c2ce"
  retro-card-border-dark: "#243244"
  retro-divider-light: "#e2e6ec"
  retro-divider-dark: "#233042"
  retro-active-text-light: "#324f85"
  retro-active-text-dark: "#60a5fa"
  glass-bg: "#0c0f17"
  retro-light-bg: "#dce3ec"
  text-dark-mode: "#ffffff"
  text-light-mode: "#0f172a"
  text-muted-dark-mode: "#b8c2d0"
  text-muted-light-mode: "#334155"
  text-dim-dark-mode: "#9aa4b3"
  text-dim-light-mode: "#475569"
  status-green: "#30d158"
  status-yellow: "#ffd60a"
  status-orange: "#ff9f0a"
  status-red: "#ff453a"
typography:
  nav-title:
    fontFamily: "sans-serif"
    fontSize: "16px"
    fontWeight: 700
  primary:
    fontFamily: "sans-serif"
    fontSize: "14px"
    fontWeight: 600
  body:
    fontFamily: "sans-serif"
    fontSize: "12px"
    fontWeight: 500
  secondary:
    fontFamily: "sans-serif"
    fontSize: "11px"
    fontWeight: 500
  caption:
    fontFamily: "sans-serif"
    fontSize: "10px"
    fontWeight: 600
  figure:
    fontFamily: "sans-serif"
    fontSize: "20px"
    fontWeight: 600
    fontFeature: "tnum"
  icon:
    fontFamily: "GeistMono Nerd Font Propo"
rounded:
  retro-button: "6px"
  retro-squircle: "8px"
  pill: "9.5px"
  bar: "10px"
  retro-card: "10px"
  card: "12px"
spacing:
  card-gap: "10px"
  card-side: "14px"
  bar-side: "12px"
  widget-gap: "16px"
components:
  retro-card-light:
    backgroundColor: "{colors.retro-card-light}"
    textColor: "{colors.text-light-mode}"
    rounded: "{rounded.retro-card}"
  retro-card-dark:
    backgroundColor: "{colors.retro-card-dark}"
    textColor: "{colors.text-dark-mode}"
    rounded: "{rounded.retro-card}"
  retro-nav-bar:
    backgroundColor: "{colors.retro-blue-base}"
    textColor: "{colors.text-dark-mode}"
    typography: "{typography.nav-title}"
    height: "44px"
  bar-island:
    rounded: "{rounded.bar}"
    height: "34px"
---

# Quickshell UI Design Guide (for AI agents)

Read this before you touch any QML in `~/.config/quickshell`. It describes the look the owner wants, and the rules that came out of many rounds of feedback.

## Overview

**Creative North Star: "One desktop, two skins"**

The desktop does not have to look one way. Retro and Glass are two skins of the same shell and they matter equally. Anything new gets a Retro version and a Glass version.

There are two theme axes. Every visual change must work in **all three combinations**. Glass has no Light mode: `shell.qml` forces it to Dark.

| `widgetTheme` | `widgetColorMode` | Look |
|---|---|---|
| `retro` | `light` | **iOS 6 (iPhone 4 era)**: glossy blue nav bars, white grouped cards, white text on blue. |
| `retro` | `dark` | Same iOS 6 structure with slate/charcoal surfaces instead of white. |
| `glass` / `dynamic` | `dark` | Translucent dark panels over a blurred wallpaper, white text, accent color taken from the wallpaper. |

- In widgets: `root.isRetro`, `root.isLight` (or `root.widgetTheme === "retro"`).
- In bar popups: `root.parentWindow.isRetro`, `theme.isLight`.
- Always guard Retro-only visuals with `visible: root.isRetro` or a ternary, and Glass-only visuals with `!root.isRetro`.

**Key Characteristics:**
- **Minimalist.** Few colors. Body text is black (`#0f172a`) in Light and white in Dark. Avoid rainbow fonts and colored badges.
- **One accent color per skin.** Retro uses iOS 6 blue for headers, the bar, and active states. Glass uses the dynamic accent from the wallpaper palette.
- Keep **brand colors only for logos** (Spotify green, F1 red, Stremio purple, GitHub's contribution greens, etc.). Logos are never recolored. Exception: the media pill keeps its dynamic album-art color logic.
- Never use pure white for big backgrounds outside cards (terminal light mode = slate grey `#2e3440`). IDEs/GTK always stay dark (`prefer-dark`).

## Colors

Retro has a fixed palette. Glass takes its neutrals from `theme/Theme.qml` (the Dark column) and its accent from the wallpaper. The Light column of `Theme.qml` is only reached in Retro Light.

### Retro: iOS 6 blue (headers, top bar, nav bars)
```
#9ebae0 → #6e93c2 (0.49) → #5b81b3 (0.50) → #4c70a1
border / separator: #43648f (Light) · #32527e (pills)
```
The hard stop at 0.49/0.50 creates the classic glossy "split" highlight. Keep it.

### Retro: bar pills (inside the blue bar)
```
idle:   #84a6d1 → #5b83b6 → #4870a6 → #3f6599   border #32527e
active: #4a73a8 → #355a8c → #294975 → #325585   border #1e3759
text + monochrome icons: #ffffff
```

### Retro: dark header
```
#334357 → #222f40 → #1a2533 → #131c27
```

### Retro: grouped cards (iOS 6 "table" cells)
| | Light | Dark |
|---|---|---|
| card bg | `#ffffff` | `#151e2b` |
| card border (1px) | `#b9c2ce` | `#243244` |
| row divider (1px) | `#e2e6ec` | `#233042` |
| row hover | `#eef2f8` | `#1d293a` |
| section label | `#4c566c` | `#8fa1b5` |
| chevron `>` | `#9aa5b4` | `#64748b` |
| active/checked text | `#324f85` | `#60a5fa` |

### Neutrals (from `theme/Theme.qml`)
| Token | Dark | Light | Use |
|---|---|---|---|
| `theme.bg` | `#0c0f17` | `#dce3ec` | base behind panels |
| `theme.popupBg` | `#121520` at 78% | `#e8f0f8` at 86% | bar popups |
| `theme.surface` | white at 10% | `#0f172a` at 8% | cards inside popups |
| `theme.surfaceHover` | white at 16% | `#0f172a` at 14% | hovered rows and tiles |
| `theme.border` | white at 25% | white at 53% | panel outline |
| `theme.borderSubtle` | white at 11% | white at 27% | card outline, dividers in Dark |
| `theme.text` | `#ffffff` | `#0f172a` | body text |
| `theme.textSub` | `#e2e8f0` | `#1e293b` | supporting text |
| `theme.textMuted` | `#b8c2d0` | `#334155` | secondary lines |
| `theme.textDim` | `#9aa4b3` | `#475569` | captions, chevrons |

`theme.borderSubtle` is white in both modes, so in Light it disappears on a light card. For a divider that must be visible in Light use `Qt.rgba(0, 0, 0, 0.10)`.

### Dynamic accent
`theme.blue`, `theme.blueLight`, `theme.blueDeep` and `theme.blueMuted` are not blue. In Dark they read the `Palette` singleton, which loads `~/.cache/quickshell-palette.json` and follows the wallpaper (fallback `#c8b234` in `theme/Palette.qml`). In Retro Light they fall back to dark slate (`#0f172a`, `#1e293b`, `#334155`, `#475569`).

### Status colors (both skins)
Green `#30d158`, yellow `#ffd60a`, orange `#ff9f0a`, red `#ff453a`, violet `#bf5af2`. Light mode darkens each one.

### Named Rules
**The Not-Blue Rule.** No `theme.blue`/`theme.blueLight` for text in Retro. In Retro they map to **orange**. Use the explicit hex values above.

## Typography

**UI font:** `theme.fontFamily` (`"sans-serif"`, resolved by fontconfig).
**Icon font:** `GeistMono Nerd Font Propo`, for glyph icons only.

### Hierarchy
- **Nav title** (Bold, 16px): the centered title of a Retro popup nav bar.
- **Primary** (DemiBold, 14–15px): the main line of a tile, row or card.
- **Body** (Medium, 12–13px): row text and values.
- **Secondary** (Medium, 11–12px): supporting lines under a primary, in `theme.textMuted`.
- **Caption** (Medium/DemiBold, 9–10px): section labels and small counters, in `theme.textDim`.
- **Figure** (DemiBold, 17–20px, tabular numerals via `font.features: { "tnum": 1 }`): times, temperatures, counts.

## Layout

- **Glass bar:** three floating islands, 6 px from the top and 12 px from each side, 34 px tall, with 10 px inside each end of an island, 14 px between pills and no dividers. Animations of the bar take 220 ms with `OutCubic`.
- **Retro bar:** one full-width iOS 6 navigation bar attached to the top edge, 36 px tall, with no margins and no rounded corners. The clock is the centered title, the workspaces are a segmented control, and the other widgets are bordered bar buttons. Don't bring the islands back in Retro.
- The desktop widget grid is 6 columns by 4 rows with a 16 px gap. Its side margin is 12 px so widget edges line up with the bar, its top margin is 56 px and its bottom margin 12 px.
- The Arch, system, storage, battery, Wi-Fi and Bluetooth popups follow the iOS Control Center: 280 px wide, 14 px margins in Glass, 12 px sides in Retro, 12 px between blocks.
- Each starts with a 36 px tinted icon tile with title and subtitle (`PopupHeader`), shows one graphic (gauges and history line, usage bar, battery, tiles) and groups rows on a soft surface (`PopupGroup`: white at 5.5 % with radius 12 in Glass, the grouped card in Retro). Rows are 30 px with 12 px text; the actions at the foot are 32 px buttons (`PopupButton`).
- The other bar popups are 280–390 px wide (the power menu is 170 px), with 14 px side margins and 10 px spacing.
- Retro rows of the other popups are 32–42 px tall with no inner radius.
- Utility apps (Display, Sounds) open as **small centered floating windows** (Hyprland rules in `../hypr/hyprland.lua`).

## Elevation & Depth

- **Glass** gets its depth from translucency over a blurred background. The only shadow is the soft `RectangularGlow` under the bar islands, which both skins share. Hyprland blurs the `quickshell` layer and its popups (`blur`, `blur_popups`, `ignore_alpha = 0.2` in `../hypr/hyprland.lua`). A translucent panel without blur lets the text behind it show through, so don't add a new translucent surface on a layer that isn't blurred.
- **Retro** gets its depth from gloss: gradients with a hard highlight stop, 1 px borders, and a top sheen on squircles.

## Shapes

- Glass bar islands use radius 10 (`theme.barRadius`), the same as Hyprland's window `rounding`. The Retro bar is square.
- Bar pills and the workspace frame use radius 6 in Retro and `theme.radiusSmall` (9.5) in Glass.
- Glass cards and popups use `theme.radius` / `theme.radiusLarge` (12).
- Retro grouped cards inside popups use radius **10**, Retro buttons radius 6, and iOS 6 squircles radius 6–8. Desktop widget cards use radius 20 (`WidgetThemeBackdrop`).
- Dividers are drawn between rows, not above the first one.

## Components

### Popup (bar dropdowns)
1. `PopupThemeBackdrop { retroHeaderHeight: 44 }`. It is masked with `OpacityMask`, so no square corners stick out.
2. A **44 px nav bar** with a **centered white bold title (16px)**, e.g. `"Wi-Fi"`, `"Calendar"`, `"Storage"`.
3. An optional compact `RetroMetalButton` on the right (`Scan`, `Refresh`, `Open`), with white text and radius 6.
4. Grouped cards below (see Layout for margins and spacing).
5. If the content scrolls (`Flickable`), the nav bar must sit **outside** the Flickable so it stays pinned.
6. Popups open on hover and stay open while the pointer is inside. Keep the `HoverHandler { id: popupHover }` on the card that contains all the content; a hover `MouseArea` underneath loses the pointer to any child button.

### Toggles
Use `RetroSwitch.qml` (the iOS 6 ON/OFF pill) inside a grouped row: label on the left, switch on the right. Don't add separate "Turn X off" buttons. In the Glass Wi-Fi and Bluetooth popups the switch is `PopupSwitch.qml`, at the right of the title.

### Desktop widgets
- Every Retro card is drawn by `RetroWidgetChrome`: a pinstriped body (the same stripes as the bar popups), a 2 px rim with an inner bevel, slotted screws, and an optional glossy header. Don't paint a per-widget Retro background; make the widget root transparent in Retro and put the chrome behind the content.
- `RetroWidgetChrome` options: `headerHeight` (0 = no header), `headerTop`/`headerBot` for a custom Dark header color, `rivets` (`"bottom"`, `"corners"`, `"none"`), and children are clipped to the rounded card. Keep content 3 px in from the edges so the rim stays visible, and use `rivets: "none"` when content reaches the bottom corners.
- Widgets built on `WidgetThemeBackdrop` get the chrome through it. The Retro header is always iOS 6 blue in Light. Set `retroHeaderHeight: 0` for widgets that don't need a header.
- **All text inside the blue header is white**: titles, subtitles and counters. Use `Qt.rgba(1,1,1,0.85–0.9)` for secondary text.
- Put logos in the header inside an **iOS 6 squircle**: radius 6–8, 1px light border, and a top gloss (`rgba(1,1,1,0.35–0.48)` → transparent over ~46% of the height).
- Logo backgrounds that used to be black should become header blue `#4c70a1` in Light.
- Polaroid photo frames: beige paper in Light (`#faf7f0 → #f2ede2 → #e8e1d3`, caption `#1e293b`), dark in Dark.

### Seasons
- Christmas runs December 1 to 25. New Year runs December 26 to January 6.
- `Season` in `theme/` is where these dates live (`hypr-reminders` repeats the Christmas window in Python). Widgets read `Season.isChristmas` or `Season.isNewYear`.
- Christmas: red and green, snow, Santa hats.
- New Year: gold lights and gold glitter. No snow and no hats.
- Seasonal code is gated by date, never deleted.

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
Retro uses a segmented control: square segments with engraved dividers and the current workspace pressed in. In Light it is blue with white numbers. Workspaces with an app icon get a darkened app-tinted backdrop (`Qt.darker(accent, 2.35 → 3.60)`), the same as the AppLauncher, so dark icons stay visible.

### Things that stay dark
The OSD (volume/brightness) always uses Dark styling (`isLight: false`).

## Do's and Don'ts

### Do:
- **Do** check every change in Retro Light, Retro Dark and Glass Dark.
- **Do** design the Glass version and the Retro version of anything new.
- **Do** mask rounded cards with `OpacityMask`, or use `clip: true` plus matching radii, and hide unmasked overlays (`RadialGradient`) in Retro.

### Don't:
- **Don't** let pointy or square corners stick out of rounded cards.
- **Don't** put colored borders on buttons, and don't add green status dots.
- **Don't** use red/orange "festive" text or pills (Christmas colors) unless the user asks for them.
- **Don't** use `theme.blue`/`theme.blueLight` for text in Retro. In Retro they map to **orange**. Use the explicit hex values above.
- **Don't** bring back removed items: Channel/Freq, Adapter, "Turn Wi-Fi/BT Off", clock date, swap/load/uptime, lap report.

## Workflow

```bash
qmllint <changed files>                       # must exit 0
systemctl --user restart quickshell.service
systemctl --user is-active quickshell.service # → active
journalctl --user -u quickshell.service -n 8  # → "INFO: Configuration Loaded"
```
Watch for `id is not unique` errors when you copy and paste blocks.
