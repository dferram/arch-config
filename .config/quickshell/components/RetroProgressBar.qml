import QtQuick

// iOS 6 glossy segmented progress bar: recessed inset track + ribbed glossy
// fill (blue / amber / red by level). Falls back to a flat rounded bar
// (colors via flat* props) when isRetro is false.
Item {
    id: bar

    property real value: 0            // 0..100
    property bool isRetro: false
    property bool isLight: false
    property int level: 0             // 0 = blue, 1 = amber, 2 = red, 3 = green
    property color tint: "transparent"    // any other colour, instead of the level
    property real flatRadius: 2.5
    property color flatTrackColor: "transparent"
    property color flatFillStart: "#334155"
    property color flatFillEnd: "#0f172a"

    readonly property real clamped: Math.min(100, Math.max(0, value))
    readonly property color fTop:  tint.a > 0 ? Qt.lighter(tint, 1.35) : level === 3 ? "#a9dd9f" : level === 2 ? "#f69e92" : level === 1 ? "#f2c26e" : "#9ebae0"
    readonly property color fMidA: tint.a > 0 ? tint : level === 3 ? "#6dbd62" : level === 2 ? "#dd6254" : level === 1 ? "#e09a3e" : "#6e93c2"
    readonly property color fMidB: tint.a > 0 ? Qt.darker(tint, 1.12) : level === 3 ? "#55a84a" : level === 2 ? "#cb4638" : level === 1 ? "#cf852e" : "#5b81b3"
    readonly property color fBot:  tint.a > 0 ? Qt.darker(tint, 1.5) : level === 3 ? "#3b8233" : level === 2 ? "#a23327" : level === 1 ? "#a8661d" : "#4c70a1"
    readonly property color fEdge: tint.a > 0 ? Qt.darker(tint, 2) : level === 3 ? "#2a5e25" : level === 2 ? "#7c241c" : level === 1 ? "#6e4712" : "#32527e"

    implicitWidth: 100
    implicitHeight: isRetro ? 14 : 6

    // ---- Flat (glass) variant ----
    Rectangle {
        visible: !bar.isRetro
        anchors.fill: parent
        radius: bar.flatRadius
        color: bar.flatTrackColor

        Rectangle {
            width: Math.max(4, parent.width * bar.clamped / 100.0)
            height: parent.height
            radius: bar.flatRadius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: bar.flatFillStart }
                GradientStop { position: 1.0; color: bar.flatFillEnd }
            }
            Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        }
    }

    // ---- Retro iOS 6 variant ----
    Rectangle {
        id: track
        visible: bar.isRetro
        anchors.fill: parent
        radius: 8
        border.width: 1
        border.color: bar.isLight ? "#7d8ea3" : "#04070d"
        gradient: Gradient {
            GradientStop { position: 0.0; color: bar.isLight ? "#e2e8f0" : "#0a101b" }
            GradientStop { position: 1.0; color: bar.isLight ? "#b9c4d2" : "#101928" }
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
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, bar.isLight ? 0.18 : 0.40) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Glossy segmented fill
        Rectangle {
            id: fill
            x: 2
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(5, (track.width - 4) * bar.clamped / 100.0)
            height: track.height - 4
            radius: 5
            clip: true
            border.width: 1
            border.color: bar.fEdge
            gradient: Gradient {
                GradientStop { position: 0.0;  color: bar.fTop }
                GradientStop { position: 0.49; color: bar.fMidA }
                GradientStop { position: 0.50; color: bar.fMidB }
                GradientStop { position: 1.0;  color: bar.fBot }
            }
            Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

            // Vertical segment ribs
            Repeater {
                model: Math.floor(fill.width / 9)
                Rectangle {
                    x: index * 9 + 8
                    width: 1
                    height: fill.height
                    color: Qt.rgba(0, 0, 0, 0.12)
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
}
