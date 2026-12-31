import QtQuick

// Label and value line of a bar popup.
Item {
    id: row
    required property var card
    property string glyph: ""
    property string label: ""
    property string value: ""
    property bool danger: false
    property bool clickable: false
    property bool muted: false    // a value that is a hint, not data
    property Component trailing    // drawn after the value
    property bool divided: y > 0    // a delegate that wraps its row sets this itself
    signal clicked()

    implicitHeight: 30

    Rectangle {
        visible: area.containsMouse
        anchors.fill: parent
        anchors.leftMargin: -6
        anchors.rightMargin: -6
        anchors.topMargin: 2
        anchors.bottomMargin: 1
        radius: 6
        color: row.card.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.07)
    }

    Rectangle {
        visible: row.divided
        width: parent.width
        height: 1
        color: !row.card.isRetro ? Qt.rgba(1, 1, 1, 0.07) : (row.card.isLight ? "#e2e6ec" : "#233042")
    }

    Text {
        id: glyphText
        anchors.verticalCenter: parent.verticalCenter
        width: row.glyph !== "" ? 24 : 0
        text: row.glyph
        color: row.card.inkMuted
        font.family: "GeistMono Nerd Font Propo"
        font.pixelSize: 15
    }

    Text {
        anchors.left: glyphText.right
        anchors.right: valueText.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        text: row.label
        color: row.card.ink
        elide: Text.ElideRight
        font.family: row.card.fontFamily
        font.pixelSize: 12
    }

    Loader {
        id: trailingItem
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: row.trailing
    }

    Text {
        id: valueText
        anchors.right: trailingItem.left
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, row.width * 0.65)
        text: row.value
        color: row.danger ? row.card.danger : row.card.inkMuted
        elide: Text.ElideRight
        font.family: row.card.fontFamily
        font.pixelSize: 12
        font.weight: row.muted ? Font.Normal : Font.DemiBold
        font.features: { "tnum": 1 }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: row.clickable
        hoverEnabled: true
        cursorShape: row.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: row.clicked()
    }
}
