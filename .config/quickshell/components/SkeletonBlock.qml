import QtQuick

// Placeholder bar or tile with a soft light band. `phase` (0..1) is shared by all blocks of a widget.
Rectangle {
    id: block

    property Item skeleton
    property bool isLight: skeleton ? skeleton.isLight : false
    property bool isRetro: skeleton ? skeleton.isRetro : false
    property real phase: skeleton ? skeleton.phase : 0
    property real span: skeleton ? skeleton.width : width
    property real offsetX: x

    readonly property real bandHalf: 56
    readonly property real bandCenter: phase * (span + 2 * bandHalf) - bandHalf - offsetX
    readonly property real restAlpha: isLight ? 0.09 : (isRetro ? 0.07 : 0.09)
    readonly property real bandAlpha: isLight ? 0.035 : (isRetro ? 0.13 : 0.16)

    function stopAt(px) {
        return width > 0 ? Math.max(0, Math.min(1, px / width)) : 0;
    }

    function shade(position) {
        let k = Math.max(0, 1 - Math.abs(position * width - bandCenter) / bandHalf);
        let alpha = restAlpha + (bandAlpha - restAlpha) * k;
        return isLight ? Qt.rgba(15 / 255, 23 / 255, 42 / 255, alpha) : Qt.rgba(1, 1, 1, alpha);
    }

    readonly property real rise: stopAt(bandCenter - bandHalf)
    readonly property real crest: stopAt(bandCenter)
    readonly property real fall: stopAt(bandCenter + bandHalf)

    radius: Math.min(height / 2, 6)
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: block.shade(0) }
        GradientStop { position: block.rise; color: block.shade(block.rise) }
        GradientStop { position: block.crest; color: block.shade(block.crest) }
        GradientStop { position: block.fall; color: block.shade(block.fall) }
        GradientStop { position: 1; color: block.shade(1) }
    }
}
