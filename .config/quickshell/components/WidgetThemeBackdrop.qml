import QtQuick
import Qt5Compat.GraphicalEffects
import "../theme"

Item {
    id: backdrop
    anchors.fill: parent
    z: 0

    property string widgetTheme: "dynamic"
    property real cardRadius: 20
    property real retroHeaderHeight: 38
    property color retroHeaderTop: "#3b5978"
    property color retroHeaderBot: "#1e324a"

    Theme { id: theme }

    // 1. Dynamic Wallpaper-Tinted Luminous Frosted Glass
    Rectangle {
        visible: backdrop.widgetTheme === "dynamic"
        anchors.fill: parent
        radius: backdrop.cardRadius
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: Qt.rgba(
                    Math.min(1, theme.blue.r * 0.55 + 0.10),
                    Math.min(1, theme.blue.g * 0.55 + 0.10),
                    Math.min(1, theme.blue.b * 0.55 + 0.10),
                    0.56
                )
            }
            GradientStop {
                position: 1.0
                color: Qt.rgba(
                    Math.min(1, theme.blueDeep.r * 0.70 + 0.05),
                    Math.min(1, theme.blueDeep.g * 0.70 + 0.05),
                    Math.min(1, theme.blueDeep.b * 0.70 + 0.05),
                    0.68
                )
            }
        }
        border.width: 1
        border.color: Qt.rgba(theme.blueLight.r, theme.blueLight.g, theme.blueLight.b, 0.50)
    }

    // 2. Retro Mac OS X Tiger Dashboard Card (Cleanly Masked Corners, Zero Protruding Lines)
    Item {
        visible: backdrop.widgetTheme === "retro"
        anchors.fill: parent

        Item {
            id: retroClipped
            anchors.fill: parent
            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: retroClipped.width
                    height: retroClipped.height
                    radius: backdrop.cardRadius
                }
            }

            // Deep Mac OS X Dashboard Blue-Charcoal Carbon Base
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#1a2636" }
                    GradientStop { position: 1.0; color: "#0e151f" }
                }
            }

            // Classic Glossy Aqua Header Bar (100% clipped inside card corners)
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: backdrop.retroHeaderHeight
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.lighter(backdrop.retroHeaderTop, 1.15) }
                    GradientStop { position: 0.48; color: backdrop.retroHeaderTop }
                    GradientStop { position: 0.50; color: backdrop.retroHeaderBot }
                    GradientStop { position: 1.0; color: Qt.darker(backdrop.retroHeaderBot, 1.15) }
                }
            }

            // Header bottom divider
            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: backdrop.retroHeaderHeight
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Qt.rgba(1, 1, 1, 0.16)
            }
        }

        // Crisp metallic outer rim
        Rectangle {
            anchors.fill: parent
            radius: backdrop.cardRadius
            color: "transparent"
            border.width: 1.5
            border.color: "#64748b"
        }
    }
}
