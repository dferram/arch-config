import QtQuick

// Shared Retro Mac OS X / iOS 6 glossy brushed-metal backdrop for top-bar popups.
Item {
    id: backdrop
    anchors.fill: parent
    z: 0
    visible: isRetro

    property bool isRetro: false
    property bool isLight: false
    property real cardRadius: 12

    Rectangle {
        anchors.fill: parent
        radius: backdrop.cardRadius
        gradient: Gradient {
            GradientStop { position: 0.0; color: backdrop.isLight ? "#dce3ec" : "#273446" }
            GradientStop { position: 0.25; color: backdrop.isLight ? "#cfd8e4" : "#1a2636" }
            GradientStop { position: 1.0; color: backdrop.isLight ? "#bec9d8" : "#0e151f" }
        }
        border.width: 1.5
        border.color: backdrop.isLight ? "#94a3b8" : "#475569"

        // Classic Aqua / iOS 6 curved top specular highlight
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 2
            height: Math.min(44, parent.height * 0.32)
            radius: Math.max(0, backdrop.cardRadius - 2)
            gradient: Gradient {
                GradientStop { position: 0.0; color: backdrop.isLight ? Qt.rgba(1, 1, 1, 0.46) : Qt.rgba(1, 1, 1, 0.22) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }

        // Crisp inner bevel
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1.5
            radius: Math.max(0, backdrop.cardRadius - 1.5)
            color: "transparent"
            border.width: 1
            border.color: backdrop.isLight ? Qt.rgba(1, 1, 1, 0.80) : Qt.rgba(1, 1, 1, 0.16)
        }
    }
}
