import QtQuick

// Button of the goal widgets: flat in Glass, glossy metal in Retro.
RetroMetalButton {
    id: button
    required property var card
    property string label: ""
    property color tint: "transparent"    // fill of the main action
    readonly property bool primary: tint.a > 0
    signal clicked()

    height: 40
    isRetro: card.isRetro
    isLight: card.isLight && !primary
    hovered: area.containsMouse
    pressed: area.pressed
    flatRadius: 10
    flatBorder: Qt.rgba(1, 1, 1, primary ? 0 : 0.11)
    flatColor: primary ? (hovered ? Qt.lighter(tint, 1.12) : tint) : (hovered ? card.wellHover : card.well)

    Text {
        anchors.centerIn: parent
        text: button.label
        color: button.isRetro ? (button.isLight && !button.danger ? "#1e293b" : "#ffffff") : (button.primary ? "#08231d" : (button.danger ? "#ff8a80" : button.card.ink))
        font.family: button.card.fontFamily
        font.pixelSize: 15
        font.weight: Font.DemiBold
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
