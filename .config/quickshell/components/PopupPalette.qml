import QtQuick

// Colours of the bar popups; the `card` of their shared pieces.
QtObject {
    property bool isRetro: false
    property bool isLight: false

    readonly property color ink: isLight ? "#0f172a" : "#ffffff"
    readonly property color inkMuted: isLight ? "#475569" : "#a9b3c1"
    readonly property color field: isRetro ? (isLight ? "#ffffff" : "#0b111a") : Qt.rgba(1, 1, 1, 0.09)
    readonly property color line: isLight ? "#b9c2ce" : "#2c3c52"
    readonly property color track: isRetro ? line : Qt.rgba(1, 1, 1, 0.12)
    property color accent: isLight ? "#4c70a1" : "#6e93c2"
    readonly property color surface: isRetro ? (isLight ? "#ffffff" : "#151e2b") : Qt.rgba(1, 1, 1, 0.055)
    readonly property color danger: isLight ? "#c0261c" : "#ff6961"
    readonly property string fontFamily: "sans-serif"
}
