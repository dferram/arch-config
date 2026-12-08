import QtQuick

// iOS 6 glossy segmented battery meter: recessed battery shell, ribbed
// glossy fill and a positive-terminal nub on the right. Falls back to a
// flat rounded progress bar (colors via flat* props) when isRetro is false.
Item {
    id: meter

    property real value: 0            // 0..100
    property bool isRetro: false
    property bool isLight: false
    property real flatRadius: 2.5
    property color flatTrackColor: "transparent"
    property color flatFillStart: "#334155"
    property color flatFillEnd: "#0f172a"

    readonly property real clamped: Math.min(100, Math.max(0, value))
    readonly property bool low: clamped <= 20

    implicitWidth: 100
    implicitHeight: isRetro ? 16 : 5

    // ---- Flat (glass) variant ----
    Rectangle {
        visible: !meter.isRetro
        anchors.fill: parent
        radius: meter.flatRadius
        color: meter.flatTrackColor

        Rectangle {
            width: Math.max(4, parent.width * meter.clamped / 100.0)
            height: parent.height
            radius: meter.flatRadius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: meter.flatFillStart }
                GradientStop { position: 1.0; color: meter.flatFillEnd }
            }
            Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        }
    }

    // ---- Retro iOS 6 variant ----
    Row {
        visible: meter.isRetro
        anchors.fill: parent
        spacing: 2

        // Recessed battery shell
        Rectangle {
            id: shell
            width: parent.width - nub.width - parent.spacing
            height: parent.height
            radius: 7
            border.width: 1
            border.color: meter.isLight ? "#7d8ea3" : "#04070d"
            gradient: Gradient {
                GradientStop { position: 0.0; color: meter.isLight ? "#e2e8f0" : "#0a101b" }
                GradientStop { position: 1.0; color: meter.isLight ? "#b9c4d2" : "#101928" }
            }

            // Inner top shadow (inset depth)
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 1
                height: 5
                radius: 5
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, meter.isLight ? 0.18 : 0.40) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // Glossy segmented fill
            Rectangle {
                id: fill
                x: 2
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(5, (shell.width - 4) * meter.clamped / 100.0)
                height: shell.height - 4
                radius: 4
                clip: true
                border.width: 1
                border.color: meter.low ? "#86291e" : "#2e5c17"
                gradient: Gradient {
                    GradientStop { position: 0.0;  color: meter.low ? "#f69e92" : "#a4dc7c" }
                    GradientStop { position: 0.49; color: meter.low ? "#d9655a" : "#74bd42" }
                    GradientStop { position: 0.50; color: meter.low ? "#c94b40" : "#5da22f" }
                    GradientStop { position: 1.0;  color: meter.low ? "#a03226" : "#417e1d" }
                }
                Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

                // Vertical segment ribs
                Repeater {
                    model: Math.floor(fill.width / 9)
                    Rectangle {
                        x: index * 9 + 8
                        width: 1
                        height: fill.height
                        color: Qt.rgba(0, 0, 0, 0.14)
                    }
                }

                // Top gloss cap
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: parent.height * 0.5
                    radius: fill.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.45) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                    }
                }
            }
        }

        // Positive terminal nub
        Rectangle {
            id: nub
            width: 4
            height: Math.max(6, parent.height * 0.44)
            anchors.verticalCenter: parent.verticalCenter
            radius: 2
            border.width: 1
            border.color: meter.isLight ? "#7d8ea3" : "#04070d"
            gradient: Gradient {
                GradientStop { position: 0.0; color: meter.isLight ? "#d5dde8" : "#131c2a" }
                GradientStop { position: 1.0; color: meter.isLight ? "#aab5c4" : "#0a0f18" }
            }
        }
    }
}
