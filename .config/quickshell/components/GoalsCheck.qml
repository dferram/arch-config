import QtQuick

// Check of the goal widgets: gray until it is done.
Text {
    id: check
    required property var card
    required property color tint
    property bool done: false
    property bool hovered: false

    text: "󰄬"
    color: done ? tint : card.inkMuted
    opacity: done || hovered ? 1 : 0.45
    font.family: "GeistMono Nerd Font Propo"
    Behavior on color { ColorAnimation { duration: 140 } }
}
