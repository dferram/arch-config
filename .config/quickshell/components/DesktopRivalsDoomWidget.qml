import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme"

Item {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 448
    implicitHeight: 207

    function findWrapper() {
        let p = root.parent;
        while (p) {
            if (p.overlay !== undefined && p.startDrag !== undefined) return p;
            if (p.wrapperRef !== undefined) return p.wrapperRef;
            p = p.parent;
        }
        return null;
    }
    readonly property var wrapper: findWrapper()
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true
    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"

    property color accent: "#10b981" // Refined Doctor Doom Emerald
    // Rotating poster pool — Marvel Rivals Season 12 "The Emperor Returns" key arts
    readonly property var posterPool: [
        "file://" + Quickshell.shellPath("assets/rivals-doom.jpg"),
        "file://" + Quickshell.shellPath("assets/rivals-doom-emperor.png"),
        "file://" + Quickshell.shellPath("assets/rivals-doom-comic.jpg"),
        "file://" + Quickshell.shellPath("assets/rivals-doom-reveal.jpg")
    ]
    // Posters whose subject sits high in frame (keep the mask in view under PreserveAspectCrop)
    readonly property var posterAlignTop: [false, false, false, false]
    property int posterIndex: 0
    property string posterShownOn: "A"
    property bool posterOverrideActive: false
    property string overridePosterPath: ""
    readonly property string posterPath: posterOverrideActive ? overridePosterPath : posterPool[posterIndex]

    // Poster changes only on workspace switch
    property int lastWorkspaceId: -1
    readonly property int currentWorkspaceId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id !== undefined) ? Hyprland.focusedWorkspace.id : -1
    onCurrentWorkspaceIdChanged: {
        if (root.lastWorkspaceId !== -1 && root.currentWorkspaceId !== root.lastWorkspaceId && !root.posterOverrideActive) {
            root.rotatePoster();
        }
        root.lastWorkspaceId = root.currentWorkspaceId;
    }

    property int months: 0
    property int days: 0
    property int hours: 0
    property int minutes: 0
    property int seconds: 0
    property bool eventPassed: false
    property bool lockPreviewState: false
    property real remainingHours: 720.0

    readonly property real auraIntensity: {
        if (eventPassed) return 1.0;
        let h = remainingHours;
        if (h >= 720) return 0.10;
        if (h >= 168) return 0.10 + 0.45 * (1.0 - (h - 168) / (720 - 168));
        if (h >= 24)  return 0.55 + 0.33 * (1.0 - (h - 24) / (168 - 24));
        return 0.88 + 0.12 * (1.0 - Math.max(0, h) / 24.0);
    }

    property var reminders: []

    function pad2(n) {
        return (n < 10 ? "0" : "") + Math.max(0, n);
    }

    // Crossfade to the next poster in the pool
    function rotatePoster() {
        let next = (root.posterIndex + 1) % root.posterPool.length;
        let nxt = (root.posterShownOn === "A") ? posterImgB : posterImgA;
        let cur = (root.posterShownOn === "A") ? posterImgA : posterImgB;
        nxt.source = root.posterPool[next];
        nxt.verticalAlignment = root.posterAlignTop[next] ? Image.AlignTop : Image.AlignVCenter;
        nxt.opacity = 0.72;
        cur.opacity = 0.0;
        root.posterShownOn = (root.posterShownOn === "A") ? "B" : "A";
        root.posterIndex = next;
    }

    // Reminder-photo override wins over the pool: hard-swap the visible image, stop the rotation
    onPosterPathChanged: {
        if (!posterImgA) return;
        let cur = (root.posterShownOn === "A") ? posterImgA : posterImgB;
        cur.source = root.posterPath;
        if (root.posterOverrideActive) {
            cur.verticalAlignment = Image.AlignVCenter;
            cur.opacity = 0.72;
            ((root.posterShownOn === "A") ? posterImgB : posterImgA).opacity = 0.0;
        }
    }

    function resolveTargetDate() {
        let now = new Date();
        // The real release is the reminder titled with *Rivals* AND categorised
        // *Marvel* — any other *Rivals*-titled reminder works as a generic
        // fallback so the countdown still tracks a user-set date.
        let premiere = null;
        let generic = null;
        if (root.reminders && Array.isArray(root.reminders)) {
            for (let i = 0; i < root.reminders.length; i++) {
                let r = root.reminders[i];
                let title = (r.title || "").toLowerCase();
                let cat = (r.category || "").toLowerCase();
                if (title.indexOf("rivals") === -1) continue;
                if (!r.date) continue;
                let parts = r.date.split("-");
                if (parts.length !== 3) continue;
                let hr = 0, mn = 0;
                if (r.time) {
                    let tparts = r.time.split(":");
                    hr = parseInt(tparts[0], 10) || 0;
                    mn = parseInt(tparts[1], 10) || 0;
                }
                let candidate = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10), hr, mn, 0);
                if (candidate.getTime() <= now.getTime()) continue;
                if (cat === "marvel") {
                    if (r.photo && r.photo.trim() && r.photo.indexOf("rivals-doom") === -1) {
                        root.overridePosterPath = (r.photo.startsWith("http") || r.photo.startsWith("file://")) ? r.photo : ("file://" + r.photo);
                        root.posterOverrideActive = true;
                    }
                    if (!premiere || candidate.getTime() < premiere.getTime()) premiere = candidate;
                } else if (!generic || candidate.getTime() < generic.getTime()) {
                    generic = candidate;
                }
            }
        }
        if (premiere) return premiere;
        if (generic) return generic;
        // Fallback: Marvel Rivals Season 12 "The Emperor Returns" — Doom playable
        // January 8, 2027 at 12:00 UTC = 06:00 CST
        return new Date(2027, 0, 8, 6, 0, 0);
    }

    property bool isReleaseDay: false

    function updateCountdown() {
        if (root.lockPreviewState) return;
        let target = resolveTargetDate();
        let now = new Date();
        let dayBefore = new Date(target.getFullYear(), target.getMonth(), target.getDate() - 1, 0, 0, 0);
        root.isReleaseDay = (now.getTime() >= dayBefore.getTime());

        if (target.getTime() <= now.getTime()) {
            root.months = 0;
            root.days = 0;
            root.hours = 0;
            root.minutes = 0;
            root.seconds = 0;
            root.remainingHours = 0;
            root.eventPassed = true;
            return;
        }

        root.eventPassed = false;
        root.remainingHours = Math.max(0, (target.getTime() - now.getTime()) / 3600000.0);

        let yDiff = target.getFullYear() - now.getFullYear();
        let mDiff = target.getMonth() - now.getMonth() + yDiff * 12;

        let anchor = new Date(now.getTime());
        anchor.setFullYear(now.getFullYear() + Math.floor((now.getMonth() + mDiff) / 12));
        anchor.setMonth(((now.getMonth() + mDiff) % 12 + 12) % 12);

        if (anchor.getTime() > target.getTime()) {
            mDiff--;
            anchor = new Date(now.getTime());
            let targetMonthIndex = now.getMonth() + mDiff;
            anchor.setFullYear(now.getFullYear() + Math.floor(targetMonthIndex / 12));
            anchor.setMonth(((targetMonthIndex % 12) + 12) % 12);
        }

        let diffSecs = Math.floor((target.getTime() - anchor.getTime()) / 1000);
        let sec = diffSecs % 60;
        let min = Math.floor(diffSecs / 60) % 60;
        let hr = Math.floor(diffSecs / 3600) % 24;
        let dy = Math.floor(diffSecs / 86400);

        root.months = Math.max(0, mDiff);
        root.days = Math.max(0, dy);
        root.hours = Math.max(0, hr);
        root.minutes = Math.max(0, min);
        root.seconds = Math.max(0, sec);
    }

    // Read reminders from backend hypr-reminders
    Process {
        id: readRemindersProc
        command: [Quickshell.env("HOME") + "/.local/bin/hypr-reminders", "list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let list = JSON.parse(txt);
                    if (Array.isArray(list)) {
                        root.reminders = list;
                        root.updateCountdown();
                    }
                } catch(e) {}
            }
        }
    }

    Timer {
        interval: 1000
        running: root.isLive
        repeat: true
        onTriggered: root.updateCountdown()
    }

    // Auto-cycle the poster pool on the desktop too (lock cards rotate per activation)
    Timer {
        interval: 30000
        running: root.isLive && !root.posterOverrideActive
        repeat: true
        onTriggered: root.rotatePoster()
    }

    Component.onCompleted: updateCountdown()

    // =========================================================================
    // AMBIENT GLOW & BEHIND-BORDER DOOM KRACKLE (Peeking out from behind edges)
    // =========================================================================
    Item {
        anchors.fill: parent
        z: 0

        QtObject {
            id: doomGlowState
            property real alpha: 0.18
            property real rad: 18
            Behavior on alpha { NumberAnimation { duration: 220; easing.type: Easing.OutQuad } }
            Behavior on rad { NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }
        }

        RectangularGlow {
            anchors.fill: parent
            glowRadius: doomGlowState.rad
            spread: 0.02
            color: Qt.rgba(16/255, 185/255, 129/255, Math.max(0.08, doomGlowState.alpha))
            cornerRadius: 20
        }

        // Truly random Doctor Doom green fire & fine Kirby Krackle radiating outward from widget center
        Canvas {
            id: doomBehindEdgeCanvas
            anchors.fill: parent
            anchors.margins: -56
            property var plumes: []
            property var specks: []

            // Ray from widget center at angle theta -> exact point on rounded-rect border + outward unit vector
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
                let isDark = palette[Math.floor(Math.random() * palette.length)];
                let dark = (isDark === "#020604" || isDark === "#052e16" || isDark === "#04120a");
                return {
                    theta: Math.random() * Math.PI * 2,
                    life: randomLife ? Math.random() : 0.0,
                    speed: 0.010 + Math.random() * 0.016,
                    maxOut: 6.0 + Math.pow(Math.random(), 1.15) * 18.0,
                    tangDrift: (Math.random() - 0.5) * 9.0,
                    r: dark ? (1.5 + Math.random() * 2.1) : (0.9 + Math.pow(Math.random(), 1.5) * 1.6),
                    color: isDark
                };
            }

            property real ringPhase: 0.0

            Component.onCompleted: {
                let pArr = [];
                for (let i = 0; i < 32; i++) pArr.push(spawnPlume(true));
                plumes = pArr;

                let sArr = [];
                for (let j = 0; j < 190; j++) sArr.push(spawnSpeck(true));
                specks = sArr;
            }

            onPaint: {
                let ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                let pad = 56;
                let cw = width - pad * 2;
                let ch = height - pad * 2;
                let intensity = root.eventPassed ? 1.0 : (0.35 + root.auraIntensity * 0.65);
                // Doom power grows as the release nears: more debris fields ignite
                let activePlumes = Math.max(10, Math.round(plumes.length * (0.50 + 0.50 * root.auraIntensity)));
                let activeSpecks = Math.max(48, Math.round(specks.length * (0.42 + 0.58 * root.auraIntensity)));

                // 1. Random outward-radiating Doctor Doom emerald-chartreuse arcane plumes
                for (let i = 0; i < activePlumes; i++) {
                    let p = plumes[i];
                    let env = Math.sin(p.life * Math.PI);
                    if (env <= 0.02) continue;

                    let ray = borderRay(p.theta, pad, cw, ch);
                    let easeOut = Math.pow(p.life, 0.75);
                    let out = -3.0 + easeOut * p.maxOut;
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

                // 2. Rotating Doom mystic/tech emerald rings near corners (intensity scales with proximity)
                let ringCount = 2 + Math.round(root.auraIntensity * 2);
                for (let rc = 0; rc < ringCount; rc++) {
                    let rx = (rc % 2 === 0) ? (pad + 14) : (width - pad - 14);
                    let ry = (rc < 2) ? (pad + 14) : (height - pad - 14);
                    let rr = 14 + (rc % 2) * 5 + root.auraIntensity * 6;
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

                // 3. White-cyan plasma & black crackling debris specks (MvC3 / Doom beam style)
                for (let j = 0; j < activeSpecks; j++) {
                    let s = specks[j];
                    let env = Math.sin(s.life * Math.PI);
                    if (env <= 0.02) continue;

                    let ray = borderRay(s.theta, pad, cw, ch);
                    let easeOut = Math.pow(s.life, 0.72);
                    let out = -1.5 + easeOut * s.maxOut;
                    let sx = ray.x + ray.dx * out - ray.dy * (s.tangDrift * easeOut);
                    let sy = ray.y + ray.dy * out + ray.dx * (s.tangDrift * easeOut);
                    let sr = s.r * (0.55 + 0.55 * env) * (0.85 + 0.45 * root.auraIntensity);

                    let isDarkSpeck = (s.color === "#020604" || s.color === "#052e16" || s.color === "#04120a");
                    if (isDarkSpeck) {
                        ctx.globalAlpha = env * 0.95;
                        ctx.fillStyle = s.color;
                        ctx.beginPath();
                        ctx.arc(sx, sy, sr, 0, Math.PI * 2);
                        ctx.fill();
                    } else {
                        // Soft blurred light-green arcane glow (fast radial gradient, zero shadowBlur lag)
                        let glowR = sr * 3.4;
                        let g = ctx.createRadialGradient(sx, sy, 0.2, sx, sy, glowR);
                        g.addColorStop(0.0, "rgba(187, 247, 208, " + (0.85 * env * intensity).toFixed(3) + ")");
                        g.addColorStop(0.35, "rgba(74, 222, 128, " + (0.50 * env * intensity).toFixed(3) + ")");
                        g.addColorStop(1.0, "rgba(34, 197, 94, 0)");
                        ctx.globalAlpha = 1.0;
                        ctx.fillStyle = g;
                        ctx.beginPath();
                        ctx.arc(sx, sy, glowR, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
                ctx.globalAlpha = 1.0;
            }
        }

        Timer {
            interval: 45
            running: (root.isLive || root.eventPassed) && root.visible
            repeat: true
            onTriggered: {
                let base = 0.16 + root.auraIntensity * 0.42;
                doomGlowState.alpha = base + (Math.random() - 0.45) * 0.08;
                doomGlowState.rad = 15 + Math.round(root.auraIntensity * 22) + Math.round((Math.random() - 0.5) * 4);
                doomBehindEdgeCanvas.ringPhase += 0.04 + root.auraIntensity * 0.09;

                let speedBoost = 0.70 + root.auraIntensity * 0.70;
                for (let i = 0; i < doomBehindEdgeCanvas.plumes.length; i++) {
                    let p = doomBehindEdgeCanvas.plumes[i];
                    p.life += p.speed * speedBoost;
                    if (p.life >= 1.0) doomBehindEdgeCanvas.plumes[i] = doomBehindEdgeCanvas.spawnPlume(false);
                }
                for (let j = 0; j < doomBehindEdgeCanvas.specks.length; j++) {
                    let s = doomBehindEdgeCanvas.specks[j];
                    s.life += s.speed * speedBoost;
                    if (s.life >= 1.0) doomBehindEdgeCanvas.specks[j] = doomBehindEdgeCanvas.spawnSpeck(false);
                }
                doomBehindEdgeCanvas.requestPaint();
            }
        }
    }

    // =========================================================================
    // MAIN WIDGET CARD BODY (Clean Obsidian Liquid Glass Container)
    // =========================================================================
    Rectangle {
        id: cardBody
        anchors.fill: parent
        radius: 20
        color: "#090a0f"
        border.color: Qt.rgba(16/255, 185/255, 129/255, 0.22 + root.auraIntensity * 0.26)
        border.width: 1
        clip: true
        z: 1

        // =====================================================================
        // POSTER BACKGROUND WITH OBSIDIAN GRADIENT MASK
        // =====================================================================
        Item {
            id: posterContainer
            anchors.fill: parent
            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: cardBody.width
                    height: cardBody.height
                    radius: cardBody.radius
                }
            }

            Image {
                id: posterImgA
                anchors.fill: parent
                source: root.posterPath
                fillMode: Image.PreserveAspectCrop
                verticalAlignment: (!root.posterOverrideActive && root.posterAlignTop[root.posterIndex]) ? Image.AlignTop : Image.AlignVCenter
                asynchronous: true
                smooth: true
                opacity: 0.72
                Behavior on opacity { NumberAnimation { duration: 1200; easing.type: Easing.InOutQuad } }
            }

            Image {
                id: posterImgB
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                opacity: 0.0
                Behavior on opacity { NumberAnimation { duration: 1200; easing.type: Easing.InOutQuad } }
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: Qt.rgba(0.02, 0.03, 0.04, 0.18) }
                    GradientStop { position: 0.50; color: Qt.rgba(0.01, 0.02, 0.03, 0.32) }
                    GradientStop { position: 1.0; color: Qt.rgba(0.01, 0.02, 0.02, 0.58) }
                }
            }

        }

        // Floating emerald/cosmic dust motes (Doom arcane embers)
        Canvas {
            id: rivalsEmbersCanvas
            anchors.fill: parent
            z: 2
            property var motes: []
            property real lastInitW: 0
            property real lastInitH: 0

            function initMotes() {
                if (width <= 0 || height <= 0) return;
                lastInitW = width;
                lastInitH = height;
                let count = Math.min(34, Math.max(14, Math.round((width * height) / 6500)));
                let colors = ["52, 211, 153", "16, 185, 129", "167, 243, 208", "220, 252, 231", "62, 230, 220"];
                let arr = [];
                for (let i = 0; i < count; i++) {
                    arr.push({
                        x: Math.random() * width,
                        y: Math.random() * height,
                        r: 0.45 + Math.random() * 0.85,
                        vy: -(0.12 + Math.random() * 0.22),
                        vx: (Math.random() - 0.5) * 0.12,
                        phase: Math.random() * Math.PI * 2,
                        alpha: 0.05 + Math.random() * 0.11,
                        rgb: colors[Math.floor(Math.random() * colors.length)]
                    });
                }
                motes = arr;
                requestPaint();
            }

            onWidthChanged: if (width > 0 && height > 0 && (motes.length === 0 || Math.abs(width - lastInitW) > 12)) initMotes()
            onHeightChanged: if (width > 0 && height > 0 && (motes.length === 0 || Math.abs(height - lastInitH) > 12)) initMotes()

            onPaint: {
                let ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                for (let i = 0; i < motes.length; i++) {
                    let m = motes[i];
                    let pulse = 0.65 + 0.35 * Math.sin(m.phase);
                    let a = m.alpha * pulse;
                    // Soft outer halo
                    ctx.beginPath();
                    ctx.arc(m.x, m.y, m.r * 2.0, 0, Math.PI * 2);
                    ctx.fillStyle = "rgba(" + m.rgb + ", " + (a * 0.14) + ")";
                    ctx.fill();
                    // Crisp mote core
                    ctx.beginPath();
                    ctx.arc(m.x, m.y, m.r, 0, Math.PI * 2);
                    ctx.fillStyle = "rgba(" + m.rgb + ", " + a + ")";
                    ctx.fill();
                }
            }

            Timer {
                interval: 100
                repeat: true
                running: root.isLive && rivalsEmbersCanvas.visible
                onTriggered: {
                    if (rivalsEmbersCanvas.motes.length === 0) rivalsEmbersCanvas.initMotes();
                    let list = rivalsEmbersCanvas.motes;
                    for (let i = 0; i < list.length; i++) {
                        let m = list[i];
                        m.phase += 0.08;
                        m.y += m.vy * 2.0;
                        m.x += m.vx * 2.0 + Math.sin(m.phase * 0.5) * 0.12;
                        if (m.y < -4) {
                            m.y = rivalsEmbersCanvas.height + 4;
                            m.x = Math.random() * rivalsEmbersCanvas.width;
                        }
                        if (m.x < -4) m.x = rivalsEmbersCanvas.width + 4;
                        if (m.x > rivalsEmbersCanvas.width + 4) m.x = -4;
                    }
                    rivalsEmbersCanvas.requestPaint();
                }
            }
        }

        // Top Specular Hairline (Rivals cyan sheen)
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            height: 1
            z: 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.25; color: Qt.rgba(62/255, 230/255, 220/255, 0.22 + root.auraIntensity * 0.22) }
                GradientStop { position: 0.50; color: Qt.rgba(62/255, 230/255, 220/255, 0.36 + root.auraIntensity * 0.30) }
                GradientStop { position: 0.75; color: Qt.rgba(62/255, 230/255, 220/255, 0.22 + root.auraIntensity * 0.22) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // ---- HEADER: Marvel Rivals Logo & Season Subtitle ----
        Row {
            id: header
            x: 16; y: 14
            width: parent.width - 32
            spacing: 8
            z: 3

            Image {
                source: "file://" + Quickshell.shellPath("assets/rivals-logo.png")
                height: 20
                width: Math.round(height * (277.0 / 110.0))
                fillMode: Image.PreserveAspectFit
                anchors.verticalCenter: parent.verticalCenter
                smooth: true
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "· SEASON 12"
                color: Qt.rgba(255, 255, 255, 0.75)
                font.family: theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.Black
                font.italic: true
                font.letterSpacing: 1.2
            }
        }

        // ---- MAIN COUNTDOWN (Centered with breathing room - NO date box below, NO boxes around numbers) ----
        Column {
            id: centerCountdown
            visible: !root.eventPassed
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 14
            spacing: 14
            z: 3
            width: parent.width - 24

            // Top Banner Title: "DOOM IS COMING" (or "DOOM IS HERE" from Jan 7)
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.isReleaseDay ? "DOOM IS HERE" : "DOOM IS COMING"
                color: "#ffffff"
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Black
                font.italic: true
                font.letterSpacing: 2.2
            }

            // 5-Segment Countdown Row (Clean Rivals float; whole widget carries Retro iOS 6 gloss)
            Row {
                id: countdownRow
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: root.width > 400 ? 14 : 10

                Repeater {
                    model: [
                        { "lbl": "MONTHS", "val": root.pad2(root.months) },
                        { "lbl": "DAYS",   "val": root.pad2(root.days) },
                        { "lbl": "HOURS",  "val": root.pad2(root.hours) },
                        { "lbl": "MIN",    "val": root.pad2(root.minutes) },
                        { "lbl": "SEC",    "val": root.pad2(root.seconds) }
                    ]

                    delegate: Row {
                        required property var modelData
                        required property int index
                        spacing: root.width > 400 ? 14 : 10

                        Column {
                            spacing: 2

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: segDigits.implicitWidth
                                height: segDigits.implicitHeight

                                FallingDigits {
                                    id: segDigits
                                    anchors.centerIn: parent
                                    value: modelData.val
                                    fontFamily: theme.fontFamily
                                    pixelSize: root.width > 400 ? 34 : 28
                                    fontWeight: Font.Bold
                                    textColor: "#ffffff"
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.lbl
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                font.letterSpacing: 1.0
                                color: Qt.rgba(255, 255, 255, 0.78)
                            }
                        }

                        Text {
                            visible: index < 4
                            text: ":"
                            font.family: theme.fontFamily
                            font.pixelSize: root.width > 400 ? 24 : 20
                            font.weight: Font.Bold
                            color: Qt.rgba(255, 255, 255, 0.45)
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: -7
                        }
                    }
                }
            }
        }

        // ---- EVENT ARRIVED: MINIMALIST "DOOM IS HERE" ----
        Text {
            visible: root.eventPassed
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 10
            width: parent.width - 36
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            z: 3
            text: "DOOM IS HERE"
            color: "#ffffff"
            font.family: theme.fontFamily
            font.pixelSize: root.width > 400 ? 24 : 19
            font.weight: Font.Black
            font.italic: true
            font.letterSpacing: 3.4
        }

        // Drag Interaction Handler
        MouseArea {
            id: dragArea
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
            z: 10
            property real startScreenX: 0
            property real startScreenY: 0
            property bool isDragging: false

            onPressed: (mouse) => {
                if (mouse.button !== Qt.LeftButton) return;
                let w = root.wrapper || root.findWrapper();
                let target = (w && w.parent) ? w.parent : null;
                if (target) {
                    let pt = dragArea.mapToItem(target, mouse.x, mouse.y);
                    startScreenX = pt.x;
                    startScreenY = pt.y;
                } else {
                    startScreenX = mouse.x;
                    startScreenY = mouse.y;
                }
                isDragging = false;
            }

            onPositionChanged: (mouse) => {
                if (!pressed || (mouse.buttons & Qt.LeftButton) === 0) {
                    if (isDragging) {
                        isDragging = false;
                        let w = root.wrapper || root.findWrapper();
                        if (w) w.endDrag();
                    }
                    return;
                }
                let w = root.wrapper || root.findWrapper();
                let target = (w && w.parent) ? w.parent : null;
                let curX = mouse.x;
                let curY = mouse.y;
                if (target) {
                    let pt = dragArea.mapToItem(target, mouse.x, mouse.y);
                    curX = pt.x;
                    curY = pt.y;
                }
                let dx = curX - startScreenX;
                let dy = curY - startScreenY;

                if (!isDragging && Math.hypot(dx, dy) > 5) {
                    isDragging = true;
                    if (w) w.startDrag(mouse.x, mouse.y);
                }
                if (isDragging && w) {
                    w.updateDrag(dx, dy);
                }
            }

            onReleased: {
                if (isDragging) {
                    let w = root.wrapper || root.findWrapper();
                    if (w) w.endDrag();
                    isDragging = false;
                }
            }

            onCanceled: {
                if (isDragging) {
                    let w = root.wrapper || root.findWrapper();
                    if (w) w.endDrag();
                    isDragging = false;
                }
            }

            onClicked: (mouse) => {
                if (mouse.button !== Qt.LeftButton || isDragging) return;
                root.rotatePoster();
                if (!readRemindersProc.running) readRemindersProc.running = true;
            }
        }
    }
}
