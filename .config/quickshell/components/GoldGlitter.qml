import QtQuick
import "../theme"

// Sparse golden glitter drifting behind widget content during the New Year season.
Canvas {
    id: glitter

    property bool live: false
    property var specks: []

    function initSpecks() {
        let arr = [];
        for (let i = 0; i < 12; i++) {
            arr.push({
                x: Math.random() * Math.max(1, width),
                y: Math.random() * Math.max(1, height),
                r: 0.5 + Math.random() * 0.5,
                vy: 0.10 + Math.random() * 0.16,
                vx: (Math.random() - 0.5) * 0.12,
                phase: Math.random() * Math.PI * 2,
                twinkle: 0.08 + Math.random() * 0.10,
                tint: Math.random() < 0.5 ? Season.goldBright : Season.gold
            });
        }
        specks = arr;
    }

    onWidthChanged: if (specks.length === 0 && width > 0) initSpecks()
    onHeightChanged: if (specks.length === 0 && height > 0) initSpecks()

    onPaint: {
        let ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        for (let i = 0; i < specks.length; i++) {
            let s = specks[i];
            ctx.beginPath();
            ctx.arc(s.x, s.y, s.r, 0, Math.PI * 2);
            // Alpha swings between 0.35 and 0.8
            ctx.fillStyle = Qt.rgba(s.tint.r, s.tint.g, s.tint.b, 0.575 + 0.225 * Math.sin(s.phase));
            ctx.fill();
        }
    }

    Timer {
        interval: 120
        repeat: true
        running: glitter.live && glitter.visible
        onTriggered: {
            if (glitter.specks.length === 0) glitter.initSpecks();
            let list = glitter.specks;
            for (let i = 0; i < list.length; i++) {
                let s = list[i];
                s.y += s.vy * 2.4;
                s.x += s.vx * 2.4;
                s.phase += s.twinkle;
                if (s.y > glitter.height + 2) {
                    s.y = -2;
                    s.x = Math.random() * glitter.width;
                }
                if (s.x < -2) s.x = glitter.width + 2;
                if (s.x > glitter.width + 2) s.x = -2;
            }
            glitter.requestPaint();
        }
    }
}
