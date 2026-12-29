import QtQuick
import QtQuick.Effects
import Qt5Compat.GraphicalEffects

// Clear Liquid Glass capsule: frosts what is behind it, with white highlights and no accent colour.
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
        // Smoke, so white content stays readable over a bright wallpaper
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.34)
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.20) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.07) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.11) }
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
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.55) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.16) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.28) }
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
