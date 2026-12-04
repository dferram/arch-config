import QtQuick

// Recessed "iPod screen" inset well used for panels/lists inside retro popups.
// In retro mode it renders a dark (or paper-light) inset surface with a bevel
// border and a soft inner top shadow; otherwise it falls back to the flat
// colors supplied via flatColor/flatBorder/flatRadius.
Rectangle {
    id: well

    property bool isRetro: false
    property bool isLight: false
    property bool hovered: false
    property color flatColor: "transparent"
    property color flatBorder: "transparent"
    property real flatRadius: 8
    property real flatBorderWidth: 1

    radius: isRetro ? 8 : flatRadius
    color: isRetro
           ? (hovered ? (isLight ? "#cfdae8" : "#141e2c") : (isLight ? "#c6d0de" : "#0b111a"))
           : flatColor
    border.color: isRetro ? (isLight ? "#94a3b8" : "#334155") : flatBorder
    border.width: isRetro ? 1.2 : flatBorderWidth

    // Soft inner shadow along the top edge to sell the inset depth
    Rectangle {
        visible: well.isRetro
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 2
        height: Math.min(10, parent.height * 0.30)
        radius: Math.max(0, well.radius - 2)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, well.isLight ? 0.16 : 0.34) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Faint bottom edge light (inset bevel bounce)
    Rectangle {
        visible: well.isRetro
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 2
        height: 1
        radius: 0.5
        color: Qt.rgba(1, 1, 1, well.isLight ? 0.55 : 0.10)
    }
}
