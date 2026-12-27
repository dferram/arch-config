import QtQuick

// Raised brushed-metal button face (Mac OS X Aqua / iOS 6) for retro popups.
// Behaves like a Rectangle: pass the normal flat styling through flatColor /
// flatBorder / flatRadius and it switches to a beveled metal face + gloss cap
// when isRetro is true.
Rectangle {
    id: face

    property bool isRetro: false
    property bool isLight: false
    property bool hovered: false
    property bool pressed: false
    property bool danger: false
    property color flatColor: "transparent"
    property color flatBorder: "transparent"
    property real flatRadius: 8
    property real retroRadius: 7
    property real flatBorderWidth: 1
    property color accentEdge: "#00000000"

    radius: isRetro ? retroRadius : flatRadius
    color: isRetro ? "transparent" : flatColor
    border.color: isRetro
                  ? (accentEdge.a > 0 ? accentEdge : (isLight ? "#94a3b8" : "#32527e"))
                  : flatBorder
    border.width: isRetro ? 1.2 : flatBorderWidth

    // iOS 6 blue face in Dark; brushed light metal in Light; red when danger.
    Gradient {
        id: faceGrad
        GradientStop { position: 0.0; color: face.danger ? (face.hovered ? "#ff9c8f" : "#f2837a") : (face.hovered ? (face.isLight ? "#ffffff" : "#9ebae0") : (face.isLight ? "#eef3f9" : "#84a6d1")) }
        GradientStop { position: 0.49; color: face.danger ? (face.hovered ? "#f17364" : "#db564a") : (face.hovered ? (face.isLight ? "#e2e9f2" : "#6e93c2") : (face.isLight ? "#d4dde9" : "#5b83b6")) }
        GradientStop { position: 0.50; color: face.danger ? (face.hovered ? "#e15343" : "#c94536") : (face.hovered ? (face.isLight ? "#cfd9e6" : "#527db0") : (face.isLight ? "#b9c6d7" : "#4870a6")) }
        GradientStop { position: 1.0; color: face.danger ? (face.hovered ? "#c23b2d" : "#a93227") : (face.hovered ? (face.isLight ? "#dde5ef" : "#4a73a8") : (face.isLight ? "#cfd9e6" : "#3f6599")) }
    }

    // Gradient in its own item: clearing a gradient on a translucent Rectangle leaves a hole after a live theme switch
    Rectangle {
        visible: face.isRetro
        anchors.fill: parent
        radius: parent.radius
        gradient: faceGrad
        border.width: parent.border.width
        border.color: parent.border.color
    }

    // Curved specular gloss cap
    Rectangle {
        visible: face.isRetro
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 1.5
        anchors.leftMargin: 1.5
        anchors.rightMargin: 1.5
        height: Math.max(3, parent.height * 0.44)
        radius: Math.max(1.5, Math.min(face.radius - 1, height / 2))
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, face.isLight ? 0.55 : 0.30) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.03) }
        }
    }

    scale: face.pressed ? 0.96 : 1.0
    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
}
