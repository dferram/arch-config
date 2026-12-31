import QtQuick

// Control tile of a bar popup: glyph, name and state; filled when active.
Rectangle {
    id: tile
    required property var card
    property string glyph: ""
    property string label: ""
    property string detail: ""
    property bool active: false
    property color activeColor: "#e08a1e"
    signal clicked()

    height: 58
    radius: card.isRetro ? 10 : 12
    color: active ? activeColor : card.surface
    border.width: card.isRetro ? 1 : 0
    border.color: active ? Qt.darker(activeColor, 1.4) : card.line

    Rectangle {
        visible: area.containsMouse
        anchors.fill: parent
        radius: parent.radius
        color: tile.card.isLight && !tile.active ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.08)
    }

    Text {
        id: icon
        x: 8
        anchors.verticalCenter: parent.verticalCenter
        width: 18
        horizontalAlignment: Text.AlignHCenter
        text: tile.glyph
        color: tile.active ? "#ffffff" : tile.card.ink
        font.family: "GeistMono Nerd Font Propo"
        font.pixelSize: 18
    }

    Column {
        anchors.left: icon.right
        anchors.leftMargin: 6
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Text {
            width: parent.width
            text: tile.label
            color: tile.active ? "#ffffff" : tile.card.ink
            elide: Text.ElideRight
            font.family: tile.card.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
        Text {
            visible: tile.detail !== ""
            width: parent.width
            text: tile.detail
            color: tile.active ? "#ffffff" : tile.card.inkMuted
            elide: Text.ElideRight
            font.family: tile.card.fontFamily
            font.pixelSize: 11
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.clicked()
    }
}
