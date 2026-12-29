import QtQuick
import "../theme"

Item {
    id: root

    property string icon: ""
    property string label: ""
    property string tooltip: ""
    property bool selected: false
    property bool isRetro: false
    property bool isLight: false
    property color iconColor: "#ffffff"
    signal clicked()

    implicitHeight: 32
    implicitWidth: label === "" ? 32 : content.implicitWidth + 22

    Theme { id: theme }

    Rectangle {
        anchors.fill: parent
        radius: root.isRetro ? 6 : theme.radiusSmall
        color: {
            if (root.isRetro) return "transparent";
            if (root.selected) return theme.surfaceActive;
            return area.containsMouse ? theme.surface : "transparent";
        }
        border.width: root.isRetro && (root.selected || area.containsMouse) ? 1 : 0
        border.color: root.isLight ? "#1e3759" : "#000000"

        Rectangle {
            visible: root.isRetro && (root.selected || area.containsMouse)
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.selected ? (root.isLight ? "#294975" : "#0a0e15") : (root.isLight ? "#84a6d1" : "#525d6e") }
                GradientStop { position: 0.49; color: root.selected ? (root.isLight ? "#355a8c" : "#121720") : (root.isLight ? "#5b83b6" : "#2f3846") }
                GradientStop { position: 1.0; color: root.selected ? (root.isLight ? "#4a73a8" : "#232b38") : (root.isLight ? "#3f6599" : "#232b38") }
            }
        }
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 7

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            color: root.iconColor
            font.family: "GeistMono Nerd Font Propo"
            font.pixelSize: 16
        }

        Text {
            visible: root.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: "#ffffff"
            font.family: theme.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    Timer {
        id: tipDelay
        interval: 500
        running: area.containsMouse
    }

    Rectangle {
        visible: root.tooltip !== "" && area.containsMouse && !tipDelay.running
        anchors.top: parent.bottom
        anchors.topMargin: 12
        anchors.horizontalCenter: parent.horizontalCenter
        width: tip.implicitWidth + 16
        height: 24
        radius: 6
        color: "#f0121520"
        border.width: 1
        border.color: theme.border

        Text {
            id: tip
            anchors.centerIn: parent
            text: root.tooltip
            color: "#ffffff"
            font.family: theme.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
        }
    }
}
