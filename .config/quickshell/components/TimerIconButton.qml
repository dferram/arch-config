import QtQuick

Rectangle {
    id: button

    required property var theme
    property bool retro: false
    property string icon: ""
    property color iconColor: retro ? (theme.isLight ? "#4c566c" : "#8fa1b5") : theme.textSub
    property int iconSize: 16
    signal clicked()

    readonly property var shapes: ({
        play: "<polygon points='7 4 20 12 7 20' fill='currentColor' stroke='none'/>",
        pause: "<rect x='6' y='5' width='4' height='14' rx='1' fill='currentColor' stroke='none'/><rect x='14' y='5' width='4' height='14' rx='1' fill='currentColor' stroke='none'/>",
        reset: "<path d='M3 12a9 9 0 1 0 3-6.7L3 8'/><path d='M3 3v5h5'/>",
        plusOne: "<path d='M2 12h10M7 7v10M16 9.5l4-2.5v11'/>",
        close: "<path d='M6 6l12 12M18 6 6 18'/>"
    })

    function svg(name, color) {
        const col = theme.urlColor(color);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='48' height='48' color='" + col + "' fill='none' stroke='" + col + "' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'>" + (shapes[name] || "").replace(/currentColor/g, col) + "</svg>";
    }

    implicitWidth: 34
    implicitHeight: 34
    radius: height / 2
    opacity: enabled ? 1 : 0.45
    color: retro
        ? (ma.containsMouse ? (theme.isLight ? "#eef2f8" : "#1d293a") : (theme.isLight ? "#ffffff" : "#151e2b"))
        : (ma.containsMouse ? theme.surfaceHover : theme.surface)
    border.width: retro ? 1 : 0
    border.color: theme.isLight ? "#b9c2ce" : "#243244"

    Image {
        anchors.centerIn: parent
        width: button.iconSize
        height: button.iconSize
        source: button.icon ? button.svg(button.icon, button.iconColor) : ""
        sourceSize: Qt.size(48, 48)
        smooth: true
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
