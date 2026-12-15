import QtQuick
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import Quickshell

// ==============================================================================
// GLASS CLOCK — shared WWDC25 Liquid Glass clock numerals.
// Single implementation used by LockSurface (lock screen) and
// StandbyClockOverlay (laptop StandBy) so every surface renders the same clock.
// Positioning, intro animation and per-surface chrome stay with the caller.
// ==============================================================================
Item {
    id: clock

    property var now: new Date()          // caller owns the ticking Date
    property string style: "tahoe"        // glassClockStyle
    property Item lensSource: null        // backdrop item refracted by the digits
    property real hostWidth: 0            // surface size the digits scale against
    property real hostHeight: 0
    property string defaultFont: "Adwaita Sans"
    property bool isLight: false

    implicitWidth: stage.implicitWidth
    implicitHeight: stage.implicitHeight

    // Rounded numerals font — bundled so the "rounded" style resolves even
    // if fontconfig misses the user-fonts directory. Static Black instance —
    // variable-font weight selection isn't reliable across Qt versions.
    FontLoader {
        id: nunitoLoader
        source: "file://" + Quickshell.shellPath("assets/fonts/Nunito-Black.ttf")
    }

    // One size law for every surface — identical clock on lock and standby.
    readonly property int timePx: {
        let base = Math.round(Math.min(hostWidth * 0.40, hostHeight * 0.50));
        return style === "tall" ? Math.round(base * 1.16) : base;
    }
    readonly property string timeFont: {
        switch (style) {
            case "rounded":      return "Nunito";
            case "ios_bold":
            case "ios_thin":     return "Adwaita Sans";
            case "tall":         return "Bebas Neue";
            case "freesans":     return "FreeSans";
            case "serif":        return "FreeSerif";
            case "serif_italic":
            case "serif_light":  return "Liberation Serif";
            case "mono":         return "JetBrainsMono Nerd Font";
            case "fira":         return "FiraCode Nerd Font";
            default:             return defaultFont;
        }
    }
    readonly property int timeWeight: {
        switch (style) {
            case "tahoe":
            case "chrome":       return Font.Black;
            case "ios_bold":
            case "freesans":
            case "serif":
            case "serif_italic":
            case "rails":
            case "outline":      return Font.Bold;
            case "mono":         return Font.DemiBold;
            case "rounded":      return Font.Black;
            case "tall":
            case "serif_light":  return Font.Normal;
            case "ios_thin":
            case "fira":         return Font.ExtraLight;
            default:             return Font.Bold;
        }
    }
    readonly property bool timeItalic: style === "serif_italic"
    readonly property bool isHollow: style === "outline" || style === "rails"
    readonly property bool isRails: style === "rails"
    readonly property bool isChrome: style === "chrome"
    readonly property bool isRounded: style === "rounded"
    readonly property real timeSpacing: {
        switch (style) {
            case "tahoe":
            case "chrome":       return -3;
            case "ios_bold":     return -2;
            case "rounded":      return -2;
            case "ios_thin":     return 1;
            case "tall":         return 3;
            case "freesans":     return -1;
            case "rails":        return 3;
            case "outline":      return 2;
            case "serif":        return -1;
            case "serif_italic": return 0;
            case "serif_light":  return 1;
            case "mono":         return -2;
            case "fira":         return -1;
            default:             return -1.5;
        }
    }

    // Lens rects live in the sampled item's coordinates — they must be
    // refreshed when ANY ancestor moves or scales (mapToItem handles the
    // math, but nothing observes ancestor transforms for us).
    function refreshLenses() {
        for (let i = 0; i < digitRepeater.count; i++) {
            const d = digitRepeater.itemAt(i);
            if (d) d.updateLens();
        }
    }
    onLensSourceChanged: Qt.callLater(refreshLenses)
    Connections {
        target: clock.parent
        function onXChanged() { clock.refreshLenses() }
        function onYChanged() { clock.refreshLenses() }
        function onScaleChanged() { clock.refreshLenses() }
        function onWidthChanged() { clock.refreshLenses() }
        function onHeightChanged() { clock.refreshLenses() }
    }

    Item {
        id: stage
        anchors.centerIn: parent
        implicitWidth: digitRow.implicitWidth
        implicitHeight: digitRow.implicitHeight
        width: implicitWidth
        height: implicitHeight
        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        property string timeStr: Qt.formatDateTime(clock.now, "h:mm")
        onTimeStrChanged: syncChars()
        Component.onCompleted: syncChars()

        ListModel { id: charModel }

        function syncChars() {
            const s = timeStr;
            const keep = Math.min(s.length, charModel.count);
            for (let i = 0; i < keep; i++)
                if (charModel.get(i).ch !== s.charAt(i)) charModel.setProperty(i, "ch", s.charAt(i));
            for (let i = keep; i < s.length; i++) charModel.append({ "ch": s.charAt(i) });
            while (charModel.count > s.length) charModel.remove(charModel.count - 1);
        }

        Row {
            id: digitRow
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Math.round(clock.timeSpacing * 1.4)

            move: Transition {
                NumberAnimation { properties: "x"; duration: 300; easing.type: Easing.OutCubic }
            }
            add: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 260; easing.type: Easing.OutCubic }
                    NumberAnimation { property: "scale"; from: 0.6; to: 1.0; duration: 340; easing.type: Easing.OutBack }
                }
            }

            Repeater {
                id: digitRepeater
                model: charModel

                delegate: Item {
                    id: digit
                    width: digitMask.implicitWidth
                    height: digitMask.implicitHeight
                    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                    readonly property string targetCh: model.ch
                    property string shownCh: model.ch
                    property real rollY: 0.0

                    // Region behind this digit in lensSource coordinates — the
                    // corners are mapped instead of multiplying by scale, so
                    // ancestor transforms are always accounted for.
                    property rect lensRect: Qt.rect(0, 0, 0, 0)
                    function updateLens() {
                        if (!clock.lensSource) { digit.lensRect = Qt.rect(0, 0, 0, 0); return; }
                        const tl = digit.mapToItem(clock.lensSource, 0, 0);
                        const br = digit.mapToItem(clock.lensSource, width, height);
                        const fw = Math.abs(br.x - tl.x), fh = Math.abs(br.y - tl.y);
                        const w = fw * 0.94, h = fh * 0.94;
                        digit.lensRect = Qt.rect(tl.x + (fw - w) / 2, tl.y + (fh - h) / 2, w, h);
                    }
                    onXChanged: updateLens()
                    onYChanged: updateLens()
                    onWidthChanged: updateLens()
                    onHeightChanged: updateLens()
                    Component.onCompleted: Qt.callLater(updateLens)

                    onTargetChChanged: if (shownCh !== targetCh) rollAnim.restart()

                    SequentialAnimation {
                        id: rollAnim
                        ParallelAnimation {
                            NumberAnimation { target: digit; property: "rollY"; to: -16; duration: 150; easing.type: Easing.InQuad }
                            NumberAnimation { target: rollStack; property: "opacity"; to: 0.0; duration: 150; easing.type: Easing.InQuad }
                        }
                        ScriptAction { script: { digit.shownCh = digit.targetCh; digit.rollY = 18; } }
                        ParallelAnimation {
                            NumberAnimation { target: digit; property: "rollY"; to: 0.0; duration: 330; easing.type: Easing.OutCubic }
                            NumberAnimation { target: rollStack; property: "opacity"; to: 1.0; duration: 260; easing.type: Easing.OutCubic }
                        }
                    }

                    Item {
                        id: rollStack
                        anchors.fill: parent
                        transform: Translate { y: digit.rollY }

                        // Soft depth shadow — blurred digit silhouette
                        MultiEffect {
                            anchors.fill: parent
                            source: digitMask
                            blurEnabled: true
                            blur: 0.45
                            blurMax: 30
                            colorization: 1.0
                            colorizationColor: "black"
                            opacity: 0.40
                            transform: Translate { x: 2; y: 5 }
                        }

                        // LIVE REFRACTION — the backdrop pixels behind the glyph,
                        // inset ~6% so the glass reads as a mild magnifying lens.
                        Item {
                            id: lensSrc
                            anchors.fill: parent
                            visible: false

                            // Raw refraction sample — hidden; only the frosted
                            // copy below is composited.
                            Item {
                                id: lensTex
                                anchors.fill: parent
                                visible: false
                                ShaderEffectSource {
                                    anchors.fill: parent
                                    sourceItem: clock.lensSource
                                    sourceRect: digit.lensRect
                                    live: true
                                    hideSource: false
                                    smooth: true
                                    mipmap: false
                                }
                            }
                            // FROSTED INTERIOR — Apple's Liquid Glass blurs the
                            // content inside the material (that's what makes the
                            // glyph readable), plus a light desaturation so busy
                            // art stops competing with the numeral.
                            MultiEffect {
                                anchors.fill: parent
                                source: lensTex
                                blurEnabled: true
                                blur: 1.0
                                blurMax: 16
                                saturation: -0.15
                                brightness: -0.02
                            }
                            // Light scrim — Apple keeps the interior BRIGHT:
                            // just enough smoke to give the glyph a readable
                            // form over busy art, never a dark fill.
                            Rectangle {
                                anchors.fill: parent
                                opacity: (clock.isChrome || clock.isRounded) ? 0.12 : 1.0
                                gradient: Gradient {
                                    GradientStop { position: 0.0;  color: Qt.rgba(0.0, 0.0, 0.0, clock.isRounded ? 0.05 : 0.08) }
                                    GradientStop { position: 0.52; color: Qt.rgba(0.0, 0.0, 0.0, clock.isRounded ? 0.09 : 0.14) }
                                    GradientStop { position: 1.0;  color: Qt.rgba(0.0, 0.0, 0.0, clock.isRounded ? 0.07 : 0.10) }
                                }
                            }
                            // Frosted-white lift — iOS glass digits read as pale
                            // glass, not clear voids: a soft white body tint.
                            // "rounded" goes milkier — near-white candy glass.
                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    GradientStop { position: 0.0;  color: Qt.rgba(1.0, 1.0, 1.0, clock.isRounded ? 0.44 : 0.26) }
                                    GradientStop { position: 0.45; color: Qt.rgba(1.0, 1.0, 1.0, clock.isRounded ? 0.22 : 0.10) }
                                    GradientStop { position: 1.0;  color: Qt.rgba(1.0, 1.0, 1.0, clock.isRounded ? 0.30 : 0.16) }
                                }
                            }
                            // LIQUID CHROME body — near-opaque mercury gradient:
                            // bright crown, mid shadow band, hot specular stripe
                            // ~2/3 down, then falling off into a darker base.
                            Rectangle {
                                anchors.fill: parent
                                opacity: clock.isChrome ? 0.92 : 0.0
                                visible: opacity > 0.01
                                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                gradient: Gradient {
                                    GradientStop { position: 0.00; color: "#fbfdff" }
                                    GradientStop { position: 0.16; color: "#dde5ee" }
                                    GradientStop { position: 0.34; color: "#8d9aad" }
                                    GradientStop { position: 0.50; color: "#c9d4e2" }
                                    GradientStop { position: 0.62; color: "#f4f8fc" }
                                    GradientStop { position: 0.78; color: "#a3b1c4" }
                                    GradientStop { position: 1.00; color: "#5f6f84" }
                                }
                            }
                            // Mercury specular stripe — the tight white band that
                            // sells molten metal.
                            Rectangle {
                                anchors.fill: parent
                                opacity: clock.isChrome ? 0.55 : 0.0
                                visible: opacity > 0.01
                                gradient: Gradient {
                                    GradientStop { position: 0.52; color: Qt.rgba(1, 1, 1, 0.0) }
                                    GradientStop { position: 0.57; color: Qt.rgba(1, 1, 1, 0.85) }
                                    GradientStop { position: 0.63; color: Qt.rgba(1, 1, 1, 0.0) }
                                }
                            }
                            // Specular lift — brighter toward the top edge.
                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    GradientStop { position: 0.0;  color: Qt.rgba(1.0, 1.0, 1.0, 0.20) }
                                    GradientStop { position: 0.45; color: Qt.rgba(1.0, 1.0, 1.0, 0.05) }
                                    GradientStop { position: 1.0;  color: Qt.rgba(1.0, 1.0, 1.0, 0.10) }
                                }
                            }
                        }
                        OpacityMask {
                            anchors.fill: parent
                            source: lensSrc
                            maskSource: digitMask
                            opacity: (clock.isHollow || !clock.lensSource) ? 0.0 : 1.0
                            visible: opacity > 0.01
                            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        }

                        // Plain veil fallback when no backdrop item is available —
                        // same light frosted treatment so it still reads on any surface.
                        Rectangle {
                            id: glassFill
                            anchors.fill: parent
                            visible: false
                            color: "transparent"
                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    GradientStop { position: 0.0;  color: Qt.rgba(0.0, 0.0, 0.0, clock.isRounded ? 0.06 : 0.10) }
                                    GradientStop { position: 0.52; color: Qt.rgba(0.0, 0.0, 0.0, clock.isRounded ? 0.10 : 0.16) }
                                    GradientStop { position: 1.0;  color: Qt.rgba(0.0, 0.0, 0.0, clock.isRounded ? 0.08 : 0.12) }
                                }
                            }
                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    GradientStop { position: 0.0;  color: Qt.rgba(1.0, 1.0, 1.0, clock.isRounded ? 0.46 : 0.28) }
                                    GradientStop { position: 0.45; color: Qt.rgba(1.0, 1.0, 1.0, clock.isRounded ? 0.24 : 0.12) }
                                    GradientStop { position: 1.0;  color: Qt.rgba(1.0, 1.0, 1.0, clock.isRounded ? 0.32 : 0.18) }
                                }
                            }
                        }
                        OpacityMask {
                            anchors.fill: parent
                            source: glassFill
                            maskSource: digitMask
                            opacity: (clock.isHollow || clock.lensSource) ? 0.0 : 1.0
                            visible: opacity > 0.01
                            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        }

                        // Beveled inner edge — the trick Apple uses for Liquid
                        // Glass legibility: a BRIGHT 1px edge top-left and a DARK
                        // 1px edge bottom-right, both masked inside the glyph.
                        // The shape separates on any backdrop without a halo.
                        Item {
                            id: innerStrokeSrc
                            anchors.fill: parent
                            visible: false
                            Text {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: -0.8
                                anchors.verticalCenterOffset: -0.8
                                text: digit.shownCh
                                color: "transparent"
                                style: Text.Outline
                                styleColor: Qt.rgba(1, 1, 1, 0.70)
                                font.family: clock.timeFont
                                font.pixelSize: clock.timePx
                                font.weight: clock.timeWeight
                                font.italic: clock.timeItalic
                            }
                        }
                        OpacityMask {
                            visible: !clock.isHollow
                            anchors.fill: parent
                            source: innerStrokeSrc
                            maskSource: digitMask
                        }

                        Item {
                            id: innerShadowSrc
                            anchors.fill: parent
                            visible: false
                            Text {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: 1.2
                                anchors.verticalCenterOffset: 1.2
                                text: digit.shownCh
                                color: "transparent"
                                style: Text.Outline
                                styleColor: Qt.rgba(0, 0, 0, clock.isChrome ? 0.62 : 0.48)
                                font.family: clock.timeFont
                                font.pixelSize: clock.timePx
                                font.weight: clock.timeWeight
                                font.italic: clock.timeItalic
                            }
                        }
                        OpacityMask {
                            visible: !clock.isHollow
                            anchors.fill: parent
                            source: innerShadowSrc
                            maskSource: digitMask
                        }

                        // True 3D Glass Bevel: ONLY the rim outside the digit interior (invert: true)
                        Item {
                            id: topRimSrc
                            anchors.fill: parent
                            visible: false
                            Text {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: -1.8
                                anchors.verticalCenterOffset: -1.8
                                text: digit.shownCh
                                color: Qt.rgba(1, 1, 1, clock.isChrome ? 0.95 : 0.82)
                                font.family: clock.timeFont
                                font.pixelSize: clock.timePx
                                font.weight: clock.timeWeight
                                font.italic: clock.timeItalic
                            }
                        }
                        OpacityMask {
                            visible: !clock.isHollow
                            anchors.fill: parent
                            source: topRimSrc
                            maskSource: digitMask
                            invert: true
                        }

                        Item {
                            id: botRimSrc
                            anchors.fill: parent
                            visible: false
                            Text {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: 1.6
                                anchors.verticalCenterOffset: 1.6
                                text: digit.shownCh
                                color: Qt.rgba(0, 0, 0, clock.isChrome ? 0.70 : 0.55)
                                font.family: clock.timeFont
                                font.pixelSize: clock.timePx
                                font.weight: clock.timeWeight
                                font.italic: clock.timeItalic
                            }
                        }
                        OpacityMask {
                            visible: !clock.isHollow
                            anchors.fill: parent
                            source: botRimSrc
                            maskSource: digitMask
                            invert: true
                        }

                        // Hollow glass styles (Outline & Double-Rail) using native Text.Outline
                        Text {
                            visible: clock.isRails
                            anchors.centerIn: parent
                            scale: 1.03
                            text: digit.shownCh
                            color: "transparent"
                            style: Text.Outline
                            styleColor: Qt.rgba(1, 1, 1, 0.36)
                            font.family: clock.timeFont
                            font.pixelSize: clock.timePx
                            font.weight: clock.timeWeight
                            font.italic: clock.timeItalic
                        }

                        Text {
                            visible: clock.isHollow
                            anchors.centerIn: parent
                            text: digit.shownCh
                            color: Qt.rgba(1, 1, 1, 0.06)
                            style: Text.Outline
                            styleColor: Qt.rgba(1, 1, 1, clock.isLight ? 0.92 : 0.85)
                            font.family: clock.timeFont
                            font.pixelSize: clock.timePx
                            font.weight: clock.timeWeight
                            font.italic: clock.timeItalic
                        }

                        // Direct Text mask (always renders reliably in OpacityMask & MultiEffect)
                        Text {
                            id: digitMask
                            anchors.centerIn: parent
                            text: digit.shownCh
                            color: "#ffffff"
                            font.family: clock.timeFont
                            font.pixelSize: clock.timePx
                            font.weight: clock.timeWeight
                            font.italic: clock.timeItalic
                            visible: false
                        }
                    }
                }
            }
        }
    }
}
