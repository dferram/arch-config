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
    height: card.isRetro ? 52 : 36
    radius: card.isRetro ? 10 : 12
    color: card.isRetro ? card.surface : "transparent"
    border.width: card.isRetro ? 1 : 0
    border.color: card.line

    Rectangle {
        visible: !stat.card.isRetro && stat.x > 0
        x: -4
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: 22
        color: stat.card.divider
    }

    Column {
        anchors.centerIn: parent
        spacing: 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: stat.value
            color: stat.danger ? stat.card.danger : stat.card.ink
            font.family: stat.card.fontFamily
            font.pixelSize: stat.card.isRetro ? 15 : 14
            font.weight: stat.card.isRetro ? Font.Bold : Font.DemiBold
            font.features: { "tnum": 1 }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: stat.label
            color: stat.card.inkMuted
            font.family: stat.card.fontFamily
            font.pixelSize: stat.card.isRetro ? 11 : 10
        }
    }
}
