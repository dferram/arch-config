import QtQuick

// Icon of the goal widgets that can be clicked.
Text {
    id: glyph
    required property var card
    property int size: 20
    signal clicked()

    color: area.containsMouse ? card.ink : card.inkMuted
    opacity: enabled ? 1 : 0.3
    font.family: "GeistMono Nerd Font Propo"
    font.pixelSize: size

    MouseArea {
        id: area
        anchors.fill: parent
        anchors.margins: -8
        enabled: glyph.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: glyph.clicked()
    }
}
