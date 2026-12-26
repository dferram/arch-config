import QtQuick
import "../theme"
import "../theme" as ThemeMod

QtObject {
    id: root

    // Color mode flag (set by shell / bar / widgets)
    property bool isLight: false

    // Apple Liquid Glass - Cohesive Smoked Obsidian Glass (Dark) / Soft Frosted Mist (Light)
    readonly property color bg: isLight ? "#dce3ec" : "#0c0f17"
    readonly property color bgDark: isLight ? "#c4cddb" : "#9e0c0f17"
    readonly property color bgCrust: isLight ? "#cbd4e1" : "#b8090b12"
    readonly property color bgGlass: isLight ? "#96f2f6fc" : "#7d10131d"
    readonly property color popupBg: isLight ? "#dce8f0f8" : "#c8121520"
    readonly property color widgetGlass: isLight ? "#aef2f6fc" : "#9e10131d"

    // Surfaces: Clean specular frosted layers
    readonly property color surface: isLight ? "#140f172a" : "#19ffffff"
    readonly property color surfaceHover: isLight ? "#240f172a" : "#28ffffff"
    readonly property color surfaceActive: isLight ? "#330f172a" : "#38ffffff"

    // Liquid Glass Specular Hairlines
    readonly property color border: isLight ? "#88ffffff" : "#40ffffff"
    readonly property color borderSubtle: isLight ? "#45ffffff" : "#1cffffff"
    readonly property color borderGlow: isLight ? "#75ffffff" : "#5cffffff"
    readonly property color glassHighlight: "#3cffffff"

    // Apple Clean Neutral Typography (High legibility)
    readonly property color text: isLight ? "#0f172a" : "#ffffff"
    readonly property color textSub: isLight ? "#1e293b" : "#e2e8f0"
    readonly property color textMuted: isLight ? "#334155" : "#b8c2d0"
    readonly property color textDim: isLight ? "#475569" : "#9aa4b3"
    readonly property string fontFamily: "sans-serif"

    // Luminous Accent Palette (Live from Palette singleton; never rewrites Theme.qml)
    // NOTE: inside theme/ the bare name "Palette" resolves to the local FILE
    // (component), shadowing the qmldir singleton — Palette.acc was always
    // undefined so accents were stuck on the fallbacks. ThemeMod.Palette goes
    // through the module import and returns the real singleton instance.
    readonly property color blue: isLight ? "#0f172a" : ThemeMod.Palette.acc       // Primary Dynamic Accent
    readonly property color blueLight: isLight ? "#1e293b" : ThemeMod.Palette.light  // Highlights & Glow
    readonly property color blueDeep: isLight ? "#334155" : ThemeMod.Palette.deep   // Deep State
    readonly property color blueMuted: isLight ? "#475569" : ThemeMod.Palette.muted  // Soft Accent
    readonly property color cyan: isLight ? "#1e293b" : ThemeMod.Palette.light       // Secondary Glow
    readonly property color frost: isLight ? "#0f172a" : "#f1f5f9"      // Crystalline Contrast
    readonly property color indigo: isLight ? "#334155" : ThemeMod.Palette.deep     // Sub-accent
    readonly property color sky: blueLight
    readonly property color mauve: blue

    // System Status Accents
    readonly property color green: isLight ? Qt.darker("#30d158", 1.35) : "#30d158"      // Apple Emerald
    readonly property color yellow: isLight ? Qt.darker("#ffd60a", 1.50) : "#ffd60a"     // Apple Amber
    readonly property color peach: isLight ? Qt.darker("#ff9f0a", 1.30) : "#ff9f0a"      // Apple Orange
    readonly property color red: isLight ? Qt.darker("#ff453a", 1.20) : "#ff453a"        // Apple Coral Red
    readonly property color purple: isLight ? Qt.darker("#bf5af2", 1.25) : "#bf5af2"     // Apple Violet

    // Unified border radius matching Hyprland window rounding (4px)
    readonly property int windowRadius: 4
    readonly property real radiusSmall: 9.5         // Bar pills, workspaces, internal buttons
    readonly property int barRadius: 10           // Bar islands — same as decoration.rounding in hyprland.lua
    readonly property int radius: 12              // Main status bar container
    readonly property int radiusLarge: 12         // Popups and cards
    readonly property int barHeight: 38

    // Helper to safely URL-encode colors for SVG data URIs
    function urlColor(col) {
        let str = col.toString();
        if (str.startsWith("#")) {
            return "%23" + str.substring(1);
        }
        return str;
    }
}
