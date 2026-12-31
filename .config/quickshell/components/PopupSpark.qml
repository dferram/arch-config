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

    topPadding: 10
    bottomPadding: 8
    spacing: 4

    readonly property real step: width / (capacity - 1)
    readonly property real start: width - step * (samples.length - 1)
    readonly property string linePath: {
        if (samples.length < 2 || width <= 0) return "";
        const at = i => 1 + (1 - Math.max(0, Math.min(100, samples[i])) / 100) * 42;
        let path = "M " + start + " " + at(0);
        for (let i = 1; i < samples.length; i++) {
            const x = start + step * i;
            const middle = x - step / 2;
            path += " C " + middle + " " + at(i - 1) + " " + middle + " " + at(i) + " " + x + " " + at(i);
        }
        return path;
    }

    Shape {
        width: parent.width
        height: 44
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: 44
                GradientStop { position: 0.0; color: Qt.rgba(spark.tint.r, spark.tint.g, spark.tint.b, 0.35) }
                GradientStop { position: 1.0; color: Qt.rgba(spark.tint.r, spark.tint.g, spark.tint.b, 0) }
            }
            PathSvg { path: spark.linePath === "" ? "" : spark.linePath + " L " + spark.width + " 44 L " + spark.start + " 44 Z" }
        }
        ShapePath {
            strokeWidth: 2
            strokeColor: spark.tint
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: spark.linePath }
        }
    }

    Text {
        text: spark.caption
        color: spark.card.inkMuted
        font.family: spark.card.fontFamily
        font.pixelSize: 11
    }
}
