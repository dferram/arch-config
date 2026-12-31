import QtQuick
import "../theme"

// Glass on/off switch of a bar popup.
Item {
    id: sw
    required property var card
    property bool checked: false
    property bool busy: false
    property color tint: theme.blue
    signal toggled()

    implicitWidth: 34
    implicitHeight: 20
    opacity: busy ? 0.55 : 1.0

    Theme {
        id: theme
        isLight: sw.card.isLight
    }

    Rectangle {
        anchors.fill: parent
        radius: 10
        color: sw.checked ? sw.tint : sw.card.track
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
