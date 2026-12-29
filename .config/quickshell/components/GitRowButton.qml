import QtQuick
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    property bool isLight: false
    property string glyph: ""
    readonly property bool hovered: buttonMa.containsMouse
    signal clicked

    width: 20
    height: 20
    radius: 6
    color: hovered
        ? (isLight ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(1, 1, 1, 0.20))
        : (isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.08))
    border.width: 1
    border.color: hovered
        ? (isLight ? Qt.rgba(0, 0, 0, 0.38) : Qt.rgba(1, 1, 1, 0.42))
        : (isLight ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(1, 1, 1, 0.16))

    Text {
        anchors.centerIn: parent
        text: root.glyph
        color: root.hovered ? theme.text : theme.textDim
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 11
    }

    MouseArea {
        id: buttonMa
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
