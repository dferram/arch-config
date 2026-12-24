import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.UPower
import "../theme"

// ==============================================================================
// LOCK SURFACE — per-monitor lock UI
//  · Idle:     monumental OLED flip clock (same look as the old hyprlock)
//  · Revealed: clock shrinks to the top, control panel rises (media, status, auth)
// Reveal on click or on any key press; Esc / 20 s idle returns to the clock.
// ==============================================================================
Item {
    id: root
    required property LockContext ctx
    property string screenName: ""

    Theme { id: theme; isLight: root.isLight }

    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    property string lockClockMode: "auto"
    property string glassClockStyle: "tahoe"
    property real glassFrost: 0.36
    property bool clockBgBlur: true
    property bool clockCustomizing: false
    readonly property bool isRetro: widgetTheme === "retro"
    readonly property bool isClockRetro: lockClockMode === "retro" ? true : (lockClockMode === "glass" ? false : isRetro)
    readonly property bool isLight: isRetro && widgetColorMode === "light"

    onShowControlPanelChanged: if (showControlPanel) clockCustomizing = false

    function setLockClockMode(m) {
        root.lockClockMode = m;
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + m + "' > ~/.cache/quickshell-lock-clock-mode"]);
    }

    function setGlassClockStyle(st) {
        root.glassClockStyle = st;
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + st + "' > ~/.cache/quickshell-lock-clock-style"]);
    }

    function setGlassFrost(v) {
        root.glassFrost = Math.max(0.10, Math.min(0.80, v));
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + root.glassFrost.toFixed(2) + "' > ~/.cache/quickshell-lock-clock-frost"]);
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/quickshell-widget-theme"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let v = text().trim();
            if (v === "retro" || v === "glass" || v === "dynamic") root.widgetTheme = v;
        }
    }
    FileView {
        path: Quickshell.env("HOME") + "/.cache/quickshell-widget-color-mode"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let v = text().trim();
            if (v === "light" || v === "dark") root.widgetColorMode = v;
        }
    }
    FileView {
        path: Quickshell.env("HOME") + "/.cache/quickshell-lock-clock-style"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let v = text().trim();
            const validStyles = ["tahoe", "ios_bold", "rounded", "baloo", "liberation", "noto", "quicksand", "syncopate", "plex", "cascadia", "geist", "iosevka", "zed", "martian", "ios_thin", "tall", "freesans", "serif", "serif_italic", "serif_light", "outline", "rails", "mono", "fira"];
            if (validStyles.indexOf(v) !== -1) root.glassClockStyle = v;
        }
    }
    FileView {
        path: Quickshell.env("HOME") + "/.cache/quickshell-lock-clock-mode"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let v = text().trim();
            if (v === "auto" || v === "glass" || v === "retro") root.lockClockMode = v;
        }
    }
    FileView {
        path: Quickshell.env("HOME") + "/.cache/quickshell-lock-clock-blur"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let v = text().trim();
            if (v === "on" || v === "off") root.clockBgBlur = (v === "on");
        }
    }

    readonly property string iconFont: "GeistMono Nerd Font Propo"
    readonly property color glass: "#d90f0f14"
    readonly property color glassHover: "#e61a1a21"
    readonly property bool revealed: ctx.revealed

    // Identity block state — avatar picked from Settings lands in ~/.face
    property bool hasAvatar: false
    readonly property string userDisplayName: {
        let u = Quickshell.env("USER") || "User";
        return u.charAt(0).toUpperCase() + u.slice(1);
    }
    readonly property string userInitial: userDisplayName.charAt(0)
    Process {
        id: avatarCheckProc
        command: ["sh", "-c", "test -f ~/.face && echo 1 || echo 0"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.hasAvatar = (text.trim() === "1") }
    }
    Connections {
        target: root
        function onShowControlPanelChanged() { if (root.showControlPanel) avatarCheckProc.running = true; }
    }

    readonly property bool hasLaptopScreen: {
        for (let i = 0; i < Quickshell.screens.length; i++) {
            let s = Quickshell.screens[i];
            if (s && s.name && s.name.indexOf("eDP") !== -1) return true;
        }
        return false;
    }
    readonly property bool isLaptopScreen: {
        if (screenName.indexOf("eDP") !== -1) return true;
        if (!hasLaptopScreen && Quickshell.screens.length > 0) {
            let first = Quickshell.screens[0];
            return first && (first.name || "") === screenName;
        }
        return false;
    }
    readonly property bool countdownFocused: root.revealed && root.ctx.focusedCountdown !== ""
    readonly property bool showFocusedCountdown: countdownFocused && (root.ctx.focusedScreen !== "" ? root.ctx.focusedScreen === root.screenName : isLaptopScreen)
    readonly property bool showControlPanel: root.revealed && !countdownFocused && root.isLaptopScreen
    readonly property color accent: lockMedia.hasTrack ? lockMedia.mediaAccentColor : theme.blue
    // Browser players dump a tiny thumbnail to a /tmp file; when the MPRIS
    // metadata carries the YouTube watch URL the canonical ytimg thumb is
    // far sharper. sddefault always exists — getResolvedArtUrl upgrades it
    // to maxresdefault and the per-Image fallback tiers walk back down.
    readonly property string artUrl: {
        if (!lockMedia.hasTrack) return "";
        try {
            const meta = lockMedia.activePlayer ? lockMedia.activePlayer.metadata : null;
            const xu = meta ? (meta["xesam:url"] || "").toString() : "";
            const m = /(?:youtube\.com\/watch\?[^ ]*v=|youtu\.be\/|youtube\.com\/(?:shorts|embed)\/)([A-Za-z0-9_-]{6,20})/.exec(xu);
            if (m) return "https://i.ytimg.com/vi/" + m[1] + "/sddefault.jpg";
        } catch(e) {}
        return lockMedia.artUrl;
    }
    readonly property bool hasArt: artUrl !== ""

    function getResolvedArtUrl(url) {
        if (!url) return "";
        if (url.startsWith("https://i.scdn.co/image/")) {
            let id = url.substring(url.lastIndexOf("/") + 1).split("?")[0];
            if (id) return "file:///home/ferram/.cache/spotify-covers/" + id + ".jpg";
        }
        // YouTube/MPRIS thumbnails ship low-res (default/mqdefault ~120-320px) —
        // request the max-res variant; the Image falls back on error.
        if (/^(https?:)?\/\/(i\d*\.)?ytimg\.com\//.test(url)) {
            return url.replace(/\/(default|mqdefault|hqdefault|sddefault|maxresdefault)(\d*)(\.(jpg|jpeg|webp|png))/,
                               "/maxresdefault$2$3");
        }
        // Google-hosted art (YouTube Music / ggpht) carries a =w60-h60 size
        // suffix — bump it to hi-res.
        if (/googleusercontent\.com\//.test(url) || /ggpht\.com\//.test(url)) {
            if (/=w\d+/.test(url))
                return url.replace(/=w\d+(-h\d+)?(-[a-z0-9]+)*$/i, "=w1200-h1200");
            return url.replace(/=s\d+(-[a-z0-9]+)*$/i, "=s1200");
        }
        return url;
    }

    // One quality tier below getResolvedArtUrl: maxres -> hq (exists for
    // virtually every video). Returns "" when nothing sensible exists.
    function getArtFallbackUrl(url) {
        if (/maxresdefault/.test(url)) {
            return url.replace(/maxresdefault(\d*)(\.(jpg|jpeg|webp|png))/, "hqdefault$1$2");
        }
        return "";
    }

    function getPastelWaveColor(col) {
        if (!col) return Qt.rgba(0.85, 0.82, 0.95, 0.95);
        let r = col.r, g = col.g, b = col.b;
        let max = Math.max(r, g, b);
        let min = Math.min(r, g, b);
        let d = max - min;
        let h = 0;
        if (d > 0.001) {
            if (max === r) h = ((g - b) / d + (g < b ? 6 : 0)) / 6;
            else if (max === g) h = ((b - r) / d + 2) / 6;
            else h = ((r - g) / d + 4) / 6;
        }
        // Material You Tone 80/85 mapping: soft, luminous, aesthetic pastel
        let s = 0.38;
        let v = 0.94;
        let i = Math.floor(h * 6);
        let f = h * 6 - i;
        let p = v * (1 - s);
        let q = v * (1 - f * s);
        let t = v * (1 - (1 - f) * s);
        let mod = i % 6;
        let ro = [v, q, p, p, t, v][mod];
        let go = [t, v, v, q, p, p][mod];
        let bo = [p, p, t, v, v, q][mod];
        return Qt.rgba(ro, go, bo, 0.96);
    }
    property color waveColor: getPastelWaveColor(root.accent)
    Behavior on waveColor { ColorAnimation { duration: 600; easing.type: Easing.InOutQuad } }

    // Smooth, slightly springy curve shared by every reveal transition
    readonly property int revealDuration: 620

    Rectangle {
        anchors.fill: parent
        color: "black"
    }

    // ==========================================================================
    // WALLPAPER-ONLY IDLE — crisp hyprpaper image, nothing else on top
    // ==========================================================================
    CrossfadeImage {
        id: wallOnly
        anchors.fill: parent
        source: root.ctx.wallpaperUrl
        fillMode: Image.PreserveAspectCrop
        fadeDuration: 1100
        opacity: (root.ctx.wallpaperMode && status === Image.Ready) ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 500; easing.type: Easing.InOutQuad } }

        // Dim veil for control-panel readability when revealed
        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: root.showControlPanel ? 0.55 : 0.0
            Behavior on opacity { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutCubic } }
        }
    }

    // ==========================================================================
    // BACKGROUND (revealed only): blurred album art + accent glow on OLED black
    // ==========================================================================
    property bool flipArt: false
    onArtUrlChanged: {
        if (root.artUrl !== "") flipArt = !flipArt;
    }

    Item {
        id: backdrop
        anchors.fill: parent
        opacity: root.ctx.wallpaperMode ? 0.0 : (root.showControlPanel ? 1.0 : (((!root.isClockRetro || root.hasArt) && !root.showFocusedCountdown) ? (root.isClockRetro ? 0.75 : 1.0) : 0.0))
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutCubic } }

        // Blurred wallpaper base (shown only when no media is playing or no artwork)
        CrossfadeImage {
            id: wallImg
            anchors.fill: parent
            source: root.ctx.wallpaperUrl
            fillMode: Image.PreserveAspectCrop
            sourceSize: root.clockBgBlur ? Qt.size(512, 512) : Qt.size(2560, 2560)
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: wallImg
            visible: opacity > 0.01
            blurEnabled: root.clockBgBlur
            blur: 0.72
            blurMax: 48
            saturation: 0.35
            brightness: 0.10
            opacity: (!root.hasArt && wallImg.status === Image.Ready) ? 0.92 : 0.0
            Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }
        }

        // Blurred album art A (crossfade layer)
        Image {
            id: bgArtA
            anchors.fill: parent
            // 3-tier quality: maxres -> hq -> raw (each level only steps down
            // once, so a 404 can never loop).
            property int artTier: 0
            property string trackedArtUrl: root.artUrl
            onTrackedArtUrlChanged: artTier = 0
            readonly property string tier0Src: root.getResolvedArtUrl(root.artUrl)
            readonly property string tier1Src: root.getArtFallbackUrl(tier0Src)
            source: !root.flipArt ? (artTier === 0 ? tier0Src : (artTier === 1 && tier1Src !== "" ? tier1Src : root.artUrl)) : ""
            // Stremio art is usually a wide title-logo PNG — fit it so the
            // whole title stays readable instead of zooming/cropping it.
            fillMode: lockMedia.isStremio ? Image.PreserveAspectFit : Image.PreserveAspectCrop
            sourceSize.width: root.clockBgBlur ? 640 : 1280
            sourceSize.height: root.clockBgBlur ? 640 : 1280
            asynchronous: true
            visible: false

            onStatusChanged: {
                if (status === Image.Error && artTier < 2) {
                    artTier = (artTier === 0 && tier1Src !== "") ? 1 : 2;
                }
            }
        }
        MultiEffect {
            anchors.fill: parent
            source: bgArtA
            visible: opacity > 0.01
            blurEnabled: root.clockBgBlur
            blur: 0.34
            blurMax: 52
            saturation: 0.80
            brightness: -0.02
            opacity: (!root.flipArt && root.hasArt && bgArtA.status === Image.Ready) ? 0.95 : 0.0
            Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
        }

        // Blurred album art B (crossfade layer)
        Image {
            id: bgArtB
            anchors.fill: parent
            property int artTier: 0
            property string trackedArtUrl: root.artUrl
            onTrackedArtUrlChanged: artTier = 0
            readonly property string tier0Src: root.getResolvedArtUrl(root.artUrl)
            readonly property string tier1Src: root.getArtFallbackUrl(tier0Src)
            source: root.flipArt ? (artTier === 0 ? tier0Src : (artTier === 1 && tier1Src !== "" ? tier1Src : root.artUrl)) : ""
            fillMode: lockMedia.isStremio ? Image.PreserveAspectFit : Image.PreserveAspectCrop
            sourceSize.width: root.clockBgBlur ? 640 : 1280
            sourceSize.height: root.clockBgBlur ? 640 : 1280
            asynchronous: true
            visible: false

            onStatusChanged: {
                if (status === Image.Error && artTier < 2) {
                    artTier = (artTier === 0 && tier1Src !== "") ? 1 : 2;
                }
            }
        }
        MultiEffect {
            anchors.fill: parent
            source: bgArtB
            visible: opacity > 0.01
            blurEnabled: root.clockBgBlur
            blur: 0.34
            blurMax: 52
            saturation: 0.80
            brightness: -0.02
            opacity: (root.flipArt && root.hasArt && bgArtB.status === Image.Ready) ? 0.95 : 0.0
            Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
        }

        // Accent bloom rising from the bottom
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.28) }
                GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.46) }
                GradientStop { position: 1.0; color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.20) }
            }
        }
    }

    // Media controls and agent scrolling also keep the panel awake.
    TapHandler {
        acceptedButtons: Qt.AllButtons
        onPressedChanged: if (pressed) root.ctx.poke()
    }

    // Click anywhere: reveal / return from focused countdown / keep alive
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: {
            if (root.countdownFocused) root.ctx.clearFocusedCountdown();
            root.ctx.reveal();
            input.forceActiveFocus();
        }
    }

    // ==========================================================================
    // FLIP CLOCK — authored at 1308x820 (hyprlock geometry) and scaled
    // ==========================================================================
    readonly property real baseScale: root.isLaptopScreen
        ? Math.min(1, (height * 0.86) / 820, (width * 0.92) / 1308)
        : Math.min(1.15, (height * 0.92) / 820, (width * 0.94) / 1308)
    // Retro revealed mini-bar height (the glass clock now lives left-aligned)
    readonly property real miniHeight: 82
    readonly property real miniTop: Math.max(24, height * 0.04)

    Item {
        id: flipClock
        width: 1308
        height: 820
        x: (root.width - width) / 2
        y: root.height / 2 - height / 2 - (lockMedia.hasTrack ? 16 : 8) * root.baseScale
        scale: root.baseScale
        opacity: (root.showControlPanel || root.showFocusedCountdown || (root.ctx.wallpaperMode && !root.showControlPanel)) ? 0.0 : 1.0
        visible: root.isClockRetro && opacity > 0.01
        transformOrigin: Item.Center

        Behavior on y { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutExpo } }
        Behavior on scale { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutExpo } }
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        // Keep each card alive across clock ticks so only changed values flip.
        FlipClockCard {
            id: hourCard
            value: Qt.formatDateTime(root.ctx.now, "h")
            accent: root.accent
            outlined: root.showControlPanel
        }
        FlipClockCard {
            id: minuteCard
            x: 688
            value: Qt.formatDateTime(root.ctx.now, "mm")
            accent: root.accent
            outlined: root.showControlPanel
        }

        // AM / PM
        Text {
            x: 310 - 245 - width / 2
            y: 410 - 360 - height / 2
            text: Qt.formatDateTime(root.ctx.now, "AP")
            color: "#91969e"
            font.family: "Bebas Neue"
            font.pixelSize: 90
            opacity: root.showControlPanel ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 250 } }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                root.ctx.poke();
                if (mouse.button === Qt.RightButton) {
                    root.setLockClockMode("glass");
                    root.clockCustomizing = false;
                    return;
                }
                if (!root.showControlPanel) {
                    root.clockCustomizing = !root.clockCustomizing;
                }
            }
        }
    }

    // Retro Clock switcher pill (appears on click when in Retro clock mode)
    Rectangle {
        visible: opacity > 0.01
        opacity: (root.clockCustomizing && root.isClockRetro && !root.showControlPanel) ? 1.0 : 0.0
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.min(root.height - 90, flipClock.y + flipClock.height * flipClock.scale + 18)
        width: 256
        height: 44
        radius: 22
        z: 35
        color: Qt.rgba(0.14, 0.17, 0.23, 0.78)
        border.color: Qt.rgba(1, 1, 1, 0.28)
        border.width: 1
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 8
            Text {
                Layout.fillWidth: true
                text: "Retro Clock"
                color: "#ffffff"
                font.family: theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
            Rectangle {
                width: 92; height: 26; radius: 13
                color: Qt.rgba(1, 1, 1, 0.88)
                Text { anchors.centerIn: parent; text: "Use Glass"; color: "#0f172a"; font.family: theme.fontFamily; font.pixelSize: 11; font.weight: Font.Bold }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.setLockClockMode("glass");
                        root.clockCustomizing = true;
                    }
                }
            }
            Rectangle {
                width: 26; height: 26; radius: 13
                color: Qt.rgba(1, 1, 1, 0.14)
                Text { anchors.centerIn: parent; text: "✕"; color: "#ffffff"; font.pixelSize: 11; font.weight: Font.Bold }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.clockCustomizing = false
                }
            }
        }
    }

    // ==========================================================================
    // MODERN macOS LIQUID GLASS LOCK CLOCK (Tahoe Bold / Sonoma Light / Tall — click to cycle)
    // ==========================================================================
    Item {
        id: liquidGlassClock
        // Revealed layout (img 1): clock block moves to the LEFT column (~20%
        // of width), vertically centered around the auth zone. Unrevealed it
        // stays dead center.
        x: root.showControlPanel
            ? Math.round(root.width * 0.19 - width / 2)
            : Math.round((parent.width - width) / 2)
        // Revealed: vertically center the WHOLE date+clock group on the same
        // mid-line as the auth column and the widget stack (the date hangs
        // above the digits, so nudge the clock down by half its height).
        y: (root.showControlPanel
            ? Math.round((root.height - height * liquidGlassClock.scale) / 2 + (lockDate.implicitHeight - 2 - height * liquidGlassClock.scale * 0.14) / 2)
            : (root.clockCustomizing ? Math.max(24, root.height * 0.14) : Math.max(24, (root.height - height) / 2))) + (1 - liquidGlassClock.intro) * 36
        width: clockRow.implicitWidth + 32
        height: clockRow.implicitHeight
        z: 25
        transformOrigin: Item.Top
        readonly property real fitScale: Math.min(1.0, (root.width - 80) / Math.max(1, width))
        scale: (root.showControlPanel ? 0.34 : 1.0) * (0.92 + 0.08 * liquidGlassClock.intro) * fitScale
        opacity: ((!root.isClockRetro && !root.showFocusedCountdown && !(root.ctx.wallpaperMode && !root.showControlPanel)) ? 1.0 : 0.0) * liquidGlassClock.intro
        visible: !root.isClockRetro && opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on x { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutExpo } }
        Behavior on y { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutExpo } }
        Behavior on scale { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutExpo } }
        Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

        // What the digit lenses actually refract: the live layer that sits
        // behind the clock in each mode (blurred wallpaper / album art, or
        // the crisp wallpaper while in wallpaperMode with the panel up).
        readonly property var glassLensSource: root.ctx.wallpaperMode ? wallOnly : backdrop

        // Gentle rise-and-settle when the lock engages
        property real intro: 0.0
        Component.onCompleted: introAnim.restart()
        NumberAnimation {
            id: introAnim
            target: liquidGlassClock
            property: "intro"
            from: 0.0
            to: 1.0
            duration: 950
            easing.type: Easing.OutCubic
        }

        // Shared Liquid Glass clock — same component as StandbyClockOverlay,
        // so lock and standby render identical digits on every surface.
        GlassClock {
            id: clockRow
            anchors.centerIn: parent
            now: root.ctx.now
            style: root.glassClockStyle
            lensSource: liquidGlassClock.glassLensSource
            hostWidth: root.width
            hostHeight: root.height
            defaultFont: theme.fontFamily
            isLight: root.isLight
        }

        // Crisp selection frame when customizing clock
        Rectangle {
            visible: root.clockCustomizing && !root.showControlPanel
            anchors.fill: parent
            anchors.margins: -8
            radius: 22
            color: "transparent"
            border.color: Qt.rgba(1, 1, 1, 0.65)
            border.width: 1.5
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                root.ctx.poke();
                if (mouse.button === Qt.RightButton) {
                    root.setLockClockMode("retro");
                    root.clockCustomizing = false;
                    return;
                }
                if (!root.showControlPanel) {
                    root.clockCustomizing = !root.clockCustomizing;
                }
            }
        }
    }

    // iOS-style date ABOVE the clock ("Monday, December 15") — clean thin text,
    // English literals so the lock screen stays English regardless of locale.
    // Glass mode only: the retro mini bar already embeds its own date.
    Text {
        id: lockDate
        x: liquidGlassClock.x + (liquidGlassClock.width - implicitWidth) / 2
        // The digit box includes font ascent padding above the cap-height —
        // drop the date only ~6% of the digit height into that padding so it
        // floats just above the glyph tops, closer to the reference.
        y: liquidGlassClock.y - implicitHeight + 2 + liquidGlassClock.height * liquidGlassClock.scale * 0.06
        z: 25
        readonly property var dayNames: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        readonly property var monthNames: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        text: {
            let d = root.ctx.now;
            return dayNames[d.getDay()] + ", " + monthNames[d.getMonth()] + " " + d.getDate();
        }
        color: Qt.rgba(1, 1, 1, 0.82)
        font.family: theme.fontFamily
        font.pixelSize: 15
        font.weight: Font.Medium
        font.letterSpacing: 0.3
        opacity: liquidGlassClock.opacity
        visible: !root.isClockRetro && opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }

    // ==========================================================================
    // iOS 26 / macOS "FONT & COLOR" CUSTOMIZATION SHEET (on clock click)
    // ==========================================================================
    Rectangle {
        id: fontColorSheet
        visible: opacity > 0.01
        opacity: (root.clockCustomizing && !root.showControlPanel && !root.isClockRetro) ? 1.0 : 0.0
        anchors.horizontalCenter: parent.horizontalCenter
        // Anchor below the clock's SCALED bottom (height alone ignores the
        // transform scale, which pushed the sheet off-screen on the laptop).
        // If it doesn't fit, flip above the clock; last resort clamps on-screen.
        y: {
            const visualBottom = liquidGlassClock.y + liquidGlassClock.height * liquidGlassClock.scale;
            const maxY = root.height - height - 14;
            if (visualBottom + 16 + height <= maxY + 14) return visualBottom + 16;
            const above = liquidGlassClock.y - height - 16;
            if (above >= 14) return above;
            return maxY;
        }
        width: 396
        height: 212
        radius: 24
        z: 35
        color: Qt.rgba(0.14, 0.16, 0.22, 0.72)
        border.color: Qt.rgba(1, 1, 1, 0.26)
        border.width: 1
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent } // absorb clicks inside sheet

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "󰖟"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 16
                    color: Qt.rgba(1, 1, 1, 0.85)
                }
                Text {
                    Layout.fillWidth: true
                    text: "Font & Style"
                    color: "#ffffff"
                    font.family: theme.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.Bold
                }

                // Switch to Retro clock
                Rectangle {
                    width: 58; height: 26; radius: 13
                    color: Qt.rgba(1, 1, 1, 0.14)
                    border.color: Qt.rgba(1, 1, 1, 0.22)
                    border.width: 1
                    Text { anchors.centerIn: parent; text: "Retro"; color: "#fff"; font.family: theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.setLockClockMode("retro");
                            root.clockCustomizing = false;
                        }
                    }
                }

                // Done button
                Rectangle {
                    width: 56; height: 26; radius: 13
                    color: Qt.rgba(1, 1, 1, 0.88)
                    Text { anchors.centerIn: parent; text: "Done"; color: "#0f172a"; font.family: theme.fontFamily; font.pixelSize: 11; font.weight: Font.Bold }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.clockCustomizing = false
                    }
                }
            }

            // "12" preview tiles — 8 columns keeps 24 styles on 3 compact rows
            Grid {
                Layout.fillWidth: true
                columns: 8
                columnSpacing: 8
                rowSpacing: 8
                Repeater {
                    model: [
                        { id: "tahoe",        fontFam: theme.fontFamily,          wt: Font.Black,      it: false, hol: false },
                        { id: "ios_bold",     fontFam: "Adwaita Sans",            wt: Font.Bold,       it: false, hol: false },
                        { id: "rounded",      fontFam: "Nunito",                  wt: Font.Black,      it: false, hol: false },
                        { id: "baloo",        fontFam: "Baloo 2",                 wt: Font.Bold,       it: false, hol: false },
                        { id: "liberation",   fontFam: "Liberation Sans",         wt: Font.Bold,       it: false, hol: false },
                        { id: "noto",         fontFam: "NotoSans Nerd Font",      wt: Font.Bold,       it: false, hol: false },
                        { id: "quicksand",    fontFam: "Quicksand",               wt: Font.Bold,       it: false, hol: false },
                        { id: "syncopate",    fontFam: "Syncopate",               wt: Font.Bold,       it: false, hol: false },
                        { id: "plex",         fontFam: "BlexMono Nerd Font",      wt: Font.DemiBold,   it: false, hol: false },
                        { id: "cascadia",     fontFam: "CaskaydiaCove Nerd Font", wt: Font.DemiBold,   it: false, hol: false },
                        { id: "geist",        fontFam: "GeistMono Nerd Font",     wt: Font.Bold,       it: false, hol: false },
                        { id: "iosevka",      fontFam: "IosevkaTerm Nerd Font",   wt: Font.Bold,       it: false, hol: false },
                        { id: "zed",          fontFam: "ZedMono Nerd Font",       wt: Font.Bold,       it: false, hol: false },
                        { id: "martian",      fontFam: "MartianMono Nerd Font",   wt: Font.Bold,       it: false, hol: false },
                        { id: "ios_thin",     fontFam: "Adwaita Sans",            wt: Font.ExtraLight, it: false, hol: false },
                        { id: "tall",         fontFam: "Bebas Neue",              wt: Font.Normal,     it: false, hol: false },
                        { id: "freesans",     fontFam: "FreeSans",                wt: Font.Bold,       it: false, hol: false },
                        { id: "serif",        fontFam: "FreeSerif",               wt: Font.Bold,       it: false, hol: false },
                        { id: "serif_italic", fontFam: "Liberation Serif",        wt: Font.Bold,       it: true,  hol: false },
                        { id: "serif_light",  fontFam: "Liberation Serif",        wt: Font.Normal,     it: false, hol: false },
                        { id: "outline",      fontFam: theme.fontFamily,          wt: Font.Bold,       it: false, hol: true  },
                        { id: "rails",        fontFam: theme.fontFamily,          wt: Font.Bold,       it: false, hol: true  },
                        { id: "mono",         fontFam: "JetBrainsMono Nerd Font", wt: Font.DemiBold,   it: false, hol: false },
                        { id: "fira",         fontFam: "FiraCode Nerd Font",      wt: Font.ExtraLight, it: false, hol: false }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isSel: root.glassClockStyle === modelData.id
                        width: 38; height: 36; radius: 10
                        color: isSel ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.06)
                        border.color: isSel ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.14)
                        border.width: isSel ? 1.5 : 1

                        Text {
                            anchors.centerIn: parent
                            text: "12"
                            color: modelData.hol ? "transparent" : "#ffffff"
                            style: modelData.hol ? Text.Outline : Text.Normal
                            styleColor: "#ffffff"
                            font.family: modelData.fontFam
                            font.pixelSize: modelData.id === "tall" ? 19 : 15
                            font.weight: modelData.wt
                            font.italic: modelData.it
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.ctx.poke();
                                root.setGlassClockStyle(modelData.id);
                            }
                        }
                    }
                }
            }
        }
    }

    // ==========================================================================
    // REVEALED MINI CLOCK (iOS 6 Retro glossy bar — Retro mode only)
    // ==========================================================================
    Rectangle {
        id: miniClockCard
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.miniTop + (root.showControlPanel ? 0 : -12)
        width: Math.max(240, miniClockCol.implicitWidth + 48)
        height: root.miniHeight
        radius: 14
        clip: true
        opacity: (root.isClockRetro && root.showControlPanel) ? 1.0 : 0.0
        visible: root.isClockRetro && opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutExpo } }

        color: root.isRetro
            ? "transparent"
            : (root.isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.68) : Qt.rgba(0.05, 0.06, 0.09, 0.72))
        border.width: root.isRetro ? 1.5 : 1
        border.color: root.isRetro
            ? (root.isLight ? "#43648f" : "#3b4c63")
            : (root.isLight ? Qt.rgba(1, 1, 1, 0.78) : Qt.rgba(1, 1, 1, 0.20))

        // Retro iOS 6 glossy gradient
        Rectangle {
            visible: root.isRetro
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.isLight ? "#9ebae0" : "#334357" }
                GradientStop { position: 0.49; color: root.isLight ? "#6e93c2" : "#222f40" }
                GradientStop { position: 0.50; color: root.isLight ? "#5b81b3" : "#1a2533" }
                GradientStop { position: 1.0; color: root.isLight ? "#4c70a1" : "#131c27" }
            }
        }

        // Specular top sheen (Glass & Retro)
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: root.isRetro ? parent.height * 0.48 : 1
            color: root.isRetro ? "transparent" : Qt.rgba(1, 1, 1, 0.28)
            gradient: root.isRetro ? miniRetroGloss : null
            Gradient {
                id: miniRetroGloss
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.isLight ? 0.36 : 0.22) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.02) }
            }
        }

        Column {
            id: miniClockCol
            anchors.centerIn: parent
            spacing: 2

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(root.ctx.now, "h:mm AP")
                color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : "#ffffff")
                font.family: theme.fontFamily
                font.pixelSize: 32
                font.weight: Font.Bold
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(root.ctx.now, "dddd, MMMM d")
                color: root.isRetro ? Qt.rgba(1, 1, 1, 0.88) : (root.isLight ? "#475569" : theme.textSub)
                font.family: theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
            }
        }
    }


    // ==========================================================================
    // POWER ACTIONS — Restart & Shutdown (Bottom right segmented obsidian capsule)
    // ==========================================================================
    Process {
        id: powerProc
    }

    Timer {
        id: rebootConfirmTimer
        interval: 3000
        onTriggered: {}
    }

    Timer {
        id: shutdownConfirmTimer
        interval: 3000
        onTriggered: {}
    }

    Rectangle {
        id: powerCapsule
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.bottomMargin: Math.max(18, Math.round(root.height * 0.024))
        anchors.rightMargin: Math.max(20, Math.round(root.width * 0.020))
        height: 38
        width: powerActionsRow.implicitWidth + 12
        radius: root.isRetro ? 9 : 19
        clip: true
        color: root.isRetro ? "transparent" : (root.isLight ? Qt.rgba(0.93, 0.96, 1.0, 0.48) : Qt.rgba(0.05, 0.06, 0.10, 0.50))
        gradient: root.isRetro ? powerTrayGrad : null
        border.width: 1
        border.color: (rebootConfirmTimer.running || shutdownConfirmTimer.running)
            ? Qt.rgba(shutdownConfirmTimer.running ? theme.red.r : theme.peach.r,
                      shutdownConfirmTimer.running ? theme.red.g : theme.peach.g,
                      shutdownConfirmTimer.running ? theme.red.b : theme.peach.b, 0.45)
            : (root.isRetro ? (root.isLight ? "#43648f" : "#475569") : Qt.rgba(255, 255, 255, 0.10))
        z: 30

        // iOS 6 metal tray face (matches the status pill)
        Gradient {
            id: powerTrayGrad
            GradientStop { position: 0.0; color: root.isLight ? "#9ebae0" : "#424c5c" }
            GradientStop { position: 0.49; color: root.isLight ? "#6e93c2" : "#242c38" }
            GradientStop { position: 0.50; color: root.isLight ? "#5b81b3" : "#0e131b" }
            GradientStop { position: 1.0; color: root.isLight ? "#4c70a1" : "#1c232e" }
        }

        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 160 } }

        opacity: root.showControlPanel ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        transform: Translate {
            y: root.showControlPanel ? 0 : 10
            Behavior on y { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutExpo } }
        }

        // Liquid Glass crown sheen
        Rectangle {
            visible: !root.isRetro
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.02) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.05) }
            }
        }

        // Specular top hairline
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.3; color: Qt.rgba(255, 255, 255, 0.30) }
                GradientStop { position: 0.7; color: Qt.rgba(255, 255, 255, 0.30) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Row {
            id: powerActionsRow
            anchors.centerIn: parent
            spacing: 6

            // 1. Restart chip
            Rectangle {
                id: rebootBtn
                height: 26
                width: rebootRow.implicitWidth + 16
                radius: root.isRetro ? 7 : 13
                anchors.verticalCenter: parent.verticalCenter
                color: root.isRetro ? "transparent" : (rebootConfirmTimer.running
                    ? Qt.rgba(theme.peach.r, theme.peach.g, theme.peach.b, 0.20)
                    : (rebootMa.containsMouse ? Qt.rgba(255, 255, 255, 0.09) : Qt.rgba(255, 255, 255, 0.045)))
                gradient: root.isRetro ? rebootChipGrad : null
                border.width: 1
                border.color: root.isRetro
                    ? (rebootConfirmTimer.running ? "#8c2b21" : "#32527e")
                    : (rebootConfirmTimer.running
                        ? Qt.rgba(theme.peach.r, theme.peach.g, theme.peach.b, 0.75)
                        : (rebootMa.containsMouse ? Qt.rgba(255, 255, 255, 0.18) : Qt.rgba(255, 255, 255, 0.07)))

                Gradient {
                    id: rebootChipGrad
                    GradientStop { position: 0.0; color: rebootConfirmTimer.running ? "#ff9c8f" : (rebootMa.containsMouse ? "#9ebae0" : "#84a6d1") }
                    GradientStop { position: 0.49; color: rebootConfirmTimer.running ? "#f17364" : (rebootMa.containsMouse ? "#6e93c2" : "#5b83b6") }
                    GradientStop { position: 0.50; color: rebootConfirmTimer.running ? "#e15343" : (rebootMa.containsMouse ? "#527db0" : "#4870a6") }
                    GradientStop { position: 1.0; color: rebootConfirmTimer.running ? "#c23b2d" : (rebootMa.containsMouse ? "#4a73a8" : "#3f6599") }
                }

                // iOS 6 gloss cap
                Rectangle {
                    visible: root.isRetro
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.margins: 1.2
                    height: parent.height * 0.44
                    radius: Math.max(1.5, parent.radius - 2)
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.42) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                    }
                }

                scale: rebootMa.pressed ? 0.94 : (rebootMa.containsMouse ? 1.02 : 1.0)
                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 120 } }
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                Row {
                    id: rebootRow
                    anchors.centerIn: parent
                    spacing: 6

                    Image {
                        width: 13
                        height: 13
                        anchors.verticalCenter: parent.verticalCenter
                        source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + theme.urlColor(root.isRetro ? "#ffffff" : (rebootConfirmTimer.running ? theme.peach : theme.textSub)) + "' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><polyline points='23 4 23 10 17 10'/><path d='M20.49 15a9 9 0 1 1-2.12-9.36L23 10'/></svg>"
                        fillMode: Image.PreserveAspectFit
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: rebootConfirmTimer.running ? "Confirm?" : "Restart"
                        color: root.isRetro ? "#ffffff" : (rebootConfirmTimer.running ? theme.peach : theme.text)
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }

                MouseArea {
                    id: rebootMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true

                    onClicked: {
                        root.ctx.poke();
                        if (rebootConfirmTimer.running) {
                            powerProc.command = ["systemctl", "reboot"];
                            powerProc.running = true;
                        } else {
                            rebootConfirmTimer.restart();
                            shutdownConfirmTimer.stop();
                        }
                    }
                }
            }

            // 2. Shutdown chip
            Rectangle {
                id: shutdownBtn
                height: 26
                width: shutdownRow.implicitWidth + 16
                radius: root.isRetro ? 7 : 13
                anchors.verticalCenter: parent.verticalCenter
                color: root.isRetro ? "transparent" : (shutdownConfirmTimer.running
                    ? Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.22)
                    : (shutdownMa.containsMouse ? Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.14) : Qt.rgba(255, 255, 255, 0.045)))
                gradient: root.isRetro ? shutdownChipGrad : null
                border.width: 1
                border.color: root.isRetro
                    ? "#8c2b21"
                    : (shutdownConfirmTimer.running
                        ? Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.85)
                        : (shutdownMa.containsMouse ? Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.42) : Qt.rgba(255, 255, 255, 0.07)))

                Gradient {
                    id: shutdownChipGrad
                    GradientStop { position: 0.0; color: (shutdownConfirmTimer.running || shutdownMa.containsMouse) ? "#ff9c8f" : "#f2837a" }
                    GradientStop { position: 0.49; color: (shutdownConfirmTimer.running || shutdownMa.containsMouse) ? "#f17364" : "#db564a" }
                    GradientStop { position: 0.50; color: (shutdownConfirmTimer.running || shutdownMa.containsMouse) ? "#e15343" : "#c94536" }
                    GradientStop { position: 1.0; color: (shutdownConfirmTimer.running || shutdownMa.containsMouse) ? "#c23b2d" : "#a93227" }
                }

                // iOS 6 gloss cap
                Rectangle {
                    visible: root.isRetro
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.margins: 1.2
                    height: parent.height * 0.44
                    radius: Math.max(1.5, parent.radius - 2)
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.42) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                    }
                }

                scale: shutdownMa.pressed ? 0.94 : (shutdownMa.containsMouse ? 1.02 : 1.0)
                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 120 } }
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                Row {
                    id: shutdownRow
                    anchors.centerIn: parent
                    spacing: 6

                    Image {
                        width: 13
                        height: 13
                        anchors.verticalCenter: parent.verticalCenter
                        source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + theme.urlColor(root.isRetro ? "#ffffff" : theme.red) + "' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><path d='M18.36 6.64a9 9 0 1 1-12.73 0'/><line x1='12' y1='2' x2='12' y2='12'/></svg>"
                        fillMode: Image.PreserveAspectFit
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: shutdownConfirmTimer.running ? "Confirm?" : "Shut down"
                        color: root.isRetro ? "#ffffff" : (shutdownConfirmTimer.running ? theme.red : theme.text)
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }

                MouseArea {
                    id: shutdownMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true

                    onClicked: {
                        root.ctx.poke();
                        if (shutdownConfirmTimer.running) {
                            powerProc.command = ["systemctl", "poweroff"];
                            powerProc.running = true;
                        } else {
                            shutdownConfirmTimer.restart();
                            rebootConfirmTimer.stop();
                        }
                    }
                }
            }
        }
    }

    // ==========================================================================
    // IDLE-VIEW TOGGLE (bottom-left) — Clock / Wallpaper-only mode
    // ==========================================================================
    Rectangle {
        id: modeCapsule
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.bottomMargin: Math.max(18, Math.round(root.height * 0.024))
        anchors.leftMargin: Math.max(20, Math.round(root.width * 0.020))
        height: 38
        width: modeRow.implicitWidth + 20
        radius: root.isRetro ? 9 : 19
        clip: true
        color: root.isRetro
            ? "transparent"
            : (modeMa.containsMouse
                ? (root.isLight ? Qt.rgba(0.93, 0.96, 1.0, 0.62) : Qt.rgba(0.07, 0.08, 0.12, 0.62))
                : (root.isLight ? Qt.rgba(0.93, 0.96, 1.0, 0.48) : Qt.rgba(0.05, 0.06, 0.10, 0.50)))
        gradient: root.isRetro ? modeGrad : null
        border.width: 1
        border.color: root.isRetro ? "#32527e" : (modeMa.containsMouse ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.45) : Qt.rgba(255, 255, 255, 0.10))
        z: 30

        Gradient {
            id: modeGrad
            GradientStop { position: 0.0; color: modeMa.containsMouse ? "#9ebae0" : "#84a6d1" }
            GradientStop { position: 0.49; color: modeMa.containsMouse ? "#6e93c2" : "#5b83b6" }
            GradientStop { position: 0.50; color: modeMa.containsMouse ? "#527db0" : "#4870a6" }
            GradientStop { position: 1.0; color: modeMa.containsMouse ? "#4a73a8" : "#3f6599" }
        }

        // iOS 6 gloss cap
        Rectangle {
            visible: root.isRetro
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            anchors.margins: 1.5
            height: parent.height * 0.44
            radius: Math.max(2, parent.radius - 3)
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.42) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
            }
        }

        opacity: root.showControlPanel ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        transform: Translate {
            y: root.showControlPanel ? 0 : 10
            Behavior on y { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutExpo } }
        }

        // Liquid Glass crown sheen
        Rectangle {
            visible: !root.isRetro
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.02) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.05) }
            }
        }

        // Specular top hairline
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.3; color: Qt.rgba(255, 255, 255, 0.30) }
                GradientStop { position: 0.7; color: Qt.rgba(255, 255, 255, 0.30) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Row {
            id: modeRow
            anchors.centerIn: parent

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.ctx.wallpaperMode ? "Clock" : "Wallpaper"
                color: root.isRetro ? "#ffffff" : theme.text
                font.family: theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
        }

        MouseArea {
            id: modeMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            preventStealing: true
            onClicked: {
                root.ctx.setWallpaperMode(!root.ctx.wallpaperMode);
                root.ctx.hide();
            }
        }
    }

    // ==========================================================================
    // MINI MEDIA PILL (idle flip-clock mode) — Dark Obsidian Liquid Glass capsule
    // ==========================================================================
    Rectangle {
        id: miniMediaPill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.max(16, Math.round(root.height * 0.022))
        width: Math.min(360, root.width - 40)
        height: 50
        radius: 25
        color: Qt.rgba(0.04, 0.04, 0.06, 0.88)
        border.width: 1
        border.color: lockMedia.isSpiderVerse
            ? Qt.rgba(255/255, 45/255, 85/255, 0.55)
            : (lockMedia.isDoomsday ? Qt.rgba(16/255, 185/255, 129/255, 0.48) : Qt.rgba(255, 255, 255, 0.10))

        opacity: 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

        // 1. Subtle album artwork background (dimmed / tenue, Android style)
        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: miniMediaPill.width
                    height: miniMediaPill.height
                    radius: miniMediaPill.radius
                }
            }

            Image {
                anchors.fill: parent
                source: root.artUrl
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 360
                sourceSize.height: 120
                asynchronous: true
                visible: root.hasArt && status === Image.Ready
                opacity: 0.12

                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(4, 5, 8, 0.80)
                }
            }

            // Spider-Verse dimensional glitch & comic finish (masked, behind the pill content)
            SpiderVerseGlitchFx {
                anchors.fill: parent
                active: lockMedia.isSpiderVerse && miniMediaPill.visible
                isLive: true
                posterSource: (lockMedia.isMetroSpiderAlbum && root.artUrl !== "") ? root.artUrl : lockMedia.milesSpiderUri
                palette: (root.hasArt && lockMedia.hasDynamicPalette) ? [lockMedia.dynamicAlbumColor, lockMedia.dynamicAlbumColorSecondary, lockMedia.dynamicAlbumColorAccent] : []
                sliceOpacity: 0.50
                frameEnabled: false
                speedLinesEnabled: false
                halftoneOpacity: 0.24
                washOpacity: 0.10
                cornerRadius: miniMediaPill.radius
            }
        }

        // 2. Liquid glass ambient refraction tint (soft subtle accent glow)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.12) }
                GradientStop { position: 0.40; color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.02) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // 3. Top specular hairline (light reflection across curved dark glass edge)
        Rectangle {
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 48
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.25; color: Qt.rgba(255, 255, 255, 0.14) }
                GradientStop { position: 0.75; color: Qt.rgba(255, 255, 255, 0.14) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // 4. Inset Progress Bar (matching top bar MediaWidget, cleanly inset within the pill)
        Item {
            id: miniProgressTrack
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 26
            anchors.rightMargin: 26
            height: 3
            visible: lockMedia.trackLength > 0

            // Unplayed track trough
            Rectangle {
                id: miniProgressTrough
                anchors.fill: parent
                radius: 1.5
                color: Qt.rgba(255, 255, 255, 0.08)
            }

            // Played track fill (matching top bar MediaWidget styling and mediaAccentColor)
            Rectangle {
                id: miniProgressFill
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                radius: 1.5
                width: {
                    if (lockMedia.trackLength <= 0) return 0;
                    let cur = lockMedia.currentPosition;
                    let pct = Math.max(0, Math.min(1.0, cur / lockMedia.trackLength));
                    return Math.round(parent.width * pct);
                }
                color: root.accent

                Behavior on width {
                    NumberAnimation { duration: 500; easing.type: Easing.OutCubic }
                }
            }

            // Click & drag to seek
            MouseArea {
                id: seekMa
                anchors.fill: parent
                anchors.topMargin: -8
                anchors.bottomMargin: -6
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                preventStealing: true

                function handleSeek(mouseX) {
                    let r = Math.max(0, Math.min(1.0, mouseX / miniProgressTrack.width));
                    lockMedia.seekToRatio(r);
                    root.ctx.poke();
                }

                onClicked: mouse => handleSeek(mouse.x)
                onPositionChanged: mouse => {
                    if (pressed) handleSeek(mouse.x);
                }
            }
        }

        Row {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 12
            anchors.verticalCenterOffset: -4
            spacing: 10

            // Circular Album Artwork thumbnail / Platform Icon
            Item {
                id: miniThumbContainer
                width: 30
                height: 30
                anchors.verticalCenter: parent.verticalCenter

                // Perfect circle mask via OpacityMask
                Item {
                    id: miniThumbMasked
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: miniThumbContainer.width
                            height: miniThumbContainer.height
                            radius: miniThumbContainer.width / 2
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(0, 0, 0, 0.40)
                    }

                    Image {
                        id: miniThumb
                        anchors.fill: parent
                        property int artTier: 0
                        property string trackedArtUrl: root.artUrl
                        onTrackedArtUrlChanged: artTier = 0
                        readonly property string tier0Src: root.getResolvedArtUrl(root.artUrl)
                        readonly property string tier1Src: root.getArtFallbackUrl(tier0Src)
                        source: artTier === 0 ? tier0Src : (artTier === 1 && tier1Src !== "" ? tier1Src : root.artUrl)
                        fillMode: lockMedia.isStremio ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                        sourceSize.width: 64
                        sourceSize.height: 64
                        asynchronous: true
                        visible: status === Image.Ready

                        onStatusChanged: {
                            if (status === Image.Error && artTier < 2) {
                                artTier = (artTier === 0 && tier1Src !== "") ? 1 : 2;
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !miniThumb.visible
                        text: "󰝚"
                        font.family: root.iconFont
                        font.pixelSize: 15
                        color: root.accent
                    }
                }

                // Specular circular ring around cover
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.rgba(255, 255, 255, 0.08)
                }
            }

            // Track Title & Artist (Clicking reveals the full unlock panel)
            MouseArea {
                id: miniTrackMa
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height
                width: Math.max(60, miniMediaPill.width - miniThumbContainer.width - miniCtrlRow.width - 48)
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.ctx.reveal();
                    input.forceActiveFocus();
                }

                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        width: parent.width
                        text: lockMedia.trackTitle || "Media playing"
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: Qt.rgba(255, 255, 255, 0.88)
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: lockMedia.trackArtist || (lockMedia.currentPlatform.toUpperCase())
                        font.family: theme.fontFamily
                        font.pixelSize: 10
                        color: Qt.rgba(root.waveColor.r, root.waveColor.g, root.waveColor.b, 0.75)
                        elide: Text.ElideRight
                    }
                }
            }

            // Mini Playback Controls
            Row {
                id: miniCtrlRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                // Previous Track
                Rectangle {
                    width: 26
                    height: 26
                    radius: 13
                    color: miniPrevMa.containsMouse ? Qt.rgba(255, 255, 255, 0.08) : "transparent"
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.centerIn: parent
                        text: "󰒮"
                        font.family: root.iconFont
                        font.pixelSize: 13
                        color: miniPrevMa.containsMouse ? "#ffffff" : Qt.rgba(255, 255, 255, 0.70)
                    }

                    MouseArea {
                        id: miniPrevMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (lockMedia.activePlayer && lockMedia.activePlayer.canGoPrevious)
                                lockMedia.activePlayer.previous();
                            root.ctx.poke();
                        }
                    }
                }

                // Play / Pause Button (Dark liquid glass pill, soft white icon)
                Rectangle {
                    width: 28
                    height: 28
                    radius: 14
                    color: miniPlayMa.containsMouse ? Qt.rgba(255, 255, 255, 0.12) : Qt.rgba(255, 255, 255, 0.05)
                    border.width: 1
                    border.color: miniPlayMa.containsMouse ? root.waveColor : Qt.rgba(255, 255, 255, 0.08)
                    anchors.verticalCenter: parent.verticalCenter
                    scale: miniPlayMa.pressed ? 0.92 : (miniPlayMa.containsMouse ? 1.04 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 120 } }
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: lockMedia.isPlaying ? 0 : 1
                        text: lockMedia.isPlaying ? "󰏤" : "󰐊"
                        font.family: root.iconFont
                        font.pixelSize: 13
                        color: "#ffffff"
                    }

                    MouseArea {
                        id: miniPlayMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (lockMedia.activePlayer)
                                lockMedia.activePlayer.togglePlaying();
                            root.ctx.poke();
                        }
                    }
                }

                // Next Track
                Rectangle {
                    width: 26
                    height: 26
                    radius: 13
                    color: miniNextMa.containsMouse ? Qt.rgba(255, 255, 255, 0.08) : "transparent"
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.centerIn: parent
                        text: "󰒭"
                        font.family: root.iconFont
                        font.pixelSize: 13
                        color: miniNextMa.containsMouse ? "#ffffff" : Qt.rgba(255, 255, 255, 0.70)
                    }

                    MouseArea {
                        id: miniNextMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (lockMedia.activePlayer && lockMedia.activePlayer.canGoNext)
                                lockMedia.activePlayer.next();
                            root.ctx.poke();
                        }
                    }
                }
            }
        }
    }

    // ==========================================================================
    // CONTROL PANEL
    // ==========================================================================
    Column {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        // Centered vertically — the clock now sits to the left, widgets to the right
        y: Math.max(120, Math.round((root.height - implicitHeight) / 2)) + slide
        scale: Math.min(1, (root.width - 40) / Math.max(560, implicitWidth + 470), (root.height - y - 24) / Math.max(1, implicitHeight)) * pop
        transformOrigin: Item.Top
        spacing: 24

        property real slide: root.showControlPanel ? 0 : 40
        // Elastic settle when the panel rises
        property real pop: 1.0
        Behavior on slide { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutExpo } }
        Connections {
            target: root
            function onShowControlPanelChanged() {
                if (root.showControlPanel) { panel.pop = 0.88; popAnim.restart(); }
            }
        }
        NumberAnimation {
            id: popAnim
            target: panel
            property: "pop"
            to: 1.0
            duration: 720
            easing.type: Easing.OutBack
            easing.overshoot: 1.15
        }
        opacity: root.showControlPanel ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

        // ---------------- AUTH ----------------
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12

            // Identity block — user avatar + name above the password field
            // (macOS Sonoma layout). Reads ~/.face; falls back to a monogram.
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 104
                height: 104

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: root.isRetro
                        ? (root.isLight ? "#e8eef6" : "#1b2536")
                        : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.14)
                    border.width: 1
                    border.color: root.isRetro
                        ? (root.isLight ? "#b9c2ce" : "#3b4c63")
                        : Qt.rgba(255, 255, 255, 0.20)
                }

                Item {
                    anchors.fill: parent
                    anchors.margins: 3
                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: 98
                            height: 98
                            radius: 49
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: root.isRetro
                            ? (root.isLight ? "#d7e1ee" : "#141c2a")
                            : Qt.rgba(0, 0, 0, 0.30)
                    }

                    Image {
                        anchors.fill: parent
                        visible: root.hasAvatar
                        source: root.hasAvatar ? "file://" + Quickshell.env("HOME") + "/.face" : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }

                // Monogram fallback — first letter of the username
                Text {
                    anchors.centerIn: parent
                    visible: !root.hasAvatar
                    text: root.userInitial
                    color: root.isRetro ? (root.isLight ? "#4c70a1" : "#8fa1b5") : Qt.rgba(255, 255, 255, 0.88)
                    font.family: theme.fontFamily
                    font.pixelSize: 44
                    font.weight: Font.DemiBold
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.userDisplayName
                color: root.isRetro ? (root.isLight ? "#1e293b" : "#e2e8f0") : Qt.rgba(255, 255, 255, 0.88)
                font.family: theme.fontFamily
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }

            // Password box (Smoked Obsidian Liquid Glass matching desktop top bar)
            Rectangle {
                id: pill
                anchors.horizontalCenter: parent.horizontalCenter
                width: 344
                height: 46
                radius: root.isRetro ? 12 : theme.radius
                clip: true
                color: root.isRetro
                    ? (root.ctx.authFailed ? Qt.rgba(0.28, 0.06, 0.08, 0.94) : (root.isLight ? "#eef4fa" : "#151e2b"))
                    : (root.ctx.authFailed
                        ? Qt.rgba(0.16, 0.05, 0.06, 0.72)
                        : (root.isLight ? Qt.rgba(0.93, 0.96, 1.0, 0.50) : Qt.rgba(0.05, 0.06, 0.10, 0.52)))
                border.width: root.isRetro ? 1.5 : 1
                border.color: root.ctx.authFailed
                    ? Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.85)
                    : (root.isRetro
                        ? (root.isLight ? "#43648f" : "#475569")
                        : ((root.ctx.authBusy || input.text.length > 0) ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.65) : Qt.rgba(255, 255, 255, 0.14)))

                Rectangle {
                    visible: root.isRetro && !root.ctx.authFailed
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: root.isLight ? "#ffffff" : "#253042" }
                        GradientStop { position: 0.48; color: root.isLight ? "#eef4fa" : "#161e2b" }
                        GradientStop { position: 0.50; color: root.isLight ? "#d8e3f0" : "#0b1018" }
                        GradientStop { position: 1.0; color: root.isLight ? "#e6eef7" : "#141c28" }
                    }
                }
                Behavior on color { ColorAnimation { duration: 180 } }
                Behavior on border.color { ColorAnimation { duration: 180 } }

                transform: Translate { id: shakeT; x: 0 }
                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: shakeT; property: "x"; to: -12; duration: 50 }
                    NumberAnimation { target: shakeT; property: "x"; to: 10; duration: 70 }
                    NumberAnimation { target: shakeT; property: "x"; to: -6; duration: 60 }
                    NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 60 }
                }
                Connections {
                    target: root.ctx
                    function onFailCountChanged() { if (root.ctx.failCount > 0) shakeAnim.restart(); }
                    function onPasswordChanged() { if (input.text !== root.ctx.password) input.text = root.ctx.password; }
                }

                // Subtle ambient accent tint inside the capsule
                Rectangle {
                    visible: !root.isRetro
                    anchors.fill: parent
                    radius: parent.radius
                    opacity: (input.text.length > 0 && !root.ctx.authFailed) ? 1.0 : 0.35
                    Behavior on opacity { NumberAnimation { duration: 220 } }
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.12) }
                        GradientStop { position: 0.45; color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.02) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                // Liquid Glass crown sheen
                Rectangle {
                    visible: !root.isRetro
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10) }
                        GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.02) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.05) }
                    }
                }

                // Specular top hairline
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.3; color: Qt.rgba(255, 255, 255, 0.32) }
                        GradientStop { position: 0.7; color: Qt.rgba(255, 255, 255, 0.32) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    onClicked: {
                        root.ctx.poke();
                        input.forceActiveFocus();
                    }
                }

                // Left lock icon chip
                Rectangle {
                    id: lockBadge
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30
                    height: 30
                    radius: theme.radiusSmall
                    color: root.ctx.authFailed
                        ? Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.16)
                        : root.isRetro
                            ? (root.isLight ? "#f8fafc" : "#101824")
                            : (input.text.length > 0 || root.ctx.authBusy)
                                ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.18)
                                : Qt.rgba(255, 255, 255, 0.05)
                    border.width: 1
                    border.color: root.ctx.authFailed
                        ? Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.42)
                        : root.isRetro
                            ? (root.isLight ? "#b9c2ce" : "#243244")
                            : (input.text.length > 0 || root.ctx.authBusy)
                                ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.38)
                                : Qt.rgba(255, 255, 255, 0.08)
                    Behavior on color { ColorAnimation { duration: 180 } }
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    Image {
                        anchors.centerIn: parent
                        width: 15
                        height: 15
                        source: {
                            const col = theme.urlColor(
                                root.ctx.authFailed ? theme.red
                                : root.isRetro ? (root.isLight ? "#4c70a1" : "#8fa1b5")
                                : (input.text.length > 0 || root.ctx.authBusy) ? Qt.lighter(root.accent, 1.25)
                                : theme.textMuted
                            );
                            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><rect x='3' y='11' width='18' height='11' rx='2.5' ry='2.5'/><path d='M7 11V7a5 5 0 0 1 10 0v4'/></svg>";
                        }
                        fillMode: Image.PreserveAspectFit
                    }
                }

                // Center viewport (error status / password dots)
                Item {
                    id: inputCenterViewport
                    anchors.left: lockBadge.right
                    anchors.leftMargin: 10
                    anchors.right: rightControlsRow.left
                    anchors.rightMargin: 10
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    clip: true

                    Text {
                        anchors.centerIn: parent
                        visible: input.text.length === 0 && (root.ctx.authBusy || (root.ctx.authFailed && root.ctx.statusText !== ""))
                        text: root.ctx.authBusy ? "Verifying…" : root.ctx.statusText
                        color: root.ctx.authFailed ? theme.red : theme.textSub
                        font.family: theme.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, parent.width)
                    }

                    // Password dots (pop-in, auto-slides left if very long)
                    Row {
                        id: dotsRow
                        anchors.verticalCenter: parent.verticalCenter
                        x: implicitWidth > parent.width ? (parent.width - implicitWidth) : ((parent.width - implicitWidth) / 2)
                        spacing: 7
                        visible: input.text.length > 0
                        Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                        Repeater {
                            model: input.text.length
                            delegate: Rectangle {
                                width: 7; height: 7; radius: 3.5
                                anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                                color: index === input.text.length - 1 ? (root.isRetro ? (root.isLight ? "#4c70a1" : "#60a5fa") : Qt.lighter(root.accent, 1.35)) : theme.text
                                scale: 0
                                Component.onCompleted: scale = 1
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                Behavior on color { ColorAnimation { duration: 180 } }
                            }
                        }
                    }
                }

                // Right accessories: Caps Lock badge + Submit button
                Row {
                    id: rightControlsRow
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    // Caps Lock indicator badge (iOS ⇪ arrow-from-bar)
                    Rectangle {
                        id: capsBadge
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.ctx.capsLock
                        width: 28
                        height: 28
                        radius: theme.radiusSmall
                        color: root.isRetro
                            ? (root.isLight ? "#ffffff" : "#1e2736")
                            : Qt.rgba(theme.peach.r, theme.peach.g, theme.peach.b, 0.18)
                        border.width: 1
                        border.color: root.isRetro
                            ? (root.isLight ? "#b9c2ce" : "#3b4c63")
                            : Qt.rgba(theme.peach.r, theme.peach.g, theme.peach.b, 0.72)

                        Image {
                            anchors.centerIn: parent
                            width: 14
                            height: 14
                            source: {
                                const col = theme.urlColor(
                                    root.isRetro ? (root.isLight ? "#4c70a1" : "#8fa1b5") : theme.peach
                                );
                                return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><polyline points='6.5 10 12 4.5 17.5 10'/><line x1='12' y1='4.5' x2='12' y2='15'/><line x1='7' y1='19.5' x2='17' y2='19.5'/></svg>";
                            }
                            fillMode: Image.PreserveAspectFit
                        }
                    }

                    // Submit arrow button (appears when password is non-empty)
                    Rectangle {
                        id: submitPill
                        anchors.verticalCenter: parent.verticalCenter
                        width: (input.text.length > 0 && !root.ctx.authBusy) ? 30 : 0
                        height: 30
                        radius: theme.radiusSmall
                        visible: width > 1
                        clip: true
                        color: root.isRetro ? "transparent" : (submitMa.containsMouse
                            ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.90)
                            : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.24))
                        gradient: root.isRetro ? submitGrad : null
                        border.width: 1
                        border.color: root.isRetro
                            ? (root.isLight ? "#32527e" : "#1e3759")
                            : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.65)
                        scale: submitMa.pressed ? 0.90 : 1.0
                        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on scale { NumberAnimation { duration: 100 } }

                        Gradient {
                            id: submitGrad
                            GradientStop { position: 0.0; color: "#84a6d1" }
                            GradientStop { position: 0.49; color: "#5b83b6" }
                            GradientStop { position: 0.50; color: "#4870a6" }
                            GradientStop { position: 1.0; color: "#3f6599" }
                        }

                        // iOS 6 top gloss
                        Rectangle {
                            visible: root.isRetro
                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                            anchors.margins: 1.5
                            height: parent.height * 0.45
                            radius: parent.radius - 2
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.42) }
                                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                            }
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 14
                            height: 14
                            source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%23ffffff' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><line x1='5' y1='12' x2='19' y2='12'/><polyline points='12 5 19 12 12 19'/></svg>"
                            fillMode: Image.PreserveAspectFit
                        }

                        MouseArea {
                            id: submitMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.ctx.poke();
                                root.ctx.submit();
                            }
                        }
                    }
                }
            }
        }
    }

    // ==========================================================================
    // WIDGET STACK (right side) — vertically-cycling deck:
    //   media → AI agents → calendar → reminders
    // Countdown button column sits at its left; click opens the AOD popover.
    // ==========================================================================
    Item {
        id: stackZone
        // Three columns spread wide: clock ~14%, auth center, stack ~86%
        x: Math.round(root.width * 0.86 - width / 2)
        anchors.verticalCenter: panel.verticalCenter
        anchors.verticalCenterOffset: panel.slide
        width: 358
        height: 340
        z: 24
        opacity: root.showControlPanel ? 1 : 0
        visible: opacity > 0.01
        scale: panel.scale
        transformOrigin: Item.Center
        Behavior on opacity { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

        // Pages recompute live — media appears/disappears with playback,
        // agents with active panes; calendar + reminders always present.
        readonly property var pages: {
            let out = [];
            if (root.ctx.closestCountdown !== "") out.push("countdown");
            if (lockMedia.hasTrack) out.push("media");
            if (root.ctx.agents.length > 0) out.push("agents");
            out.push("calendar");
            out.push("reminders");
            return out;
        }
        property int stackIndex: 0
        property int pageDir: 1
        readonly property string currentPage: (pages.length > 0 && stackIndex < pages.length) ? pages[stackIndex] : ""

        onPagesChanged: {
            if (stackIndex > pages.length - 1) stackIndex = Math.max(0, pages.length - 1);
        }

        function cyclePage(dir) {
            if (pages.length < 2 || pageFade.running) return;
            pageDir = dir;
            pageFade.restart();
        }

        NumberAnimation {
            id: pageFade
            target: stackContent
            property: "opacity"
            to: 0
            duration: 110
            onStopped: {
                stackZone.stackIndex = (stackZone.stackIndex + stackZone.pageDir + stackZone.pages.length) % stackZone.pages.length;
                stackContent.y = 46 * stackZone.pageDir;
                pageRise.restart();
            }
        }
        ParallelAnimation {
            id: pageRise
            NumberAnimation { target: stackContent; property: "y"; to: 0; duration: 360; easing.type: Easing.OutCubic }
            NumberAnimation { target: stackContent; property: "opacity"; to: 1; duration: 300; easing.type: Easing.OutCubic }
        }
        Connections {
            target: root
            function onShowControlPanelChanged() {
                if (root.showControlPanel) stackZone.stackIndex = 0;
            }
        }

        // ---- Card viewport ----
        Item {
            id: stackViewport
            x: 0
            width: 330
            height: 330
            // no clip — the countdown card's aura/power effects must bleed
            // past the card edge instead of being sliced flat

            // Cycle on vertical drag / wheel — handled UNDER the cards so card
            // controls stay clickable; wheel falls through where cards don't take it.
            MouseArea {
                id: stackCycleMa
                anchors.fill: parent
                property real startY: 0
                onPressed: (m) => { startY = m.y; root.ctx.poke(); }
                onReleased: (m) => {
                    let dy = m.y - startY;
                    if (dy <= -40) stackZone.cyclePage(1);
                    else if (dy >= 40) stackZone.cyclePage(-1);
                }
                onWheel: (w) => {
                    root.ctx.poke();
                    stackZone.cyclePage(w.angleDelta.y > 0 ? -1 : 1);
                }
            }

            Item {
                id: stackContent
                anchors.fill: parent

                Item {
                    anchors.fill: parent
                    visible: stackZone.currentPage === "media"
                    MediaWidget {
                        id: lockMedia
                        width: 330
                        height: 330
                        anchors.centerIn: parent
                        parentWindow: null
                        embedded: true
                        embeddedActive: root.showControlPanel
                        embeddedRetro: root.isRetro
                        embeddedLight: root.isLight
                    }
                }
                Item {
                    anchors.fill: parent
                    visible: stackZone.currentPage === "agents"
                    LockAgentCard {
                        width: 300
                        height: 330
                        anchors.centerIn: parent
                        agents: root.ctx.agents
                        available: root.ctx.agentsAvailable
                        accent: root.accent
                        isRetro: root.isRetro
                        isLight: root.isLight
                    }
                }
                Item {
                    anchors.fill: parent
                    visible: stackZone.currentPage === "calendar"
                    LockCalendarCard {
                        anchors.centerIn: parent
                        now: root.ctx.now
                        reminders: root.ctx.reminders
                        accent: root.accent
                        active: root.showControlPanel
                        isRetro: root.isRetro
                        isLight: root.isLight
                    }
                }
                Item {
                    anchors.fill: parent
                    visible: stackZone.currentPage === "reminders"
                    LockRemindersCard {
                        width: 300
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        now: root.ctx.now
                        reminders: root.ctx.reminders
                        accent: root.accent
                        active: root.showControlPanel
                        expanded: true
                        isRetro: root.isRetro
                        isLight: root.isLight
                    }
                }
                // Countdown card — click jumps to the fullscreen AOD stage
                Item {
                    anchors.fill: parent
                    visible: stackZone.currentPage === "countdown"

                    Item {
                        width: 280
                        height: 330
                        anchors.centerIn: parent
                        scale: cdCardMa.pressed ? 0.97 : (cdCardMa.containsMouse ? 1.02 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                        Loader {
                            anchors.fill: parent
                            active: root.ctx.closestCountdown === "doomsday"
                            sourceComponent: Component {
                                LockCinematicCountdownCard {
                                    anchors.fill: parent
                                    reminders: root.ctx.reminders
                                    accent: "#10b981"
                                    active: stackZone.currentPage === "countdown"
                                }
                            }
                        }
                        Loader {
                            anchors.fill: parent
                            active: root.ctx.closestCountdown === "nsqk"
                            sourceComponent: Component {
                                LockEventCountdownCard {
                                    anchors.fill: parent
                                    reminders: root.ctx.reminders
                                    accent: root.accent
                                    active: stackZone.currentPage === "countdown"
                                }
                            }
                        }
                        Loader {
                            anchors.fill: parent
                            active: root.ctx.closestCountdown === "spiderverse"
                            sourceComponent: Component {
                                LockSpiderVerseCountdownCard {
                                    anchors.fill: parent
                                    reminders: root.ctx.reminders
                                    accent: "#ff2d55"
                                    active: stackZone.currentPage === "countdown"
                                }
                            }
                        }
                        Loader {
                            anchors.fill: parent
                            active: root.ctx.closestCountdown === "friendly_spidey"
                            sourceComponent: Component {
                                LockFriendlySpideyCountdownCard {
                                    anchors.fill: parent
                                    reminders: root.ctx.reminders
                                    accent: "#3b82f6"
                                    active: stackZone.currentPage === "countdown"
                                }
                            }
                        }
                        Loader {
                            anchors.fill: parent
                            active: root.ctx.closestCountdown === "secretwars"
                            sourceComponent: Component {
                                LockCinematicCountdownCard {
                                    anchors.fill: parent
                                    reminders: root.ctx.reminders
                                    accent: "#ff7a1a"
                                    active: stackZone.currentPage === "countdown"
                                    cardKey: "secretwars"
                                    eventName: "SECRET WARS"
                                    titleFontSource: "file://" + Quickshell.shellPath("assets/fonts/Syncopate-Bold.ttf")
                                    titleColor: "#ffa02e"
                                    digitColor: "#fff0dc"
                                    subtitleColor: "#fff0dc"
                                    glowColor: "#ffffff"
                                    sheenColor: "#ffffff"
                                    speckPalette: ["#020604", "#020604", "#020604", "#0d0d10", "#ffffff", "#ffd28a", "#ffb042"]
                                    speckDarkColors: ["#020604", "#0d0d10", "#04120a"]
                                    plumeStops: ["255, 240, 220", "255, 190, 92", "234, 88, 12", "58, 20, 0"]
                                    speckStrokes: ["255, 176, 66", "255, 210, 138"]
                                    speckStops: ["255, 224, 178", "255, 176, 66", "234, 88, 12"]
                                    moteColors: ["255, 158, 44", "255, 122, 26", "255, 224, 178", "255, 236, 210", "254, 243, 199"]
                                    posterImages: ["file://" + Quickshell.shellPath("assets/secretwars-doom.jpg")]
                                    posterAlignTop: [true]
                                    reminderKeywords: ["secret wars", "secretwars"]
                                    fallbackDate: new Date(2027, 11, 17, 0, 0, 0)
                                }
                            }
                        }
                        Loader {
                            anchors.fill: parent
                            active: root.ctx.closestCountdown === "rivalsdoom"
                            sourceComponent: Component {
                                LockCinematicCountdownCard {
                                    anchors.fill: parent
                                    reminders: root.ctx.reminders
                                    accent: "#10b981"
                                    active: stackZone.currentPage === "countdown"
                                    cardKey: "rivalsdoom"
                                    eventName: "DOOM"
                                    titleItalic: true
                                    titleColor: "#ffffff"
                                    digitColor: "#ffffff"
                                    badgeSource: "file://" + Quickshell.shellPath("assets/rivals-logo.png")
                                    badgeWidth: 50
                                    badgeHeight: 20
                                    fullscreenBadgeWidth: 86
                                    fullscreenBadgeHeight: 34
                                    headerSubtitle: "· SEASON 12"
                                    subtitleFontWeight: Font.Black
                                    subtitleItalic: true
                                    sheenColor: "#3ee6dc"
                                    moteColors: ["52, 211, 153", "16, 185, 129", "167, 243, 208", "220, 252, 231", "62, 230, 220"]
                                    posterImages: [
                                        "file://" + Quickshell.shellPath("assets/rivals-doom.jpg"),
                                        "file://" + Quickshell.shellPath("assets/rivals-doom-emperor.png"),
                                        "file://" + Quickshell.shellPath("assets/rivals-doom-comic.jpg"),
                                        "file://" + Quickshell.shellPath("assets/rivals-doom-reveal.jpg")
                                    ]
                                    posterAlignTop: [false, false, false, false]
                                    reminderKeywords: ["rivals"]
                                    reminderExcludeKeywords: []
                                    requireKeyword: true
                                    fallbackDate: new Date(2027, 0, 8, 6, 0, 0)
                                }
                            }
                        }

                        MouseArea {
                            id: cdCardMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.ctx.poke();
                                root.ctx.focusCountdown(root.ctx.closestCountdown, root.screenName);
                                input.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }

        // ---- Cycle controls (right edge): ▲ dots ▼ ----
        Column {
            x: stackViewport.x + stackViewport.width + 8
            width: 20
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "󰅃"
                font.family: root.iconFont
                font.pixelSize: 12
                color: upMa.containsMouse ? "#ffffff" : Qt.rgba(1, 1, 1, 0.45)
                MouseArea {
                    id: upMa
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.ctx.poke(); stackZone.cyclePage(-1); }
                }
            }
            Repeater {
                model: stackZone.pages
                delegate: Rectangle {
                    required property int index
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 5
                    height: 5
                    radius: 2.5
                    color: index === stackZone.stackIndex ? "#ffffff" : Qt.rgba(1, 1, 1, 0.28)
                    scale: index === stackZone.stackIndex ? 1.35 : 1.0
                    Behavior on color { ColorAnimation { duration: 180 } }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "󰅀"
                font.family: root.iconFont
                font.pixelSize: 12
                color: downMa.containsMouse ? "#ffffff" : Qt.rgba(1, 1, 1, 0.45)
                MouseArea {
                    id: downMa
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.ctx.poke(); stackZone.cyclePage(1); }
                }
            }
        }
    }

    // ==========================================================================
    // FOCUSED COUNTDOWN STAGE (Laptop StandBy view when clicking a countdown)
    // External monitors keep displaying the monumental flip clock.
    // ==========================================================================
    Item {
        id: focusedCountdownStage
        anchors.fill: parent
        z: 25
        opacity: root.showFocusedCountdown ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

        Item {
            id: focusedCardFrame
            anchors.fill: parent

            Loader {
                anchors.fill: parent
                active: root.showFocusedCountdown && root.ctx.focusedCountdown === "doomsday"
                sourceComponent: Component {
                    LockCinematicCountdownCard {
                        anchors.fill: parent
                        fullscreen: true
                        reminders: root.ctx.reminders
                        accent: "#10b981"
                        active: root.showFocusedCountdown
                    }
                }
            }

            Loader {
                anchors.fill: parent
                active: root.showFocusedCountdown && root.ctx.focusedCountdown === "nsqk"
                sourceComponent: Component {
                    LockEventCountdownCard {
                        anchors.fill: parent
                        fullscreen: true
                        reminders: root.ctx.reminders
                        accent: root.accent
                        active: root.showFocusedCountdown
                    }
                }
            }

            Loader {
                anchors.fill: parent
                active: root.showFocusedCountdown && root.ctx.focusedCountdown === "spiderverse"
                sourceComponent: Component {
                    LockSpiderVerseCountdownCard {
                        anchors.fill: parent
                        fullscreen: true
                        reminders: root.ctx.reminders
                        accent: "#ff2d55"
                        active: root.showFocusedCountdown
                    }
                }
            }

            Loader {
                anchors.fill: parent
                active: root.showFocusedCountdown && root.ctx.focusedCountdown === "friendly_spidey"
                sourceComponent: Component {
                    LockFriendlySpideyCountdownCard {
                        anchors.fill: parent
                        fullscreen: true
                        reminders: root.ctx.reminders
                        accent: "#3b82f6"
                        active: root.showFocusedCountdown
                    }
                }
            }
            Loader {
                anchors.fill: parent
                active: root.showFocusedCountdown && root.ctx.focusedCountdown === "secretwars"
                sourceComponent: Component {
                    LockCinematicCountdownCard {
                        anchors.fill: parent
                        fullscreen: true
                        reminders: root.ctx.reminders
                        accent: "#ff7a1a"
                        active: root.showFocusedCountdown
                        cardKey: "secretwars"
                        eventName: "SECRET WARS"
                        titleFontSource: "file://" + Quickshell.shellPath("assets/fonts/Syncopate-Bold.ttf")
                        titleColor: "#ffa02e"
                        digitColor: "#fff0dc"
                        subtitleColor: "#fff0dc"
                        glowColor: "#ffffff"
                        sheenColor: "#ffffff"
                        speckPalette: ["#020604", "#020604", "#020604", "#0d0d10", "#ffffff", "#ffd28a", "#ffb042"]
                        speckDarkColors: ["#020604", "#0d0d10", "#04120a"]
                        plumeStops: ["255, 240, 220", "255, 190, 92", "234, 88, 12", "58, 20, 0"]
                        speckStrokes: ["255, 176, 66", "255, 210, 138"]
                        speckStops: ["255, 224, 178", "255, 176, 66", "234, 88, 12"]
                        moteColors: ["255, 158, 44", "255, 122, 26", "255, 224, 178", "255, 236, 210", "254, 243, 199"]
                        posterImages: ["file://" + Quickshell.shellPath("assets/secretwars-doom.jpg")]
                        posterAlignTop: [true]
                        reminderKeywords: ["secret wars", "secretwars"]
                        fallbackDate: new Date(2027, 11, 17, 0, 0, 0)
                    }
                }
            }

            Loader {
                anchors.fill: parent
                active: root.showFocusedCountdown && root.ctx.focusedCountdown === "rivalsdoom"
                sourceComponent: Component {
                    LockCinematicCountdownCard {
                        anchors.fill: parent
                        fullscreen: true
                        reminders: root.ctx.reminders
                        accent: "#10b981"
                        active: root.showFocusedCountdown
                        cardKey: "rivalsdoom"
                        eventName: "DOOM"
                        titleItalic: true
                        titleColor: "#ffffff"
                        digitColor: "#ffffff"
                        badgeSource: "file://" + Quickshell.shellPath("assets/rivals-logo.png")
                        badgeWidth: 50
                        badgeHeight: 20
                        fullscreenBadgeWidth: 86
                        fullscreenBadgeHeight: 34
                        headerSubtitle: "· SEASON 12"
                        subtitleFontWeight: Font.Black
                        subtitleItalic: true
                        sheenColor: "#3ee6dc"
                        moteColors: ["52, 211, 153", "16, 185, 129", "167, 243, 208", "220, 252, 231", "62, 230, 220"]
                        posterImages: [
                            "file://" + Quickshell.shellPath("assets/rivals-doom.jpg"),
                            "file://" + Quickshell.shellPath("assets/rivals-doom-emperor.png"),
                            "file://" + Quickshell.shellPath("assets/rivals-doom-comic.jpg"),
                            "file://" + Quickshell.shellPath("assets/rivals-doom-reveal.jpg")
                        ]
                        posterAlignTop: [false, false, false, false]
                        reminderKeywords: ["rivals"]
                        reminderExcludeKeywords: []
                        requireKeyword: true
                        fallbackDate: new Date(2027, 0, 8, 6, 0, 0)
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.ctx.clearFocusedCountdown();
                    input.forceActiveFocus();
                }
            }
        }
    }

    // Keep keyboard input outside the panel, which is hidden in clock mode.
    TextInput {
        id: input
        width: 1
        height: 1
        opacity: 0
        focus: true
        echoMode: TextInput.Password
        readOnly: root.ctx.authBusy
        cursorVisible: false
        onTextChanged: {
            if (text.indexOf(" ") !== -1) {
                text = text.replace(/ /g, "");
                return;
            }
            if (text.length > 0 && root.ctx.focusedCountdown !== "") root.ctx.clearFocusedCountdown();
            if (text.length > 0) root.ctx.resetQuickUnlock();
            if (root.ctx.password !== text) root.ctx.password = text;
            if (text.length > 0) {
                root.ctx.authFailed = false;
                root.ctx.statusText = "";
            }
        }
        onAccepted: {
            if (!root.ctx.revealed) root.ctx.reveal();
            else root.ctx.submit();
        }
        Keys.onPressed: event => {
            if (event.isAutoRepeat) return;

            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (root.ctx.tryQuickUnlock()) {
                    event.accepted = true;
                    return;
                }
                if (!root.ctx.revealed) {
                    root.ctx.reveal();
                    event.accepted = true;
                    return;
                }
                if (root.ctx.password.length === 0) {
                    event.accepted = true;
                    return;
                }
            } else {
                root.ctx.resetQuickUnlock();
            }

            if (event.key === Qt.Key_CapsLock) {
                root.ctx.toggleCapsLockTentative();
                root.ctx.poke();
                return;
            }
            if (event.key === Qt.Key_Escape) {
                if (root.ctx.focusedCountdown !== "") root.ctx.clearFocusedCountdown();
                else root.ctx.hide();
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Space) {
                if (!root.ctx.revealed) root.ctx.reveal();
                root.ctx.poke();
                event.accepted = true;
                return;
            }
            // Bare modifiers (e.g. releasing Super from Super+L) must not reveal
            const mods = [Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_Meta, Qt.Key_Shift, Qt.Key_Control,
                          Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_CapsLock, Qt.Key_NumLock, Qt.Key_unknown];
            if (mods.indexOf(event.key) !== -1) return;
            if (!root.ctx.revealed) root.ctx.reveal();
            root.ctx.poke();
        }
    }

    function fmtTime(us) {
        // MPRIS position/length are in seconds (Quickshell converts)
        let s = Math.max(0, Math.floor(us));
        let m = Math.floor(s / 60);
        let r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    Timer {
        id: focusEnsureTimer
        interval: 80
        repeat: false
        onTriggered: if (root.ctx.locked && root.isLaptopScreen) input.forceActiveFocus()
    }

    Connections {
        target: root.ctx
        function onLockedChanged() {
            if (root.ctx.locked) {
                if (root.isLaptopScreen) {
                    input.forceActiveFocus();
                    focusEnsureTimer.restart();
                }
            } else {
                focusEnsureTimer.stop();
                input.focus = false;
            }
        }
    }

    onVisibleChanged: {
        if (visible && root.ctx.locked && root.isLaptopScreen) {
            input.forceActiveFocus();
            focusEnsureTimer.restart();
        }
    }

    Component.onCompleted: {
        if (root.isLaptopScreen) {
            input.forceActiveFocus();
            focusEnsureTimer.restart();
        }
    }
}
