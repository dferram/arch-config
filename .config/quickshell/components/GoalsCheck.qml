import QtQuick

// Round check of the goal widgets: an empty ring until it is done.
Rectangle {
    id: check
    required property var card
    property bool done: false

    implicitWidth: 26
    implicitHeight: 26
    radius: width / 2
    color: done ? "#ff4b4b" : "transparent"
    border.width: done ? 0 : 2.5
    border.color: card.ink

    Behavior on color { ColorAnimation { duration: 140 } }

    Text {
        anchors.centerIn: parent
        text: "󰄬"
        font.family: "GeistMono Nerd Font Propo"
        font.pixelSize: 16
        color: "#1b1b1d"
        scale: check.done ? 1 : 0
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }
}
