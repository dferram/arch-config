import QtQuick
import QtQuick.Effects
import Qt5Compat.GraphicalEffects

// Liquid Glass capsule with the same material as the GlassClock digits. Always white:
// it frosts what is behind it and takes no accent colour.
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
            // Muted, so the glass stays pale whatever the wallpaper is
            saturation: -0.7
            contrast: -0.5
        }
        // Smoke, so white content stays readable over a bright wallpaper
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.06)
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.58) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.36) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.48) }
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

    // Bevel: bright edge at the top left, dark edge at the bottom right
    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        radius: capsule.radius + 1
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, 0.22)
    }
    Item {
        id: rim
        anchors.fill: parent
        visible: false
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.90) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.55) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.80) }
            }
        }
    }
    Rectangle {
        id: rimShape
        anchors.fill: parent
        radius: capsule.radius
        color: "transparent"
        border.width: 1.2
        border.color: "#ffffff"
        visible: false
    }
    OpacityMask {
        anchors.fill: parent
        source: rim
        maskSource: rimShape
    }
}
