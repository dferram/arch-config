import QtQuick

// Farewell over the lock screen: the picture dims, shrinks to a line and goes out, then done() runs
// the command. Clearing action brings the lock screen back.
Item {
    id: scene

    property string action: ""    // "poweroff", "reboot" or ""
    property bool showLabel: true
    signal done()

    visible: action !== "" || cover.opacity > 0.01

    // A monitor plugged in halfway joins from the start
    Component.onCompleted: if (action !== "") leaving.restart()
    onActionChanged: {
        if (action !== "") {
            returning.stop();
            leaving.restart();
        } else {
            leaving.stop();
            returning.restart();
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: scene.action !== ""
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        cursorShape: Qt.BlankCursor
    }

    Rectangle {
        id: cover
        anchors.fill: parent
        color: "#000000"
        opacity: 0
    }

    Column {
        id: farewell
        anchors.centerIn: parent
        spacing: 18
        opacity: 0
        visible: scene.showLabel

        BusyRing {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 30
            height: 30
            lineWidth: 2
            running: farewell.opacity > 0
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: scene.action === "reboot" ? "Restarting…" : "Shutting down…"
            color: Qt.rgba(1, 1, 1, 0.82)
            font.family: "sans-serif"
            font.pixelSize: 15
            font.weight: Font.Medium
        }
    }

    // The last light of the screen, folding into a point
    Rectangle {
        id: line
        anchors.centerIn: parent
        width: 0
        height: 2
        radius: 1
        color: "#ffffff"
        opacity: 0
    }

    SequentialAnimation {
        id: leaving
        ParallelAnimation {
            NumberAnimation { target: cover; property: "opacity"; to: 1; duration: 900; easing.type: Easing.InOutCubic }
            SequentialAnimation {
                PauseAnimation { duration: 750 }
                NumberAnimation { target: farewell; property: "opacity"; to: 1; duration: 550; easing.type: Easing.OutCubic }
            }
        }
        PauseAnimation { duration: 500 }
        NumberAnimation { target: farewell; property: "opacity"; to: 0; duration: 260; easing.type: Easing.InCubic }
        PropertyAction { target: line; property: "width"; value: Math.min(420, scene.width * 0.4) }
        NumberAnimation { target: line; property: "opacity"; to: 0.9; duration: 90 }
        ParallelAnimation {
            NumberAnimation { target: line; property: "width"; to: 2; duration: 340; easing.type: Easing.InOutExpo }
            SequentialAnimation {
                PauseAnimation { duration: 250 }
                NumberAnimation { target: line; property: "opacity"; to: 0; duration: 200 }
            }
        }
        ScriptAction { script: scene.done() }
    }

    ParallelAnimation {
        id: returning
        NumberAnimation { targets: [cover, farewell, line]; property: "opacity"; to: 0; duration: 400; easing.type: Easing.OutCubic }
    }
}
