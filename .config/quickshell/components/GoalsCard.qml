import QtQuick
import "../theme"

// Card shared by the goal widgets: the usual glass, or the usual chrome with a title bar in Retro.
Rectangle {
    id: card

    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    property bool isLive: true
    property string retroTitle: ""
    readonly property bool isLight: widgetColorMode === "light"
    readonly property bool isRetro: widgetTheme === "retro"
    readonly property var overlay: hoverArea.wrapper ? hoverArea.wrapper.overlay : null
    readonly property bool editing: !!(overlay && overlay.showGridGuide)

    readonly property color ink: isLight ? "#0f172a" : "#ffffff"
    readonly property color inkMuted: isLight ? "#475569" : "#b8c2d0"
    readonly property color well: isLight ? "#ffffff" : (isRetro ? "#0b111a" : Qt.rgba(1, 1, 1, 0.06))
    readonly property color wellHover: isLight ? "#eef2f8" : (isRetro ? "#1d293a" : theme.surface)
    readonly property color track: isLight ? "#b9c2ce" : (isRetro ? "#243244" : Qt.rgba(1, 1, 1, 0.16))
    readonly property color divider: isLight ? "#d5dbe3" : "#2a384b"
    readonly property real retroHeader: isRetro ? 38 : 0
    readonly property real wellRadius: isRetro ? 10 : 12
    readonly property string fontFamily: theme.fontFamily

    default property alias content: body.data

    Theme { id: theme; isLight: card.isLight }

    radius: 20
    color: widgetTheme === "glass" ? theme.widgetGlass : "transparent"
    border.width: widgetTheme === "glass" ? 1 : 0
    border.color: theme.borderSubtle
    clip: true

    WidgetThemeBackdrop {
        widgetTheme: card.widgetTheme
        widgetColorMode: card.widgetColorMode
        retroHeaderHeight: card.retroHeader
        retroRivets: "none"
    }

    WidgetDragArea { id: hoverArea }

    Text {
        visible: card.isRetro
        height: card.retroHeader
        x: 16
        width: parent.width - 32
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
        text: card.retroTitle
        color: "#ffffff"
        style: Text.Raised
        styleColor: Qt.rgba(0, 0, 0, 0.45)
        font.family: card.fontFamily
        font.pixelSize: 16
        font.weight: Font.Bold
        font.features: { "tnum": 1 }
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.topMargin: card.retroHeader
    }
}
