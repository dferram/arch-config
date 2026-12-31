import QtQuick

// Quiet text button of a bar popup.
Text {
    id: link
    required property var card
    property bool danger: false
    signal clicked()

    height: 22
    opacity: enabled ? 1 : 0.45
    verticalAlignment: Text.AlignVCenter
    color: danger ? card.danger : (area.containsMouse ? card.ink : card.inkMuted)
    font.family: card.fontFamily
    font.pixelSize: 12
    font.weight: Font.Medium

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: link.clicked()
    }
}
