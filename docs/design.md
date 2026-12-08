# Design Documentation

This document defines the visual and interaction design rules for the QuickShell user interface
and associated components. All modifications to QML files must respect the constraints described
herein to preserve visual consistency across theme variants.

## 1. Theme Axes

The interface supports two independent theme axes. Every visual change must be verified to work
in all four combinations listed below.

| `widgetTheme` | `widgetColorMode` | Description |
|---------------|-------------------|-------------|
| `retro`       | `light`           | iOS 6 (iPhone 4 era): glossy blue navigation bars, white grouped cards, white text on blue. This is the primary target. |
| `retro`       | `dark`            | Same iOS 6 structure with slate/charcoal surfaces instead of white. |
| `glass` / `dynamic` | `light`/`dark` | Modern frosted "liquid glass" style. Do not break the retro theme when editing glass‑related widgets. |

### Guarding Retro‑Only Visuals

- In widgets: use `root.isRetro` or `root.widgetTheme === "retro"`.
- In bar popups: use `root.parentWindow.isRetro` or `theme.isLight`.
- Always express Retro‑only conditions with `visible: root.isRetro` or a ternary operator.

## 2. Overall Visual Language

- **Minimalist aesthetic**. Few colors; body text is `#0f172a` in Light and white in Dark.
- **One accent color: iOS 6 blue**. Use it for headers, the top bar, and active states.
- **Brand colors for logos only**. Spotify green, F1 red, Stremio purple, and similar must appear
  in their original form. The media pill may retain its dynamic album‑art color logic.
- **Avoid pure white for large backgrounds**. Terminal light mode uses slate grey `#2e3440`;
  IDEs and GTK interfaces should respect the `prefer-dark` setting.
- **Never use rainbow fonts or colored badges** outside the defined accent.

## 3. Color Tokens (Retro Theme)

### iOS 6 Blue (headers, top bar, navigation bars)

```
#9ebae0 → #6e93c2 (0.49) → #5b81b3 (0.50) → #4c70a1
border / separator: #43648f (Light) · #32527e (pills)
```

The hard stop at opacity 0.49/0.50 creates the classic glossy "split" highlight. Retain this
behavior in all implementations.

### Bar Pills (inside the blue bar)

```
idle:   #84a6d1 → #5b83b6 → #4870a6 → #3f6599   border #32527e
active: #4a73a8 → #355a8c → #294975 → #325585   border #1e3759
text + monochrome icons: #ffffff
```

### Dark Retro Header

```
#334357 → #222f40 → #1a2533 → #131c27
```

### Grouped Cards (iOS 6 "table" cells)

|                | Light          | Dark           |
|----------------|----------------|----------------|
| card background| `#ffffff`      | `#151e2b`      |
| card border (1px)| `#b9c2ce`    | `#243244`      |
| row divider (1px)| `#e2e6ec`    | `#233042`      |
| row hover      | `#eef2f8`      | `#1d293a`      |
| section label  | `#4c566c`      | `#8fa1b5`      |
| chevron `>`    | `#9aa5b4`      | `#64748b`      |
| active/checked text | `#324f85` | `#60a5fa`      |

- Card radius: **10**.
- Row height: 32–42 px with no inner radius.
- Dividers are drawn between rows, not above the first one.

## 4. Component Patterns

### Popup (bar dropdowns)

1. `PopupThemeBackdrop { retroHeaderHeight: 44 }`. Mask with `OpacityMask` so no square
   corners protrude.
2. A **44 px navigation bar** with a centered white bold title (16 px), e.g. `"Wi-Fi"`,
   `"Calendar"`, `"Storage"`.
3. An optional compact `RetroMetalButton` on the right (`Scan`, `Refresh`, `Open`), with
   white text and radius 6.
4. Grouped cards below, with 14 px side margins and 10 px spacing.
5. If content scrolls (`Flickable`), the nav bar must sit **outside** the `Flickable` so it
   stays pinned.

### Toggles

Use `RetroSwitch.qml` (the iOS 6 ON/OFF pill) inside a grouped row: label on the left,
switch on the right. Do not add separate "Turn X off" buttons.

### Desktop Widgets

- Use `WidgetThemeBackdrop`. The Retro header is always iOS 6 blue in Light. Set
  `retroHeaderHeight: 0` for widgets that do not need a header (e.g. Moon).
- All text inside the blue header is white: titles, subtitles, and counters. Use
  `Qt.rgba(1,1,1,0.85–0.9)` for secondary text.
- Place logos in the header inside an **iOS 6 squircle**: radius 6–8, 1px light border,
  and a top gloss (`rgba(1,1,1,0.35–0.48)` → transparent over ~46% of the height).
- Logo backgrounds that were previously black should become header blue `#4c70a1` in Light.
- Polaroid photo frames: beige paper in Light (`#faf7f0 → #f2ede2 → #e8e1d3`, caption `#1e293b`),
  dark in Dark.

### Buttons

`RetroMetalButton` has **no colored borders** (`accentEdge` stays off). Primary actions (e.g.
"New Event") use the blue gradient with white text.

### Notifications

iOS 6 banner: glossy gradient with a sharp highlight at 48%.
- Dark: `#2d3138 → #181b20 → #0b0d11 → #14171c`
- Light: `#ffffff → #eef4fa → #d4e0ed → #e4ecf5`

Keep the animated colored border beam (`borderBeamLayer`, `z: 10`, radius 10 in Retro). No
extra color strips.

### Bar Icons

When a widget's popup is open, its SVG icon turns `#ffffff`. Monochrome icons in Retro Light
pills are white (`ColorOverlay`). Set `preserveIconColor: true` for brand logos.

### Workspaces

Retro Light uses a blue capsule with white numbers. Workspaces with an app icon get a
darkened app‑tinted backdrop (`Qt.darker(accent, 2.35 → 3.60)`), the same as the AppLauncher,
so dark icons stay visible.

### Things That Stay Dark

The OSD (volume/brightness) always uses Dark styling (`isLight: false`).

## 5. Hard "Don'ts" (Derived from User Feedback)

- No pointy or square corners sticking out of rounded cards. Mask with `OpacityMask`,
  use `clip: true` plus matching radii, and hide unmasked overlays (`RadialGradient`) in Retro.
- No colored borders on buttons, and no green status dots.
- No red/orange "festive" text or pills (Christmas colors) unless the user explicitly requests them.
- No `theme.blue`/`theme.blueLight` for text in Retro. In Retro they map to **orange**. Use the
  explicit hex values defined above.
- Do not re‑introduce removed items: Channel/Freq, Adapter, "Turn Wi‑Fi/BT Off", clock date,
  swap/load/uptime, lap report.
- Utility apps (Display, Sounds) open as **small centered floating windows** (Hyprland rules in
  `hypr/hyprland.lua`).

## 6. Workflow Checklist

Before committing changes to the QuickShell repository:

1. Run the linter to validate syntax:

   ```bash
   qmllint <changed files>
   ```

   The command must exit with code 0.

2. Restart the QuickShell service to load the updated configuration:

   ```bash
   systemctl --user restart quickshell.service
   ```

3. Confirm the service is active and the configuration loaded:

   ```bash
   systemctl --user is-active quickshell.service
   # → active
   journalctl --user -u quickshell.service -n 8
   # → INFO: Configuration Loaded
   ```

4. Watch for `id is not unique` errors when copying and pasting blocks of QML code.
