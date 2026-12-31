import QtQuick

// Tinted icon tile, title and subtitle at the top of a bar popup.
Item {
    id: header
    required property var card
    property url icon
    property string glyph: ""
    property color tint
    property string title: ""
    property string subtitle: ""
    property string navTitle: ""    // Retro already shows this title in its nav bar
    readonly property bool repeated: card.isRetro && title === navTitle
    default property alias accessory: slot.data

    implicitHeight: 36

    Rectangle {
        id: tile
        width: 36
        height: 36
        radius: 10
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.lighter(header.tint, 1.15) }
            GradientStop { position: 1.0; color: Qt.darker(header.tint, 1.25) }
        }
        border.width: header.card.isRetro ? 1 : 0
        border.color: Qt.darker(header.tint, 1.6)

        Rectangle {
            visible: header.card.isRetro
            x: 1
            y: 1
            width: parent.width - 2
            height: parent.height / 2
            radius: 9
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.35) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.08) }
            }
        }
        Image {
            visible: header.glyph === ""
            anchors.centerIn: parent
            width: 20
            height: 20
            sourceSize: Qt.size(40, 40)
            source: header.icon
        }
        Text {
            visible: header.glyph !== ""
            anchors.centerIn: parent
            text: header.glyph
            color: "#ffffff"
            font.family: "GeistMono Nerd Font Propo"
            font.pixelSize: 20
        }
    }

    Column {
        anchors.left: tile.right
        anchors.leftMargin: 10
        anchors.right: slot.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            visible: !header.repeated
            width: parent.width
            text: header.title
            color: header.card.ink
            elide: Text.ElideRight
            font.family: header.card.fontFamily
            font.pixelSize: 14
            font.weight: Font.Bold
        }
        Text {
            width: parent.width
            text: header.subtitle
            color: header.repeated ? header.card.ink : header.card.inkMuted
            elide: Text.ElideRight
            font.family: header.card.fontFamily
            font.pixelSize: header.repeated ? 14 : 12
            font.weight: header.repeated ? Font.Bold : Font.Normal
        }
    }

    Row {
        id: slot
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
    }
}
