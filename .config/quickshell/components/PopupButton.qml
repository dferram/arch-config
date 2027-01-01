import QtQuick

// Button at the foot of a bar popup; the buttons of a Row (spacing 8) share its width.
Item {
    id: button
    required property var card
    property string label: ""
    property string glyph: ""
    property bool danger: false
    signal clicked()

    implicitHeight: card.isRetro ? 32 : 30
    width: {
        const count = parent ? Math.max(1, parent.visibleChildren.length) : 1;
        return parent ? (parent.width - 8 * (count - 1)) / count : 0;
    }
    opacity: enabled ? 1 : 0.45

    Rectangle {
        visible: !button.card.isRetro
        anchors.fill: parent
        radius: 8
        color: area.containsMouse ? Qt.rgba(1, 1, 1, 0.11) : button.card.subtleFill
        border.width: 1
        border.color: area.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : button.card.hairline
    }

    RetroMetalButton {
        visible: button.card.isRetro
        anchors.fill: parent
        isRetro: true
        isLight: button.card.isLight
        danger: button.danger
        hovered: area.containsMouse
        pressed: area.pressed
        retroRadius: 9
    }

    Row {
        anchors.centerIn: parent
        spacing: 6

        Text {
            visible: button.glyph !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: button.glyph
            color: caption.color
            font.family: "GeistMono Nerd Font Propo"
            font.pixelSize: 14
        }
        Text {
            id: caption
            anchors.verticalCenter: parent.verticalCenter
            text: button.label
            color: !button.danger ? button.card.ink : (button.card.isRetro ? "#ffffff" : button.card.danger)
            font.family: button.card.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
