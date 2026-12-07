import QtQuick
import Qt5Compat.GraphicalEffects

// Shared Retro Mac OS X / iOS 6 glossy brushed-metal backdrop for top-bar popups.
Item {
    id: backdrop
    anchors.fill: parent
    z: 0
    visible: isRetro

    property bool isRetro: false
    property bool isLight: false
    property real cardRadius: 12
    property real retroHeaderHeight: 42

    Item {
        anchors.fill: parent
        layer.enabled: backdrop.isRetro
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: backdrop.width
                height: backdrop.height
                radius: backdrop.cardRadius
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: backdrop.cardRadius
            gradient: Gradient {
                GradientStop { position: 0.0; color: backdrop.isLight ? "#dce4ee" : "#151e2a" }
                GradientStop { position: 1.0; color: backdrop.isLight ? "#cbd5e2" : "#0b1018" }
            }

            // Subtle iOS 6 vertical pinstripe texture in body
            Row {
                anchors.fill: parent
                anchors.topMargin: backdrop.retroHeaderHeight
                spacing: 3
                opacity: backdrop.isLight ? 0.38 : 0.14
                Repeater {
                    model: 90
                    Rectangle {
                        width: 1
                        height: parent.height
                        color: backdrop.isLight ? "#ffffff" : "#334155"
                    }
                }
            }

            // Classic iOS 6 / Mac OS X Aqua top navigation header bar
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: backdrop.retroHeaderHeight
                gradient: Gradient {
                    GradientStop { position: 0.0; color: backdrop.isLight ? "#9ebae0" : "#334357" }
                    GradientStop { position: 0.49; color: backdrop.isLight ? "#6e93c2" : "#222f40" }
                    GradientStop { position: 0.50; color: backdrop.isLight ? "#5b81b3" : "#1a2533" }
                    GradientStop { position: 1.0; color: backdrop.isLight ? "#4c70a1" : "#131c27" }
                }

                // Top specular highlight
                Rectangle {
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    height: 1
                    color: backdrop.isLight ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(1, 1, 1, 0.24)
                }
                // Bottom separator shadow
                Rectangle {
                    anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                    height: 1
                    color: backdrop.isLight ? "#43648f" : "#090d14"
                }
            }
        }
    }

    // Crisp outer border & inner bevel drawn cleanly on top of the masked backdrop
    Rectangle {
        anchors.fill: parent
        radius: backdrop.cardRadius
        color: "transparent"
        border.width: 1.5
        border.color: backdrop.isLight ? "#8a9bb0" : "#3b4c63"

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, backdrop.cardRadius - 1)
            color: "transparent"
            border.width: 1
            border.color: backdrop.isLight ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.12)
        }
    }
}
