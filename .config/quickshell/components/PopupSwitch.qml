import QtQuick

// Glass on/off switch of a bar popup.
Item {
    id: sw
    required property var card
    property bool checked: false
    property bool busy: false
    property color tint: sw.card.accent
    signal toggled()

    implicitWidth: 34
    implicitHeight: 20
    opacity: busy ? 0.55 : 1.0

    Rectangle {
        anchors.fill: parent
        radius: 10
        color: sw.checked ? sw.tint : sw.card.track
        border.width: sw.checked ? 0 : 1
        border.color: sw.card.hairline
        Behavior on color { ColorAnimation { duration: 120 } }

        Rectangle {
            width: 16
            height: 16
            radius: 8
            x: sw.checked ? parent.width - width - 2 : 2
            y: 2
            color: "#ffffff"
            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: !sw.busy
        cursorShape: Qt.PointingHandCursor
        onClicked: sw.toggled()
    }
}
