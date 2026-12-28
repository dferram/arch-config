# Design

The design authority for the shell is
[`.config/quickshell/DESIGN.md`](../.config/quickshell/DESIGN.md). This page is a
summary for orientation. When the two differ, `DESIGN.md` is right; change it
there first.

## One desktop, two skins

Retro and Glass are two skins of the same shell and they matter equally.

| Skin | `widgetTheme` | `widgetColorMode` | Look |
|---|---|---|---|
| Retro Light | `retro` | `light` | iOS 6 / Mac OS X: glossy blue navigation bars, white grouped cards, white text on blue. |
| Retro Dark | `retro` | `dark` | The same structure on slate and charcoal surfaces. |
| Glass | `glass` | `dark` | Smoked, translucent dark panels over a blurred wallpaper, white text, accent taken from the wallpaper. |

Glass has no Light mode. `shell.qml` forces the colour mode to Dark whenever the
skin is Glass, so there are three combinations, and every visual change must work
in all three.

The rule that follows: every feature gets a Retro version and a Glass version.
Guard Retro-only visuals with `root.isRetro` (in bar popups,
`root.parentWindow.isRetro`) and Glass-only visuals with `!root.isRetro`.

The skin is switched in Settings → Appearance, from the widget edit bar or with
`qs ipc call theme setTheme glass|retro` and
`qs ipc call theme setColorMode dark|light`. The choice is stored in
`~/.cache/quickshell-widget-theme` and `~/.cache/quickshell-widget-color-mode`.

## Tokens

The token tables are in `DESIGN.md` and are not repeated here:

| Topic | Where |
|---|---|
| Retro iOS 6 blue, bar pills, dark header, grouped cards | [Colors](../.config/quickshell/DESIGN.md#colors) |
| Neutrals from `theme/Theme.qml` (`theme.bg`, `theme.surface`, `theme.text`, …) | [Colors](../.config/quickshell/DESIGN.md#colors) |
| Status colours | [Colors](../.config/quickshell/DESIGN.md#colors) |
| Font sizes and weights | [Typography](../.config/quickshell/DESIGN.md#typography) |
| Radii | [Shapes](../.config/quickshell/DESIGN.md#shapes) |
| Spacing and sizes | [Layout](../.config/quickshell/DESIGN.md#layout) |

Points worth remembering:

- One accent per skin. Retro uses iOS 6 blue for headers, the bar and active
  states. Glass uses the wallpaper accent.
- The Retro blue gradient has a hard stop at 0.49 / 0.50. That stop makes the
  glossy split highlight; keep it.
- Brand colours are for logos only, and logos are never recoloured. The media
  pill keeps its album-art colour logic.
- `theme.blue`, `theme.blueLight`, `theme.blueDeep` and `theme.blueMuted` are not
  blue; see the Not-Blue Rule in `DESIGN.md` before using them for text in Retro.
- The UI font is `theme.fontFamily` (`sans-serif`). `GeistMono Nerd Font Propo` is
  for glyph icons only.

## Dynamic wallpaper palette

`hypr-wallpaper` derives four colours from the wallpaper (accent, light, deep,
muted) and writes them to `~/.cache/quickshell-palette.json`. The `Palette`
singleton (`theme/Palette.qml`) watches that file, and `Theme.qml` reads it for
`blue`, `blueLight`, `blueDeep` and `blueMuted` in Dark. The shell recolours
without a restart.

The same accent goes to the Hyprland window borders, the Starship prompt and fzf
through generated, untracked files; see
[scripts-reference.md](scripts-reference.md#hypr-wallpaper).

## The bar

| | Retro | Glass |
|---|---|---|
| Shape | One full-width iOS 6 navigation bar attached to the top edge, square corners | Three floating islands with radius 10 |
| Height | 36 px | 34 px |
| Margins | none | 6 px from the top, 12 px from each side |
| Clock | The centred title | The centre island |
| Workspaces | A segmented control with engraved dividers, square segments | A frame with radius 9.5 |
| Other items | Bordered bar buttons | Pills inside the side islands |

Do not bring the islands back in Retro. The island radius equals Hyprland's window
`rounding`.

## Depth

- Glass gets depth from translucency over a blurred background. Hyprland blurs
  the `quickshell` layer and its popups (`blur`, `blur_popups`,
  `ignore_alpha = 0.2` in `hyprland.lua`). A translucent panel on a layer that is
  not blurred lets the text behind it show through, so do not add one.
- Retro gets depth from gloss: gradients with a hard highlight stop, 1 px borders
  and a top sheen.
- Put a gradient in its own item. Clearing a gradient on a translucent
  `Rectangle` during a live skin switch leaves a see-through hole.

## Shared Retro chrome

Retro surfaces are drawn by three shared components, so a widget does not paint
its own Retro background.

| Component | Used for | Main options |
|---|---|---|
| `RetroWidgetChrome` | Every Retro desktop widget card: pinstriped body, 2 px rim with an inner bevel, slotted screws, optional glossy header. | `headerHeight` (0 = no header), `headerTop` / `headerBot`, `rivets` (`"bottom"`, `"corners"`, `"none"`), `cardRadius` (20) |
| `WidgetThemeBackdrop` | The background of a desktop widget in either skin. In Retro it draws `RetroWidgetChrome`. | `widgetTheme`, `widgetColorMode`, `retroHeaderHeight` (0 for no header), `retroHeaderTop` / `retroHeaderBot`, `retroRivets` |
| `PopupThemeBackdrop` | The Retro background of bar popups, masked to rounded corners, with the navigation bar header. | `isRetro`, `isLight`, `cardRadius`, `retroHeaderHeight` (44 in popups) |

Rules that go with them, from `DESIGN.md`:

- In Retro, make the widget root transparent and put the chrome behind the
  content. Keep content 3 px in from the edges so the rim stays visible.
- All text inside the blue header is white.
- A Retro popup has a 44 px navigation bar with a centred white bold 16 px title.
  If the content scrolls, the bar sits outside the `Flickable`.
- Toggles use `RetroSwitch`. `RetroMetalButton` has no coloured border.

The other Retro parts (`RetroMetalButton`, `RetroSwitch`, `RetroWell`,
`RetroProgressBar`, `RetroBatteryMeter`) fall back to flat styling in Glass. They
are listed in
[quickshell-widget-catalog.md](quickshell-widget-catalog.md#shared-chrome).

## Seasons

`theme/Season.qml` holds the dates. Seasonal code is gated by date and never
deleted.

| Season | Dates | Look |
|---|---|---|
| Christmas | December 1 to 25 (`Season.isChristmas`) | Red and green, snow, Santa hats. |
| New Year | December 26 to January 6 (`Season.isNewYear`) | Gold lights and gold glitter (`GoldGlitter.qml`). No snow and no hats. |

`Season` also exposes the gold palette (`gold`, `goldBright`, `goldDeep`,
`goldDim`), `isFestive`, and `claudeIcon`. `hypr-reminders` repeats the Christmas
window in Python for its notification icon.

## Things that stay dark

The OSD always uses Dark styling. IDEs and GTK apps stay dark (`prefer-dark`), and
the terminal's light mode is slate grey, not white.

## Do and don't

The full list is in
[Do's and Don'ts](../.config/quickshell/DESIGN.md#dos-and-donts). In short:

- Check every change in Retro Light, Retro Dark and Glass.
- No square corners sticking out of rounded cards: mask, or clip with matching
  radii.
- No coloured borders on buttons and no green status dots.
- No festive red or orange text or pills outside the seasonal code.
- Do not bring back removed items: Channel/Freq, Adapter, "Turn Wi-Fi/BT Off",
  the clock date, swap/load/uptime, the lap report.
- Utility windows open as centred floating windows through Hyprland window rules
  (`float-sound-prefs`, `float-settings-hub`).

## Workflow

```bash
qmllint <changed files>
systemctl --user restart quickshell.service
journalctl --user -u quickshell.service -n 8   # expect "Configuration Loaded"
```

`qmllint` passing is not enough; the journal line is the check. Watch for
`id is not unique` after copying blocks.
