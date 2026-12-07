import QtQuick
import Qt5Compat.GraphicalEffects

// ==============================================================================
// SPIDER-VERSE GLITCH FX — shared dimensional-tear & comic-book overlay.
// Same visual language as DesktopSpiderVerseWidget: snappy on/off glitch steps,
// torn chromatic slices of the artwork, razor tear lines, halftone flash strips,
// Ben-Day dots, comic speed lines, ink panel frame and the dual multiverse glow.
// Drop it as a covering child on any surface and drive it with `active`.
// Pass `palette` ([primary, secondary, accent]) to tint everything with the
// current album-cover colors; empty = classic Cyan/Magenta · Yellow/Purple.
// ==============================================================================
Item {
    id: fx

    property bool active: false                 // master switch (e.g. isSpiderVerse media)
    property bool isLive: true                  // pause timers when off-screen
    property string posterSource: ""            // image used by the torn slices (album art / poster)
    property var palette: []                    // [primary, secondary, accent] cover colors for AMBIENT layers; [] = stock
    property var burstPalette: []               // [a, b, c] burst colors; [] = classic film palette (cyan/magenta · yellow/purple)
    property bool ambientEnabled: true          // background group: tint, wash, glows, halftone, speed lines, frame
    property bool burstEnabled: true            // foreground group: glitch driver, torn slices, tear lines, shards
    property bool slicesEnabled: true           // torn horizontal image slices during a glitch burst
    property bool frameEnabled: true            // inner comic-panel ink border + chromatic hairline
    property bool glowsEnabled: true            // dual ambient corner blooms
    property real washOpacity: 0.14             // full-cover ambient color wash (edge-to-edge, never cuts)
    property bool speedLinesEnabled: true       // radial comic speed lines (skip on tiny pills)
    property bool halftoneEnabled: true         // Ben-Day dot grid
    property real halftoneOpacity: 0.40
    property real cornerRadius: 16
    property real glitchChance: 0.28            // per-tick trigger probability while active
    property real sliceOpacity: 0.62
    property real tintOpacity: 0.0              // optional dark comic wash over the surface
    property string backdropSource: ""          // poster/logo image as the surface backdrop (ambient, under the wash)
    property real backdropOpacity: 0.60         // backdrop image strength (0 = off)
    property real backdropCenterY: 0.5          // vertical focus of the backdrop crop (0..1 of the source image)
    property int burstSteps: 3                  // base glitch frames per burst (wider surfaces can take longer bursts)
    property real burstIntensity: 1.0           // multiplies tear lines / halftone strips / shard counts during a burst

    // --- Glitch state (mirrors DesktopSpiderVerseWidget) ---
    property bool glitchActive: false
    property bool altGlitchPalette: false       // swaps burst color order every other burst
    property int burstKind: 0                   // extra flavor per burst: 0 base, 1 +scanlines, 2 +vert tears, 3 both
    property bool flashFrame: false             // brief white flash frame inside the burst
    property var blockRects: []                 // datamosh displacement rects [{x,y,w,h,dx}]
    property var bandRects: []                  // contiguous tear bands tiling the surface [{y,h,dx}]
    property real ghostScale: 1.0               // print-plate zoom misregistration on ghost copies
    property real ghostRot: 0                   // tiny rotation misregistration (deg)
    property real glitchX: 0
    property real glitchY: 0
    property int glitchStep: 0

    readonly property bool hasCustomPalette: palette.length >= 2
    // Ambient layers keep the cover's HUE but clamp luminance — light covers tint
    // the surface dark so the burst colors always pop (the film's glitches
    // always play on dark stages; a bright wash would swallow them)
    function clampLum(c, maxL) {
        let l = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
        if (l <= maxL || l <= 0.001) return c;
        let f = maxL / l;
        return Qt.rgba(Math.min(1, c.r * f), Math.min(1, c.g * f), Math.min(1, c.b * f), 1);
    }
    readonly property color ambientA: hasCustomPalette ? fx.clampLum(palette[0], 0.52) : "#00e5ff"
    readonly property color ambientB: hasCustomPalette ? fx.clampLum(palette[1], 0.46) : "#ff2d55"
    readonly property color ambientC: hasCustomPalette && palette.length >= 3 ? fx.clampLum(palette[2], 0.42) : "#a855f7"
    // Burst colors alternate per glitch like the countdown (A/B palette flip).
    // Independent from `palette`: bursts always use the signature film colors unless burstPalette is set.
    readonly property color glitchColorA: burstPalette.length >= 1 ? burstPalette[0] : (altGlitchPalette ? "#facc15" : "#00e5ff")
    readonly property color glitchColorB: burstPalette.length >= 2 ? burstPalette[1] : (altGlitchPalette ? "#a855f7" : "#ff2d8f")
    readonly property color glitchColorC: burstPalette.length >= 3 ? burstPalette[2] : (altGlitchPalette ? "#fde047" : "#facc15")

    opacity: fx.active ? 1.0 : 0.0
    visible: opacity > 0.001
    Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.InOutQuad } }

    // Clip every layer (wash, glows, dots, slices, tears) to the host's rounded shape
    layer.enabled: fx.cornerRadius > 0
    layer.effect: OpacityMask {
        maskSource: Item {
            width: fx.width
            height: fx.height
            Rectangle { anchors.fill: parent; radius: fx.cornerRadius }
        }
    }

    function cssColor(c) {
        return "#" + ("0" + Math.round(c.r * 255).toString(16)).slice(-2)
                   + ("0" + Math.round(c.g * 255).toString(16)).slice(-2)
                   + ("0" + Math.round(c.b * 255).toString(16)).slice(-2);
    }

    function rgbStr(c, a) {
        return "rgba(" + Math.round(c.r * 255) + ", " + Math.round(c.g * 255) + ", " + Math.round(c.b * 255) + ", " + a + ")";
    }

    function randomizeSliceOffsets() {
        fx.glitchX = (Math.random() > 0.5 ? 1 : -1) * (4.0 + Math.random() * 5.0);
        fx.glitchY = (Math.random() - 0.5) * 3.0;
        fx.ghostScale = 1.0 + Math.random() * 0.05;
        fx.ghostRot = (Math.random() - 0.5) * 0.8;
        fx.flashFrame = Math.random() < 0.18;
        // Contiguous horizontal tear bands tiling the whole surface — the film's
        // datamosh smear: each band drags the image's own pixels sideways.
        let bands = [];
        let by = 0;
        let nb = 5 + Math.floor(Math.random() * 4);
        for (let i = 0; i < nb; i++) {
            let bh = (i === nb - 1) ? (fx.height - by)
                                    : fx.height * (0.06 + Math.random() * 0.22);
            let dx = Math.random() < 0.30 ? 0
                     : (Math.random() > 0.5 ? 1 : -1) * (6 + Math.random() * 36);
            bands.push({ y: by, h: bh, dx: dx });
            by += bh;
        }
        fx.bandRects = bands;
        // Datamosh smear blocks — chunkier rects of the image dragged sideways
        let blocks = [];
        for (let i = 0; i < 8; i++) {
            let bw = fx.width * (0.15 + Math.random() * 0.30);
            let bh = fx.height * (0.10 + Math.random() * 0.20);
            blocks.push({
                x: Math.random() * Math.max(1, fx.width - bw),
                y: Math.random() * Math.max(1, fx.height - bh),
                w: bw, h: bh,
                dx: (Math.random() > 0.5 ? 1 : -1) * (10 + Math.random() * 30)
            });
        }
        fx.blockRects = blocks;
    }

    // Spider-Verse Dimensional Glitch Driver (snappy on/off comic-frame stutter)
    Timer {
        interval: 230
        running: fx.active && fx.isLive && fx.visible && fx.burstEnabled
        repeat: true
        onTriggered: {
            if (!fx.glitchActive && Math.random() > (1.0 - fx.glitchChance)) {
                fx.glitchStep = fx.burstSteps + Math.floor(Math.random() * 3);
                fx.altGlitchPalette = Math.random() > 0.55;
                fx.burstKind = Math.floor(Math.random() * 4);
                fx.glitchActive = true;
                fx.randomizeSliceOffsets();
                spiderGlitchCanvas.requestPaint();
                glitchFrameTimer.restart();
            }
        }
    }

    Timer {
        id: glitchFrameTimer
        interval: 52
        repeat: false
        onTriggered: {
            fx.glitchStep--;
            if (fx.glitchStep > 0) {
                if (fx.glitchStep % 2 === 0) {
                    fx.glitchActive = false;
                    fx.glitchX = 0;
                    fx.glitchY = 0;
                } else {
                    fx.glitchActive = true;
                    if (Math.random() < 0.25)
                        fx.burstKind = Math.floor(Math.random() * 4);   // mid-burst effect switch (film strobe)
                    fx.randomizeSliceOffsets();
                    spiderGlitchCanvas.requestPaint();
                }
                glitchFrameTimer.restart();
            } else {
                fx.glitchActive = false;
                fx.glitchX = 0;
                fx.glitchY = 0;
            }
        }
    }

    // -1. Poster/logo backdrop — sits under every ambient layer (edge-cropped, masked to corner radius)
    Image {
        anchors.fill: parent
        visible: fx.ambientEnabled && fx.backdropSource !== ""
        source: fx.backdropSource
        fillMode: Image.PreserveAspectCrop
        horizontalAlignment: Image.AlignHCenter
        verticalAlignment: Image.AlignVCenter
        asynchronous: true
        cache: true
        opacity: fx.backdropOpacity
        // True source dims captured once at Ready — implicitWidth/sourceSize report the
        // clip rect after it applies, so reading them inside the binding collapses it.
        property size srcDims: Qt.size(0, 0)
        onSourceChanged: srcDims = Qt.size(0, 0)
        onStatusChanged: if (status === Image.Ready && srcDims.width <= 0) srcDims = Qt.size(implicitWidth, implicitHeight)
        // Crop the source band centered on backdropCenterY so the logo can be nudged
        // up/down inside wide surfaces (rect aspect matches the item = no distortion)
        readonly property real targetAspect: (width > 0 && height > 0) ? width / height : 0
        sourceClipRect: {
            let sw = srcDims.width, sh = srcDims.height;
            if (sw <= 0 || sh <= 0 || targetAspect <= 0)
                return Qt.rect(0, 0, 0, 0);
            let ch = sw / targetAspect;
            if (ch >= sh)
                return Qt.rect(0, 0, sw, sh);
            let y0 = sh * fx.backdropCenterY - ch / 2;
            y0 = Math.max(0, Math.min(sh - ch, y0));
            return Qt.rect(0, y0, sw, ch);
        }
    }

    // 0. Optional dark comic wash
    Rectangle {
        visible: fx.ambientEnabled && fx.tintOpacity > 0.001
        anchors.fill: parent
        radius: fx.cornerRadius
        color: "#090812"
        opacity: fx.tintOpacity
    }

    // 1a. Full-cover multiverse ambient wash — edge-to-edge, never cuts (cover colors when palette is set)
    Rectangle {
        anchors.fill: parent
        visible: fx.ambientEnabled && fx.washOpacity > 0.001
        radius: fx.cornerRadius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(fx.ambientB.r, fx.ambientB.g, fx.ambientB.b, fx.washOpacity) }
            GradientStop { position: 0.5; color: Qt.rgba(fx.ambientC.r, fx.ambientC.g, fx.ambientC.b, fx.washOpacity * 0.45) }
            GradientStop { position: 1.0; color: Qt.rgba(fx.ambientA.r, fx.ambientA.g, fx.ambientA.b, fx.washOpacity) }
        }
    }

    // 1b. Dual radial corner blooms covering the whole surface smoothly
    Item {
        anchors.fill: parent
        visible: fx.ambientEnabled && fx.glowsEnabled

        RadialGradient {
            anchors.fill: parent
            horizontalOffset: -width * 0.46
            verticalOffset: -height * 0.34
            horizontalRadius: width * 1.05
            verticalRadius: height * 1.15
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(fx.ambientB.r, fx.ambientB.g, fx.ambientB.b, 0.24) }
                GradientStop { position: 0.55; color: Qt.rgba(fx.ambientB.r, fx.ambientB.g, fx.ambientB.b, 0.10) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        RadialGradient {
            anchors.fill: parent
            horizontalOffset: width * 0.46
            verticalOffset: height * 0.34
            horizontalRadius: width * 1.05
            verticalRadius: height * 1.15
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(fx.ambientA.r, fx.ambientA.g, fx.ambientA.b, 0.22) }
                GradientStop { position: 0.55; color: Qt.rgba(fx.ambientA.r, fx.ambientA.g, fx.ambientA.b, 0.09) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // 2. Datamosh tear bands — contiguous horizontal slices of the image dragged
    // sideways, tiling the whole surface (the film's signature smear)
    Item {
        anchors.fill: parent
        clip: true

        Repeater {
            model: (fx.burstEnabled && fx.slicesEnabled && fx.posterSource !== "" && fx.glitchActive) ? fx.bandRects.length : 0
            delegate: Item {
                required property int index
                readonly property var band: (index < fx.bandRects.length) ? fx.bandRects[index] : ({y: 0, h: 0, dx: 0})
                x: 0
                y: band.y
                width: fx.width
                height: Math.max(1, band.h)
                clip: true

                Image {
                    x: band.dx
                    y: -band.y
                    width: fx.width
                    height: fx.height
                    source: fx.posterSource
                    fillMode: Image.PreserveAspectCrop
                    verticalAlignment: Image.AlignVCenter
                    asynchronous: true
                    cache: true
                    opacity: fx.sliceOpacity
                }

                // Chromatic fringe at the displaced band's bottom edge (print misregistration)
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1.5
                    visible: band.dx !== 0
                    color: index % 2 === 0 ? fx.glitchColorA : fx.glitchColorB
                    opacity: 0.55
                }
            }
        }
    }

    // 2b. Chromatic ghost plates — the whole image split into cyan/magenta offset
    // copies (the film's print misregistration; slight zoom + rotation jitter)
    Image {
        anchors.fill: parent
        anchors.margins: -10
        x: fx.glitchX * 1.6
        scale: fx.ghostScale
        rotation: fx.ghostRot
        transformOrigin: Item.Center
        visible: fx.burstEnabled && fx.slicesEnabled && fx.glitchActive && fx.posterSource !== ""
        source: fx.posterSource
        fillMode: Image.PreserveAspectCrop
        horizontalAlignment: Image.AlignHCenter
        verticalAlignment: Image.AlignVCenter
        asynchronous: true
        cache: true
        opacity: 0.34
        layer.enabled: true
        layer.effect: ColorOverlay { color: fx.glitchColorA }
    }
    Image {
        anchors.fill: parent
        anchors.margins: -10
        x: -fx.glitchX * 1.35
        scale: fx.ghostScale
        rotation: -fx.ghostRot
        transformOrigin: Item.Center
        visible: fx.burstEnabled && fx.slicesEnabled && fx.glitchActive && fx.posterSource !== ""
        source: fx.posterSource
        fillMode: Image.PreserveAspectCrop
        horizontalAlignment: Image.AlignHCenter
        verticalAlignment: Image.AlignVCenter
        asynchronous: true
        cache: true
        opacity: 0.32
        layer.enabled: true
        layer.effect: ColorOverlay { color: fx.glitchColorB }
    }

    // 2c. Datamosh smear blocks — chunky rects of the image dragged sideways
    // (content stays source-aligned: only the block frame displaces)
    Repeater {
        model: (fx.burstEnabled && fx.slicesEnabled && fx.glitchActive && fx.posterSource !== "") ? Math.min(8, fx.blockRects.length) : 0
        delegate: Item {
            required property int index
            readonly property var blk: (index < fx.blockRects.length) ? fx.blockRects[index] : ({x: 0, y: 0, w: 0, h: 0, dx: 0})
            x: blk.x + blk.dx
            y: blk.y
            width: blk.w
            height: blk.h
            clip: true
            Image {
                x: -blk.x
                y: -blk.y
                width: fx.width
                height: fx.height
                source: fx.posterSource
                fillMode: Image.PreserveAspectCrop
                horizontalAlignment: Image.AlignHCenter
                verticalAlignment: Image.AlignVCenter
                asynchronous: true
                cache: true
                opacity: fx.sliceOpacity
            }
        }
    }

    // 3. Comic-Book Ben-Day Halftone Pattern + radial speed lines
    Canvas {
        id: halftoneCanvas
        anchors.fill: parent
        visible: fx.ambientEnabled && fx.halftoneEnabled
        opacity: fx.halftoneOpacity
        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        Connections {
            target: fx
            function onAmbientAChanged() { halftoneCanvas.requestPaint(); }
            function onAmbientBChanged() { halftoneCanvas.requestPaint(); }
            function onAmbientCChanged() { halftoneCanvas.requestPaint(); }
        }
        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (width <= 0 || height <= 0) return;

            // Full-surface staggered Ben-Day halftone grid (bleeds to the edges; clipped by the mask)
            let step = 8;
            for (let row = 0, y = 1; y <= height + 4; y += step, row++) {
                let xOff = (row % 2 === 0) ? 1 : 5;
                for (let x = xOff; x <= width + 4; x += step) {
                    let u = x / width;
                    let v = y / height;
                    // Blend B (left) -> accent (center) -> A (right)
                    let distCenter = Math.hypot((u - 0.5) * 1.1, (v - 0.5) * 1.4);
                    let r = 0.75 + Math.min(1.0, distCenter) * 1.15;
                    if (u < 0.38) {
                        ctx.fillStyle = fx.rgbStr(fx.ambientB, (0.28 + (0.38 - u) * 0.65).toFixed(2));
                    } else if (u > 0.62) {
                        ctx.fillStyle = fx.rgbStr(fx.ambientA, (0.28 + (u - 0.62) * 0.65).toFixed(2));
                    } else {
                        ctx.fillStyle = fx.rgbStr(fx.ambientC, 0.24);
                    }
                    ctx.beginPath();
                    ctx.arc(x, y, r, 0, Math.PI * 2);
                    ctx.fill();
                }
            }

            // Comic speed-lines around the perimeter reaching inward
            if (fx.speedLinesEnabled) {
                ctx.strokeStyle = "rgba(255, 255, 255, 0.16)";
                ctx.lineWidth = 1.0;
                for (let a = 0; a < 24; a++) {
                    let ang = (a / 24.0) * Math.PI * 2;
                    let cx = width * 0.5;
                    let cy = height * 0.5;
                    let r1 = Math.min(width, height) * 0.38;
                    let r2 = Math.max(width, height) * 0.70;
                    ctx.beginPath();
                    ctx.moveTo(cx + Math.cos(ang) * r1, cy + Math.sin(ang) * r1);
                    ctx.lineTo(cx + Math.cos(ang) * r2, cy + Math.sin(ang) * r2);
                    ctx.stroke();
                }
            }
        }
    }

    // 4. Crisp inner comic-panel ink border + top chromatic hairline
    Rectangle {
        visible: fx.ambientEnabled && fx.frameEnabled
        anchors.fill: parent
        anchors.margins: 4
        radius: Math.max(4, fx.cornerRadius - 4)
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(255, 255, 255, 0.22)
    }

    Rectangle {
        visible: fx.ambientEnabled && fx.frameEnabled
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        height: 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.3; color: fx.ambientB }
            GradientStop { position: 0.7; color: fx.ambientA }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // 5. Crisp Spider-Verse Glitch Tear Lines, Halftone Flash Strips & Comic Sparks
    Canvas {
        id: spiderGlitchCanvas
        anchors.fill: parent
        visible: fx.burstEnabled && fx.glitchActive
        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (!fx.glitchActive) return;

            let palette = fx.altGlitchPalette
                ? [fx.cssColor(fx.glitchColorC), fx.cssColor(fx.glitchColorB), fx.cssColor(fx.glitchColorA), "#ffffff"]
                : [fx.cssColor(fx.glitchColorA), fx.cssColor(fx.glitchColorB), fx.cssColor(fx.glitchColorC), "#ffffff"];
            // Ben-Day dot patches ("los puntitos") — fields of comic-print dots
            // dropped into the burst, the film's print-texture glitch
            let patches = Math.round((2 + Math.floor(Math.random() * 2)) * fx.burstIntensity);
            for (let p = 0; p < patches; p++) {
                let pw = 70 + Math.random() * Math.min(160, width * 0.5);
                let ph = 30 + Math.random() * Math.min(80, height * 0.5);
                let px = Math.random() * Math.max(1, width - pw);
                let py = Math.random() * Math.max(1, height - ph);
                let step = 7;
                let dotCol = palette[Math.floor(Math.random() * 3)]; // print colors only
                ctx.fillStyle = dotCol;
                ctx.globalAlpha = 0.80;
                let row = 0;
                for (let dy = py + step * 0.5; dy < py + ph; dy += step, row++) {
                    let xOff = (row % 2 === 0) ? 0 : step * 0.5;
                    for (let dx2 = px + xOff; dx2 < px + pw; dx2 += step) {
                        ctx.beginPath();
                        ctx.arc(dx2, dy, 2.4, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
            }
            ctx.globalAlpha = 1.0;

            // Razor-thin horizontal comic/dimensional tear lines
            let lines = Math.round((4 + Math.floor(Math.random() * 4)) * fx.burstIntensity);
            for (let i = 0; i < lines; i++) {
                let ly = 14 + Math.random() * Math.max(1, height - 28);
                let lx = Math.random() * (width * 0.35);
                let lw = width * (0.25 + Math.random() * 0.65);
                ctx.globalAlpha = 0.85;
                ctx.fillStyle = palette[Math.floor(Math.random() * palette.length)];
                ctx.fillRect(lx, ly, lw, Math.random() < 0.25 ? 3.5 : 1.8);
            }
            // Rolling scanline bands + bright edge (kinds 1 & 3)
            if (fx.burstKind === 1 || fx.burstKind === 3) {
                let bands = 2 + Math.floor(Math.random() * 2);
                for (let b = 0; b < bands; b++) {
                    let by = Math.random() * Math.max(1, height - 20);
                    let bh = 6 + Math.random() * 18;
                    ctx.fillStyle = "rgba(0, 0, 0, 0.35)";
                    ctx.fillRect(0, by, width, bh);
                    ctx.fillStyle = palette[Math.floor(Math.random() * palette.length)];
                    ctx.fillRect(0, by + bh, width, 1.5);
                }
            }
            // Short vertical tear columns (kinds 2 & 3)
            if (fx.burstKind === 2 || fx.burstKind === 3) {
                let cols = 2 + Math.floor(Math.random() * 3);
                for (let c = 0; c < cols; c++) {
                    let cvx = Math.random() * width;
                    let cvw = 2 + Math.random() * 6;
                    let cvy = Math.random() * Math.max(1, height * 0.6);
                    let cvh = 20 + Math.random() * (height * 0.5);
                    ctx.globalAlpha = 0.8;
                    ctx.fillStyle = palette[Math.floor(Math.random() * palette.length)];
                    ctx.fillRect(cvx, cvy, cvw, cvh);
                }
                ctx.globalAlpha = 1.0;
            }
            // Comic halftone glitch strip(s) — denser with burstIntensity
            let strips = Math.max(1, Math.round(fx.burstIntensity));
            for (let strip = 0; strip < strips; strip++) {
                let hy = 24 + Math.random() * Math.max(1, height - 56);
                let hh = 10 + Math.random() * 14;
                let hx = Math.random() * (width * 0.3);
                let hw = width * 0.55;
                ctx.fillStyle = fx.altGlitchPalette
                    ? (Math.random() > 0.5 ? fx.rgbStr(fx.glitchColorC, 0.25) : fx.rgbStr(fx.glitchColorB, 0.28))
                    : (Math.random() > 0.5 ? fx.rgbStr(fx.glitchColorA, 0.25) : fx.rgbStr(fx.glitchColorB, 0.25));
                ctx.fillRect(hx, hy, hw, hh);
                ctx.fillStyle = fx.altGlitchPalette
                    ? (Math.random() > 0.5 ? fx.cssColor(fx.glitchColorC) : fx.cssColor(fx.glitchColorB))
                    : (Math.random() > 0.5 ? fx.cssColor(fx.glitchColorA) : fx.cssColor(fx.glitchColorB));
                for (let dx = hx + 4; dx < hx + hw - 4; dx += 6) {
                    for (let dy = hy + 2; dy < hy + hh - 2; dy += 5) {
                        ctx.beginPath();
                        ctx.arc(dx, dy, 1.1, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
            }
            // Tiny crisp pixel-shard offsets
            let shards = Math.round((7 + Math.floor(Math.random() * 5)) * fx.burstIntensity);
            for (let s = 0; s < shards; s++) {
                let sx = 16 + Math.random() * Math.max(1, width - 32);
                let sy = 16 + Math.random() * Math.max(1, height - 32);
                ctx.globalAlpha = 0.9;
                ctx.fillStyle = palette[Math.floor(Math.random() * palette.length)];
                ctx.fillRect(sx, sy, 3 + Math.random() * 11, 2 + Math.random() * 4);
            }
            ctx.globalAlpha = 1.0;
        }
    }

    // 6. Occasional white flash frame — the film's flash-cut stutter
    Rectangle {
        anchors.fill: parent
        visible: fx.burstEnabled && fx.glitchActive && fx.flashFrame
        color: "#ffffff"
        opacity: 0.10
    }
}
