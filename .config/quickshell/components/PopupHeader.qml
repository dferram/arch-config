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

    implicitHeight: header.card.isRetro ? 36 : 42

    Rectangle {
        id: tile
        visible: header.card.isRetro
        width: 36
        height: 36
        radius: 10
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.lighter(header.tint, 1.15) }
            GradientStop { position: 1.0; color: Qt.darker(header.tint, 1.25) }
        }
        border.width: 1
        border.color: Qt.darker(header.tint, 1.6)

        Rectangle {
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

    Item {
        id: glassIcon
        visible: !header.card.isRetro
        width: 20
        height: 20
        y: 6

        Image {
            visible: header.glyph === ""
            anchors.centerIn: parent
            width: 18
            height: 18
            sourceSize: Qt.size(36, 36)
            fillMode: Image.PreserveAspectFit
            smooth: true
            source: header.icon
        }
        Text {
            visible: header.glyph !== ""
            anchors.centerIn: parent
            text: header.glyph
            color: header.card.accentLight
            font.family: "GeistMono Nerd Font Propo"
            font.pixelSize: 17
        }
    }

    Column {
        anchors.left: header.card.isRetro ? tile.right : glassIcon.right
        anchors.leftMargin: header.card.isRetro ? 10 : 9
        anchors.right: slot.left
        anchors.rightMargin: 8
        y: header.card.isRetro ? Math.round((parent.height - height) / 2) : Math.max(0, Math.round((32 - height) / 2))
        spacing: 1

        Text {
            visible: !header.repeated
            width: parent.width
            text: header.title
            color: header.card.ink
            elide: Text.ElideRight
            font.family: header.card.fontFamily
            font.pixelSize: 14
            font.weight: header.card.isRetro ? Font.Bold : Font.DemiBold
        }
        Text {
            width: parent.width
            text: header.subtitle
            color: header.repeated ? header.card.ink : header.card.inkMuted
            elide: Text.ElideRight
            font.family: header.card.fontFamily
            font.pixelSize: header.repeated ? 14 : (header.card.isRetro ? 12 : 11)
            font.weight: header.repeated ? Font.Bold : Font.Normal
        }
    }

    Row {
        id: slot
        anchors.right: parent.right
        y: header.card.isRetro ? Math.round((parent.height - height) / 2) : Math.round((32 - height) / 2)
    }

    Rectangle {
        visible: !header.card.isRetro
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: header.card.divider
    }
}
