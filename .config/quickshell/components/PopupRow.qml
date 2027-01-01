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
        anchors.leftMargin: row.card.isRetro ? -6 : -7
        anchors.rightMargin: row.card.isRetro ? -6 : -7
        anchors.topMargin: 2
        anchors.bottomMargin: 1
        radius: row.card.isRetro ? 6 : 7
        color: row.card.isRetro
            ? (row.card.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.07))
            : Qt.rgba(1, 1, 1, 0.06)
    }

    Rectangle {
        visible: row.divided
        width: parent.width
        height: 1
        color: row.card.divider
    }

    Text {
        id: glyphText
        anchors.verticalCenter: parent.verticalCenter
        width: row.glyph !== "" ? 22 : 0
        text: row.glyph
        color: row.card.inkMuted
        font.family: "GeistMono Nerd Font Propo"
        font.pixelSize: 14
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
        z: 1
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
        color: row.danger ? row.card.danger : (row.muted ? row.card.inkMuted : (row.card.isRetro ? row.card.inkMuted : Qt.rgba(1, 1, 1, 0.80)))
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
