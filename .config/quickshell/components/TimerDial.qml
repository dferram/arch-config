import QtQuick
import QtQuick.Shapes

Item {
    id: dial

    property real progress: 1
    property bool animate: false
    property color ringColor: "#ffffff"
    property color textColor: "#ffffff"
    property color captionColor: "#ffffff"
    property string timeText: ""
    property string caption: ""
    property string fontFamily: "sans-serif"

    property real shown: progress
    Behavior on shown {
        enabled: dial.animate
        NumberAnimation { duration: 500 }
    }

    implicitWidth: 176
    implicitHeight: 176

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Qt.rgba(dial.ringColor.r, dial.ringColor.g, dial.ringColor.b, 0.18)
            strokeWidth: 6
            fillColor: "transparent"
            PathAngleArc {
                centerX: dial.width / 2; centerY: dial.height / 2
                radiusX: dial.width / 2 - 3; radiusY: dial.height / 2 - 3
                startAngle: -90; sweepAngle: 360
            }
        }

        ShapePath {
            strokeColor: dial.shown > 0.001 ? dial.ringColor : "transparent"
            strokeWidth: 6
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"
            PathAngleArc {
                centerX: dial.width / 2; centerY: dial.height / 2
                radiusX: dial.width / 2 - 3; radiusY: dial.height / 2 - 3
                startAngle: -90; sweepAngle: 360 * Math.max(0, Math.min(1, dial.shown))
            }
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: dial.timeText
            color: dial.textColor
            font.family: dial.fontFamily
            font.pixelSize: dial.timeText.length > 5 ? 34 : 44
            font.weight: Font.Light
            font.features: { "tnum": 1 }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, dial.width - 36)
            visible: dial.caption !== ""
            text: dial.caption
            color: dial.captionColor
            font.family: dial.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
    }
}
