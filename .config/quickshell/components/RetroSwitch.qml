import QtQuick

// Authentic iOS 6 glossy ON/OFF pill toggle switch
Item {
    id: sw
    width: 68
    height: 26

    property bool checked: false
    property bool busy: false
    signal toggled()

    opacity: busy ? 0.55 : 1.0

    Rectangle {
        anchors.fill: parent
        radius: 13
        clip: true
        border.width: 1
        border.color: sw.checked ? "#0369a1" : "#64748b"
        gradient: Gradient {
            GradientStop { position: 0.0; color: sw.checked ? "#0284c7" : "#64748b" }
            GradientStop { position: 0.5; color: sw.checked ? "#0ea5e9" : "#94a3b8" }
            GradientStop { position: 1.0; color: sw.checked ? "#38bdf8" : "#cbd5e1" }
        }

        // Top inner shadow (clipped inside pill)
        Rectangle {
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            anchors.topMargin: 1; anchors.leftMargin: 4; anchors.rightMargin: 4
            height: 4; radius: 2
            color: Qt.rgba(0, 0, 0, 0.12)
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            horizontalAlignment: sw.checked ? Text.AlignLeft : Text.AlignRight
            text: sw.checked ? "ON" : "OFF"
            color: "#ffffff"
            font.pixelSize: 10
            font.weight: Font.Black
        }

        // Glossy white circular thumb
        Rectangle {
            width: 24
            height: 24
            radius: 12
            y: 1
            x: sw.checked ? (parent.width - width - 1) : 1
            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            border.width: 1
            border.color: "#94a3b8"
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#ffffff" }
                GradientStop { position: 1.0; color: "#dce3ec" }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: !sw.busy
        cursorShape: Qt.PointingHandCursor
        onClicked: sw.toggled()
    }
}
