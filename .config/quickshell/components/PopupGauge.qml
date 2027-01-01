import QtQuick
import QtQuick.Shapes

// Round gauge of a bar popup, open at the bottom.
Column {
    id: gauge
    required property var card
    property real value: 0    // 0..1
    property string text: ""
    property string label: ""
    property color tint
    property real size: card.isRetro ? 72 : 68
    property bool animate: true

    width: size
    spacing: 2

    Item {
        id: dial
        width: gauge.size
        height: gauge.size

        readonly property real r: gauge.size / 2 - 5
        property real sweep: 270 * Math.max(0, Math.min(1, gauge.value))
        Behavior on sweep { enabled: gauge.animate; NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            // Rim of the recessed groove
            ShapePath {
                strokeWidth: gauge.card.isRetro ? 9 : 0
                strokeColor: gauge.card.isRetro ? (gauge.card.isLight ? "#8595a8" : "#04070d") : "transparent"
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: dial.width / 2; centerY: dial.width / 2; radiusX: dial.r; radiusY: dial.r; startAngle: 135; sweepAngle: 270 }
            }
            ShapePath {
                strokeWidth: gauge.card.isRetro ? 7 : 4
                strokeColor: gauge.card.isRetro ? (gauge.card.isLight ? "#c9d3df" : "#121b29") : gauge.card.track
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: dial.width / 2; centerY: dial.width / 2; radiusX: dial.r; radiusY: dial.r; startAngle: 135; sweepAngle: 270 }
            }
            ShapePath {
                strokeWidth: gauge.card.isRetro ? 6 : 4
                strokeColor: gauge.value > 0 ? gauge.tint : "transparent"
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: dial.width / 2; centerY: dial.width / 2; radiusX: dial.r; radiusY: dial.r; startAngle: 135; sweepAngle: dial.sweep }
            }
        }

        Text {
            anchors.centerIn: parent
            text: gauge.text
            color: gauge.card.ink
            font.family: gauge.card.fontFamily
            font.pixelSize: gauge.card.isRetro ? 16 : 13
            font.weight: gauge.card.isRetro ? Font.Bold : Font.DemiBold
            font.features: { "tnum": 1 }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: gauge.label
        color: gauge.card.inkMuted
        font.family: gauge.card.fontFamily
        font.pixelSize: gauge.card.isRetro ? 11 : 10
    }
}
