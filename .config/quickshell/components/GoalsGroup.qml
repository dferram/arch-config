import QtQuick

// iOS 6 grouped card of the goal widgets in Retro. A fill turns it into a glossy pressed face.
Rectangle {
    id: group
    required property var card
    property bool hovered: false
    property color fill: "transparent"

    radius: 10
    color: hovered ? (card.isLight ? "#eef2f8" : "#1d293a") : (card.isLight ? "#ffffff" : "#151e2b")
    border.width: 1
    border.color: card.isLight ? "#b9c2ce" : "#2c3c52"

    // Gradient in its own item: clearing a gradient on a translucent Rectangle leaves a hole after a live theme switch
    Rectangle {
        visible: group.fill.a > 0
        anchors.fill: parent
        topLeftRadius: group.topLeftRadius
        topRightRadius: group.topRightRadius
        bottomLeftRadius: group.bottomLeftRadius
        bottomRightRadius: group.bottomRightRadius
        border.width: 1
        border.color: Qt.darker(group.fill, 1.7)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.lighter(group.fill, 1.25) }
            GradientStop { position: 0.49; color: Qt.lighter(group.fill, 1.06) }
            GradientStop { position: 0.50; color: group.fill }
            GradientStop { position: 1.0; color: Qt.darker(group.fill, 1.2) }
        }
    }
}
