import QtQuick

// Soft surface that holds the rows of a bar popup, with an optional title.
Column {
    id: group
    required property var card
    property string title: ""
    default property alias content: rows.data

    spacing: 6

    Text {
        visible: group.title !== ""
        text: group.title
        color: group.card.inkMuted
        font.family: group.card.fontFamily
        font.pixelSize: 11
        font.weight: Font.DemiBold
    }

    Rectangle {
        width: parent.width
        height: rows.implicitHeight
        radius: group.card.isRetro ? 10 : 12
        color: group.card.surface
        border.width: group.card.isRetro ? 1 : 0
        border.color: group.card.line

        Column {
            id: rows
            x: group.card.isRetro ? 10 : 12
            width: parent.width - 2 * x
        }
    }
}
