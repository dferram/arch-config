import QtQuick

// Ruled lines and header band, shared by both Retro cards
Item {
    id: decor
    property bool isLight: false
    anchors.fill: parent

    // Subtle horizontal ruled notebook lines across the paper
    Column {
        anchors.top: parent.top
        anchors.topMargin: 64
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 19

        Repeater {
            model: 8
            delegate: Rectangle {
                width: parent.width
                height: 1
                color: decor.isLight ? Qt.rgba(146/255, 64/255, 14/255, 0.13) : Qt.rgba(1, 1, 1, 0.06)
            }
        }
    }

    // Rich Glossy Brown Leather (Dark) or Soft Warm Cream (Light) Top Header Bar
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 44
        gradient: Gradient {
            GradientStop { position: 0.0; color: decor.isLight ? "#fde68a" : "#78350f" }
            GradientStop { position: 0.48; color: decor.isLight ? "#fcd34d" : "#5c280b" }
            GradientStop { position: 1.0; color: decor.isLight ? "#fbbf24" : "#451a03" }
        }
    }

    // Subtle stitched accent line under header
    Rectangle {
        anchors.top: parent.top
        anchors.topMargin: 44
        anchors.left: parent.left
        anchors.right: parent.right
        height: 2
        color: decor.isLight ? "#f59e0b" : "#92400e"
    }
}
