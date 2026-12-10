import QtQuick
import Qt5Compat.GraphicalEffects

Item {
    id: auraRoot
    property bool active: false
    property bool outerBleed: true
    property real cornerRadius: 16
    property real auraIntensity: 0.85

    // Fade the whole aura in/out instead of popping on `active` flips.
    opacity: auraRoot.active ? 1.0 : 0.0
    visible: opacity > 0.001
    Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.InOutQuad } }

    QtObject {
        id: doomGlowState
        property real alpha: 0.24
        property real rad: 20
        Behavior on alpha { NumberAnimation { duration: 220; easing.type: Easing.OutQuad } }
        Behavior on rad { NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }
    }

    RectangularGlow {
        anchors.fill: parent
        visible: auraRoot.visible && auraRoot.outerBleed
        glowRadius: doomGlowState.rad
        spread: 0.02
        color: Qt.rgba(16/255, 185/255, 129/255, Math.max(0.10, doomGlowState.alpha))
        cornerRadius: auraRoot.cornerRadius
    }

    Canvas {
        id: doomEdgeCanvas
        anchors.fill: parent
        anchors.margins: auraRoot.outerBleed ? -56 : 0
        property var plumes: []
        property var specks: []
        property var motes: []
        property real ringPhase: 0.0

        function borderRay(theta, pad, cw, ch) {
            let ca = Math.cos(theta);
            let sa = Math.sin(theta);
            let hw = cw * 0.5;
            let hh = ch * 0.5;
            let cx = pad + hw;
            let cy = pad + hh;
            let tx = Math.abs(ca) > 0.0001 ? hw / Math.abs(ca) : 1e9;
            let ty = Math.abs(sa) > 0.0001 ? hh / Math.abs(sa) : 1e9;
            let dist = Math.min(tx, ty);
            return { x: cx + ca * dist, y: cy + sa * dist, dx: ca, dy: sa };
        }

        function spawnPlume(randomLife) {
            return {
                theta: Math.random() * Math.PI * 2,
                life: randomLife ? Math.random() : 0.0,
                speed: 0.005 + Math.random() * 0.008,
                rad: 18 + Math.random() * 18,
                maxOut: 5.0 + Math.random() * 9.0,
                tangDrift: (Math.random() - 0.5) * 10.0
            };
        }

        function spawnSpeck(randomLife) {
            let palette = ["#020604", "#020604", "#020604", "#020604", "#052e16", "#04120a", "#ffffff", "#a5f3fc", "#4ade80"];
            let c = palette[Math.floor(Math.random() * palette.length)];
            let dark = (c === "#020604" || c === "#052e16" || c === "#04120a");
            return {
                theta: Math.random() * Math.PI * 2,
                life: randomLife ? Math.random() : 0.0,
                speed: 0.010 + Math.random() * 0.016,
                maxOut: 6.0 + Math.pow(Math.random(), 1.15) * 18.0,
                tangDrift: (Math.random() - 0.5) * 9.0,
                r: dark ? (1.5 + Math.random() * 2.1) : (0.9 + Math.pow(Math.random(), 1.5) * 1.6),
                color: c
            };
        }

        function spawnMote() {
            let colors = ["52, 211, 153", "16, 185, 129", "167, 243, 208", "220, 252, 231"];
            return {
                x: Math.random(),
                y: Math.random(),
                r: 0.7 + Math.random() * 1.1,
                vy: -(0.0012 + Math.random() * 0.0022),
                vx: (Math.random() - 0.5) * 0.001,
                phase: Math.random() * Math.PI * 2,
                alpha: 0.14 + Math.random() * 0.22,
                rgb: colors[Math.floor(Math.random() * colors.length)]
            };
        }

        Component.onCompleted: {
            let pArr = [];
            for (let i = 0; i < 30; i++) pArr.push(spawnPlume(true));
            plumes = pArr;

            let sArr = [];
            for (let j = 0; j < 175; j++) sArr.push(spawnSpeck(true));
            specks = sArr;

            let mArr = [];
            for (let k = 0; k < 30; k++) mArr.push(spawnMote());
            motes = mArr;
        }

        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            let pad = auraRoot.outerBleed ? 56 : 0;
            let dir = auraRoot.outerBleed ? 1.0 : -1.0;
            let cw = width - pad * 2;
            let ch = height - pad * 2;
            if (cw <= 0 || ch <= 0) return;
            let intensity = 0.35 + auraRoot.auraIntensity * 0.65;
            // Doom power grows with intensity: more debris fields ignite
            let activePlumes = Math.max(10, Math.round(plumes.length * (0.50 + 0.50 * auraRoot.auraIntensity)));
            let activeSpecks = Math.max(44, Math.round(specks.length * (0.42 + 0.58 * auraRoot.auraIntensity)));

            // 1. Doctor Doom emerald-chartreuse arcane plumes
            for (let i = 0; i < activePlumes; i++) {
                let p = plumes[i];
                let env = Math.sin(p.life * Math.PI);
                if (env <= 0.02) continue;

                let ray = borderRay(p.theta, pad, cw, ch);
                let easeOut = Math.pow(p.life, 0.75);
                let out = (-3.0 + easeOut * p.maxOut) * dir;
                let gx = ray.x + ray.dx * out - ray.dy * (p.tangDrift * easeOut);
                let gy = ray.y + ray.dy * out + ray.dx * (p.tangDrift * easeOut);
                let r = p.rad * (0.78 + 0.32 * env);

                let g = ctx.createRadialGradient(gx, gy, 1, gx, gy, r);
                g.addColorStop(0.0, "rgba(255, 255, 255, " + (0.34 * env * intensity).toFixed(3) + ")");
                g.addColorStop(0.28, "rgba(103, 232, 249, " + (0.30 * env * intensity).toFixed(3) + ")");
                g.addColorStop(0.62, "rgba(34, 197, 94, " + (0.22 * env * intensity).toFixed(3) + ")");
                g.addColorStop(1.0, "rgba(2, 44, 34, 0)");
                ctx.fillStyle = g;
                ctx.beginPath();
                ctx.arc(gx, gy, r, 0, Math.PI * 2);
                ctx.fill();
            }

            // 2. Rotating Doom mystic/tech emerald rings near corners
            let ringCount = 4;
            for (let rc = 0; rc < ringCount; rc++) {
                let rx = (rc % 2 === 0) ? (pad + 14) : (width - pad - 14);
                let ry = (rc < 2) ? (pad + 14) : (height - pad - 14);
                let rr = 14 + (rc % 2) * 5 + auraRoot.auraIntensity * 5;
                ctx.save();
                ctx.translate(rx, ry);
                ctx.rotate(ringPhase * (rc % 2 === 0 ? 1 : -1.3) + rc * 1.1);
                ctx.strokeStyle = "rgba(74, 222, 128, " + (0.28 * intensity).toFixed(3) + ")";
                ctx.lineWidth = 1.6;
                for (let seg = 0; seg < 3; seg++) {
                    let a0 = seg * (Math.PI * 2 / 3);
                    ctx.beginPath();
                    ctx.arc(0, 0, rr, a0, a0 + 1.15);
                    ctx.stroke();
                }
                ctx.strokeStyle = "rgba(165, 243, 252, " + (0.36 * intensity).toFixed(3) + ")";
                ctx.lineWidth = 1.0;
                ctx.beginPath();
                ctx.arc(0, 0, rr * 0.66, 0.3, 2.2);
                ctx.stroke();
                ctx.restore();
            }

            // 3. White-cyan plasma & black Kirby Krackle debris specks
            for (let j = 0; j < activeSpecks; j++) {
                let s = specks[j];
                let env = Math.sin(s.life * Math.PI);
                if (env <= 0.02) continue;

                let ray = borderRay(s.theta, pad, cw, ch);
                let easeOut = Math.pow(s.life, 0.72);
                let out = (-1.5 + easeOut * s.maxOut) * dir;
                let sx = ray.x + ray.dx * out - ray.dy * (s.tangDrift * easeOut);
                let sy = ray.y + ray.dy * out + ray.dx * (s.tangDrift * easeOut);
                let sr = s.r * (0.55 + 0.55 * env) * (0.85 + 0.45 * auraRoot.auraIntensity);

                if (s.color === "#ffffff" || s.color === "#a5f3fc") {
                    ctx.globalAlpha = env * 0.60 * intensity;
                    ctx.fillStyle = "#22c55e";
                    ctx.beginPath();
                    ctx.arc(sx, sy, sr + 0.8, 0, Math.PI * 2);
                    ctx.fill();
                }

                ctx.globalAlpha = (s.color === "#020604" || s.color === "#052e16") ? (env * 0.95) : (env * 0.92 * intensity);
                ctx.fillStyle = s.color;
                ctx.beginPath();
                ctx.arc(sx, sy, sr, 0, Math.PI * 2);
                ctx.fill();
            }

            // 4. Subtle floating emerald dust motes inside the card
            for (let k = 0; k < motes.length; k++) {
                let m = motes[k];
                let mx = pad + m.x * cw;
                let my = pad + m.y * ch;
                let pulse = 0.65 + 0.35 * Math.sin(m.phase);
                ctx.globalAlpha = m.alpha * pulse;
                ctx.fillStyle = "rgb(" + m.rgb + ")";
                ctx.beginPath();
                ctx.arc(mx, my, m.r, 0, Math.PI * 2);
                ctx.fill();
            }
            ctx.globalAlpha = 1.0;
        }
    }

    Timer {
        interval: 45
        running: auraRoot.active && auraRoot.visible
        repeat: true
        onTriggered: {
            let base = 0.16 + auraRoot.auraIntensity * 0.40;
            doomGlowState.alpha = base + (Math.random() - 0.45) * 0.08;
            doomGlowState.rad = 15 + Math.round(auraRoot.auraIntensity * 20) + Math.round((Math.random() - 0.5) * 4);
            doomEdgeCanvas.ringPhase += 0.04 + auraRoot.auraIntensity * 0.09;

            let speedBoost = 0.70 + auraRoot.auraIntensity * 0.70;
            for (let i = 0; i < doomEdgeCanvas.plumes.length; i++) {
                let p = doomEdgeCanvas.plumes[i];
                p.life += p.speed * speedBoost;
                if (p.life >= 1.0) doomEdgeCanvas.plumes[i] = doomEdgeCanvas.spawnPlume(false);
            }
            for (let j = 0; j < doomEdgeCanvas.specks.length; j++) {
                let s = doomEdgeCanvas.specks[j];
                s.life += s.speed * speedBoost;
                if (s.life >= 1.0) doomEdgeCanvas.specks[j] = doomEdgeCanvas.spawnSpeck(false);
            }
            for (let k = 0; k < doomEdgeCanvas.motes.length; k++) {
                let m = doomEdgeCanvas.motes[k];
                m.x += m.vx;
                m.y += m.vy;
                m.phase += 0.08;
                if (m.y < 0) m.y = 1.0;
                if (m.x < 0) m.x = 1.0;
                if (m.x > 1) m.x = 0.0;
            }
            doomEdgeCanvas.requestPaint();
        }
    }
}
