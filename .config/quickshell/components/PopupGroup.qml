import QtQuick

// Soft surface that holds the rows of a bar popup, with an optional title.
Column {
    id: group
    required property var card
    property string title: ""
    property bool framed: false
    default property alias content: rows.data

    spacing: 6

    Text {
        visible: group.title !== ""
        text: group.card.isRetro ? group.title : group.title.toUpperCase()
        color: group.card.inkMuted
        font.family: group.card.fontFamily
        font.pixelSize: group.card.isRetro ? 11 : 10
        font.letterSpacing: group.card.isRetro ? 0 : 0.7
        font.weight: Font.DemiBold
    }

    Rectangle {
        width: parent.width
        height: rows.implicitHeight
        radius: group.card.isRetro ? 10 : 9
        color: group.card.isRetro ? group.card.surface : (group.framed ? group.card.subtleFill : "transparent")
        border.width: (group.card.isRetro || group.framed) ? 1 : 0
        border.color: group.card.isRetro ? group.card.line : group.card.hairline

        Column {
            id: rows
            x: (group.card.isRetro || group.framed) ? 10 : 0
            width: parent.width - 2 * x
        }
    }
}
