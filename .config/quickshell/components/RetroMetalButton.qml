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
    property color flatColor: "transparent"
    property color flatBorder: "transparent"
    property real flatRadius: 8
    property real retroRadius: 7
    property real flatBorderWidth: 1
    property color accentEdge: "#00000000"

    radius: isRetro ? retroRadius : flatRadius
    color: isRetro ? "transparent" : flatColor
    border.color: isRetro
                  ? (accentEdge.a > 0 ? accentEdge : (isLight ? "#94a3b8" : "#475569"))
                  : flatBorder
    border.width: isRetro ? 1.2 : flatBorderWidth
    gradient: isRetro ? faceGrad : null

    Gradient {
        id: faceGrad
        GradientStop { position: 0.0; color: face.hovered ? (face.isLight ? "#ffffff" : "#525d6e") : (face.isLight ? "#eef3f9" : "#424c5c") }
        GradientStop { position: 0.49; color: face.hovered ? (face.isLight ? "#e2e9f2" : "#333d4c") : (face.isLight ? "#d4dde9" : "#242c38") }
        GradientStop { position: 0.50; color: face.hovered ? (face.isLight ? "#cfd9e6" : "#1a222d") : (face.isLight ? "#b9c6d7" : "#0e131b") }
        GradientStop { position: 1.0; color: face.hovered ? (face.isLight ? "#dde5ef" : "#2a3442") : (face.isLight ? "#cfd9e6" : "#1c232e") }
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
