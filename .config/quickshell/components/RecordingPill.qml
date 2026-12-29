import QtQuick
import "../theme"

Rectangle {
    id: root

    property bool isRetro: false
    property bool isLight: false
    property int elapsed: 0
    signal stopClicked()

    function format(total) {
        const h = Math.floor(total / 3600);
        const m = Math.floor(total / 60) % 60;
        const s = String(total % 60).padStart(2, "0");
        return h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + s : m + ":" + s;
    }

    Theme {
        id: theme
        isLight: root.isLight
    }

    implicitWidth: content.implicitWidth + (isRetro ? 20 : 24)
    implicitHeight: isRetro ? 28 : 34
    radius: isRetro ? 6 : theme.barRadius
    color: isRetro ? "transparent" : theme.bgGlass
    border.width: 1
    border.color: isRetro ? (isLight ? "#32527e" : "#0a0d12") : theme.border

    Rectangle {
        visible: root.isRetro
        anchors.fill: parent
        anchors.margins: 1
        radius: parent.radius - 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.isLight ? "#84a6d1" : "#525d6e" }
            GradientStop { position: 0.49; color: root.isLight ? "#5b83b6" : "#2f3846" }
            GradientStop { position: 0.50; color: root.isLight ? "#4870a6" : "#121720" }
            GradientStop { position: 1.0; color: root.isLight ? "#3f6599" : "#232b38" }
        }
    }

    Rectangle {
        visible: !root.isRetro && area.containsMouse
        anchors.fill: parent
        radius: parent.radius
        color: theme.surfaceHover
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 8

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 9
            height: 9
            radius: 4.5
            color: "#ff453a"

            SequentialAnimation on opacity {
                running: root.visible
                loops: Animation.Infinite
                NumberAnimation { from: 1.0; to: 0.35; duration: 1200; easing.type: Easing.InOutSine }
                NumberAnimation { from: 0.35; to: 1.0; duration: 1200; easing.type: Easing.InOutSine }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.format(root.elapsed)
            color: root.isRetro ? "#ffffff" : theme.text
            font.family: theme.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰓛"
            color: root.isRetro ? "#ffffff" : theme.text
            font.family: "GeistMono Nerd Font Propo"
            font.pixelSize: 14
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.stopClicked()
    }
}
