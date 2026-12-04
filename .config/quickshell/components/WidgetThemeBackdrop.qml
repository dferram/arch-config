import QtQuick
import Qt5Compat.GraphicalEffects
import "../theme"

Item {
    id: backdrop
    anchors.fill: parent
    z: 0

    property string widgetTheme: "dynamic"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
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

            // Deep Mac OS X Dashboard Blue-Charcoal Carbon Base (Dark) or Brushed Paper Base (Light)
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: backdrop.isLight ? "#dce3ec" : "#1a2636" }
                    GradientStop { position: 1.0; color: backdrop.isLight ? "#c1cbd9" : "#0e151f" }
                }
            }

            // Classic Glossy Aqua Header Bar (100% clipped inside card corners)
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: backdrop.retroHeaderHeight
                gradient: Gradient {
                    GradientStop {
                        position: 0.0
                        color: backdrop.isLight
                            ? Qt.rgba(backdrop.retroHeaderTop.r * 0.16 + 0.72, backdrop.retroHeaderTop.g * 0.16 + 0.72, backdrop.retroHeaderTop.b * 0.16 + 0.72, 1.0)
                            : Qt.lighter(backdrop.retroHeaderTop, 1.15)
                    }
                    GradientStop {
                        position: 0.48
                        color: backdrop.isLight
                            ? Qt.rgba(backdrop.retroHeaderTop.r * 0.22 + 0.65, backdrop.retroHeaderTop.g * 0.22 + 0.65, backdrop.retroHeaderTop.b * 0.22 + 0.65, 1.0)
                            : backdrop.retroHeaderTop
                    }
                    GradientStop {
                        position: 0.50
                        color: backdrop.isLight
                            ? Qt.rgba(backdrop.retroHeaderBot.r * 0.24 + 0.61, backdrop.retroHeaderBot.g * 0.24 + 0.61, backdrop.retroHeaderBot.b * 0.24 + 0.61, 1.0)
                            : backdrop.retroHeaderBot
                    }
                    GradientStop {
                        position: 1.0
                        color: backdrop.isLight
                            ? Qt.rgba(backdrop.retroHeaderBot.r * 0.20 + 0.64, backdrop.retroHeaderBot.g * 0.20 + 0.64, backdrop.retroHeaderBot.b * 0.20 + 0.64, 1.0)
                            : Qt.darker(backdrop.retroHeaderBot, 1.15)
                    }
                }

                // Classic Aqua Top Specular Glass Reflection
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: parent.height * 0.50
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: backdrop.isLight ? Qt.rgba(1, 1, 1, 0.46) : Qt.rgba(1, 1, 1, 0.38) }
                        GradientStop { position: 1.0; color: backdrop.isLight ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.06) }
                    }
                }
            }

            // Classic Mac OS X Etched Groove Divider + Drop Shadow below Header
            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: backdrop.retroHeaderHeight
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: backdrop.isLight ? Qt.rgba(0, 0, 0, 0.26) : Qt.rgba(0, 0, 0, 0.65)
            }
            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: backdrop.retroHeaderHeight + 1
                anchors.left: parent.left
                anchors.right: parent.right
                height: 6
                gradient: Gradient {
                    GradientStop { position: 0.0; color: backdrop.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(0, 0, 0, 0.36) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }

        // Crisp 3D metallic outer rim + bright inner bevel highlight + bottom Dashboard rivets
        Rectangle {
            anchors.fill: parent
            radius: backdrop.cardRadius
            color: "transparent"
            border.width: 2
            border.color: backdrop.isLight ? "#94a3b8" : "#475569"

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: Math.max(0, backdrop.cardRadius - 2)
                color: "transparent"
                border.width: 1
                border.color: backdrop.isLight ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.24)
            }

            Repeater {
                model: [
                    { "lx": 9 },
                    { "lx": -1 }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: 5
                    height: 5
                    radius: 2.5
                    x: modelData.lx > 0 ? modelData.lx : (parent.width - 14)
                    y: parent.height - 14
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: backdrop.isLight ? "#f1f5f9" : "#94a3b8" }
                        GradientStop { position: 1.0; color: backdrop.isLight ? "#94a3b8" : "#334155" }
                    }
                    border.width: 0.6
                    border.color: backdrop.isLight ? "#64748b" : "#0f172a"
                }
            }
        }
    }
}
