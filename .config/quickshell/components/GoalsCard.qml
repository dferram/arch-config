import QtQuick
import "../theme"

// Card shared by the goal widgets: near-black and borderless in Glass, the usual chrome in Retro.
Rectangle {
    id: card

    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    property bool isLive: true
    readonly property bool isLight: widgetColorMode === "light"
    readonly property bool isRetro: widgetTheme === "retro"
    readonly property bool editing: !!(hoverArea.wrapper && hoverArea.wrapper.overlay.showGridGuide)

    readonly property color ink: isLight ? "#0f172a" : "#ffffff"
    readonly property color inkMuted: isLight ? "#475569" : "#98989d"
    readonly property color well: isLight ? "#ffffff" : (isRetro ? "#0b111a" : "#1b1b1d")
    readonly property color wellHover: isLight ? "#eef2f8" : (isRetro ? "#1d293a" : "#242427")
    readonly property color track: isLight ? "#b9c2ce" : (isRetro ? "#243244" : "#29292c")
    readonly property real wellRadius: isRetro ? 10 : 16
    readonly property string fontFamily: theme.fontFamily

    default property alias content: body.data

    Theme { id: theme; isLight: card.isLight }

    radius: isRetro ? 20 : 28
    color: isRetro ? "transparent" : Qt.rgba(0.047, 0.047, 0.051, 0.94)
    clip: true

    WidgetThemeBackdrop {
        visible: card.isRetro
        widgetTheme: card.widgetTheme
        widgetColorMode: card.widgetColorMode
        retroHeaderHeight: 0
        retroRivets: "none"
    }

    WidgetDragArea { id: hoverArea }

    Item {
        id: body
        anchors.fill: parent
    }
}
