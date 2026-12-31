import QtQuick

// Figure tile of a bar popup; the tiles of a Row (spacing 8) share its width.
Rectangle {
    id: stat
    required property var card
    property string value: ""
    property string label: ""
    property bool danger: false

    width: {
        const count = parent ? Math.max(1, parent.visibleChildren.length) : 1;
        return parent ? (parent.width - 8 * (count - 1)) / count : 0;
    }
    height: 52
    radius: card.isRetro ? 10 : 12
    color: card.surface
    border.width: card.isRetro ? 1 : 0
    border.color: card.line

    Column {
        anchors.centerIn: parent
        spacing: 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: stat.value
            color: stat.danger ? stat.card.danger : stat.card.ink
            font.family: stat.card.fontFamily
            font.pixelSize: 15
            font.weight: Font.Bold
            font.features: { "tnum": 1 }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: stat.label
            color: stat.card.inkMuted
            font.family: stat.card.fontFamily
            font.pixelSize: 11
        }
    }
}
