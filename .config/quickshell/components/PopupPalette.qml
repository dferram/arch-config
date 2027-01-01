import QtQuick
import "../theme"

// Colours of the bar popups; the `card` of their shared pieces.
QtObject {
    id: palette
    property bool isRetro: false
    property bool isLight: false

    readonly property Theme _theme: Theme {
        isLight: palette.isLight
    }

    readonly property color ink: isLight ? "#0f172a" : "#ffffff"
    readonly property color inkMuted: isLight ? "#475569" : "#a9b3c1"
    readonly property color field: isRetro ? (isLight ? "#ffffff" : "#0b111a") : Qt.rgba(1, 1, 1, 0.09)
    readonly property color line: isLight ? "#b9c2ce" : "#2c3c52"
    readonly property color track: isRetro ? line : Qt.rgba(1, 1, 1, 0.12)
    property color accent: isRetro ? (isLight ? "#4c70a1" : "#6e93c2") : _theme.blue
    readonly property color accentLight: isRetro ? (isLight ? "#6e93c2" : "#93c5fd") : _theme.blueLight
    readonly property color divider: isRetro ? (isLight ? "#e2e6ec" : "#233042") : Qt.rgba(1, 1, 1, 0.08)
    readonly property color hairline: isRetro ? line : Qt.rgba(1, 1, 1, 0.10)
    readonly property color subtleFill: isRetro ? surface : Qt.rgba(1, 1, 1, 0.045)
    readonly property color surface: isRetro ? (isLight ? "#ffffff" : "#151e2b") : Qt.rgba(1, 1, 1, 0.055)
    readonly property color danger: isLight ? "#c0261c" : "#ff6961"
    readonly property string fontFamily: "sans-serif"
}
