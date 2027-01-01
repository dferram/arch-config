import QtQuick
import QtQuick.Shapes

// Small history line of a bar popup, on a 0..100 scale.
Column {
    id: spark
    required property var card
    property var samples: []
    property int capacity: 40
    property color tint
    property string caption: ""

    topPadding: 8
    bottomPadding: 6
    spacing: 6

    readonly property real step: width / (capacity - 1)
    readonly property real start: width - step * (samples.length - 1)
    readonly property string linePath: {
        if (samples.length < 2 || width <= 0) return "";
        const at = i => 1 + (1 - Math.max(0, Math.min(100, samples[i])) / 100) * 44;
        let path = "M " + start + " " + at(0);
        for (let i = 1; i < samples.length; i++) {
            const x = start + step * i;
            const middle = x - step / 2;
            path += " C " + middle + " " + at(i - 1) + " " + middle + " " + at(i) + " " + x + " " + at(i);
        }
        return path;
    }

    Item {
        width: parent.width
        height: captionText.implicitHeight

        Text {
            id: captionText
            text: spark.card.isRetro ? spark.caption : spark.caption.toUpperCase()
            color: spark.card.inkMuted
            font.family: spark.card.fontFamily
            font.pixelSize: spark.card.isRetro ? 11 : 10
            font.letterSpacing: spark.card.isRetro ? 0 : 0.7
            font.weight: spark.card.isRetro ? Font.Normal : Font.DemiBold
        }
        Text {
            visible: spark.samples.length > 0
            anchors.right: parent.right
            text: spark.samples.length > 0 ? Math.round(spark.samples[spark.samples.length - 1]) + "%" : ""
            color: spark.card.ink
            font.family: spark.card.fontFamily
            font.pixelSize: spark.card.isRetro ? 11 : 10
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
    }

    Shape {
        width: parent.width
        height: 46
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: 46
                GradientStop { position: 0.0; color: Qt.rgba(spark.tint.r, spark.tint.g, spark.tint.b, 0.24) }
                GradientStop { position: 1.0; color: Qt.rgba(spark.tint.r, spark.tint.g, spark.tint.b, 0) }
            }
            PathSvg { path: spark.linePath === "" ? "" : spark.linePath + " L " + spark.width + " 46 L " + spark.start + " 46 Z" }
        }
        ShapePath {
            strokeWidth: 1.75
            strokeColor: spark.tint
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: spark.linePath }
        }
    }
}
