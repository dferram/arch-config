import QtQuick

// Icon of the goal widgets that can be clicked.
Text {
    id: glyph
    required property var card
    signal clicked()

    color: area.containsMouse ? card.ink : card.inkMuted
    opacity: enabled ? 1 : 0.3
    font.family: "GeistMono Nerd Font Propo"
    font.pixelSize: 20

    MouseArea {
        id: area
        anchors.fill: parent
        anchors.margins: -8
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: glyph.clicked()
    }
}
