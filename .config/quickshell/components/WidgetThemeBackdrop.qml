import QtQuick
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
    property string retroRivets: "bottom"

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

    // 2. Retro card: shared iOS 6 chrome
    RetroWidgetChrome {
        visible: backdrop.widgetTheme === "retro"
        isLight: backdrop.isLight
        cardRadius: backdrop.cardRadius
        headerHeight: backdrop.retroHeaderHeight
        headerTop: backdrop.retroHeaderTop
        headerBot: backdrop.retroHeaderBot
        rivets: backdrop.retroRivets
    }
}
