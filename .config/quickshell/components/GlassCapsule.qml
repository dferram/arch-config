import QtQuick
import QtQuick.Effects
import Qt5Compat.GraphicalEffects

// Dark Liquid Glass capsule: frosts and darkens what is behind it, with no accent colour.
Item {
    id: capsule

    property Item lensSource: null        // backdrop item seen through the glass
    property rect lensRect: Qt.rect(0, 0, width, height)
    property real radius: height / 2

    Item {
        id: glass
        anchors.fill: parent
        visible: false

        Item {
            id: lens
            anchors.fill: parent
            visible: false
            ShaderEffectSource {
                anchors.fill: parent
                sourceItem: capsule.lensSource
                sourceRect: capsule.lensRect
                smooth: true
            }
        }
        MultiEffect {
            anchors.fill: parent
            source: lens
            blurEnabled: true
            blur: 1.0
            blurMax: 16
            saturation: -0.35
        }
        // Smoke: keeps the glass dark even over a white wallpaper
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0.03, 0.035, 0.05, 0.68)
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.12) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.05) }
            }
        }
    }

    Rectangle {
        id: shape
        anchors.fill: parent
        radius: capsule.radius
        visible: false
    }

    OpacityMask {
        anchors.fill: parent
        source: glass
        maskSource: shape
    }

    // White rim, brightest along the top edge
    Item {
        id: rim
        anchors.fill: parent
        visible: false
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.38) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.10) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.18) }
            }
        }
    }
    Rectangle {
        id: rimShape
        anchors.fill: parent
        radius: capsule.radius
        color: "transparent"
        border.width: 1
        border.color: "#ffffff"
        visible: false
    }
    OpacityMask {
        anchors.fill: parent
        source: rim
        maskSource: rimShape
    }
}
