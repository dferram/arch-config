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
            const validStyles = ["tahoe", "ios_bold", "ios_thin", "tall", "freesans", "serif", "serif_italic", "serif_light", "outline", "rails", "mono", "fira"];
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

    readonly property string iconFont: "GeistMono Nerd Font Propo"
    readonly property color glass: "#d90f0f14"
    readonly property color glassHover: "#e61a1a21"
    readonly property bool revealed: ctx.revealed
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
    readonly property string artUrl: lockMedia.hasTrack ? lockMedia.artUrl : ""
    readonly property bool hasArt: artUrl !== ""

    function getResolvedArtUrl(url) {
        if (!url) return "";
        if (url.startsWith("https://i.scdn.co/image/")) {
            let id = url.substring(url.lastIndexOf("/") + 1).split("?")[0];
            if (id) return "file:///home/ferram/.cache/spotify-covers/" + id + ".jpg";
        }
        return url;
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
    Image {
        id: wallOnly
        anchors.fill: parent
        source: root.ctx.wallpaperUrl
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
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
        Image {
            id: wallImg
            anchors.fill: parent
            source: root.ctx.wallpaperUrl
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 512
            sourceSize.height: 512
            asynchronous: true
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: wallImg
            visible: opacity > 0.01
            blurEnabled: true
            blur: 0.72
            blurMax: 48
            saturation: 0.35
            brightness: 0.0
            opacity: (!root.hasArt && wallImg.status === Image.Ready) ? 0.92 : 0.0
            Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }
        }

        // Blurred album art A (crossfade layer)
        Image {
            id: bgArtA
            anchors.fill: parent
            property bool useFallbackArt: false
            property string trackedArtUrl: root.artUrl
            onTrackedArtUrlChanged: useFallbackArt = false
            source: !root.flipArt ? (useFallbackArt ? root.artUrl : root.getResolvedArtUrl(root.artUrl)) : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 640
            sourceSize.height: 640
            asynchronous: true
            visible: false

            onStatusChanged: {
                if (status === Image.Error && !useFallbackArt && source.toString().indexOf(".cache/spotify-covers") !== -1) {
                    useFallbackArt = true;
                }
            }
        }
        MultiEffect {
            anchors.fill: parent
            source: bgArtA
            visible: opacity > 0.01
            blurEnabled: true
            blur: 1.0
            blurMax: 64
            saturation: 0.40
            brightness: -0.10
            opacity: (!root.flipArt && root.hasArt && bgArtA.status === Image.Ready) ? 0.65 : 0.0
            Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
        }

        // Blurred album art B (crossfade layer)
        Image {
            id: bgArtB
            anchors.fill: parent
            property bool useFallbackArt: false
            property string trackedArtUrl: root.artUrl
            onTrackedArtUrlChanged: useFallbackArt = false
            source: root.flipArt ? (useFallbackArt ? root.artUrl : root.getResolvedArtUrl(root.artUrl)) : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 640
            sourceSize.height: 640
            asynchronous: true
            visible: false

            onStatusChanged: {
                if (status === Image.Error && !useFallbackArt && source.toString().indexOf(".cache/spotify-covers") !== -1) {
                    useFallbackArt = true;
                }
            }
        }
        MultiEffect {
            anchors.fill: parent
            source: bgArtB
            visible: opacity > 0.01
            blurEnabled: true
            blur: 1.0
            blurMax: 64
            saturation: 0.40
            brightness: -0.10
            opacity: (root.flipArt && root.hasArt && bgArtB.status === Image.Ready) ? 0.65 : 0.0
            Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
        }

        // Accent bloom rising from the bottom
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.45) }
                GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.70) }
                GradientStop { position: 1.0; color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.22) }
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
    readonly property real miniHeight: 82
    readonly property real miniScale: miniHeight / 820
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
        anchors.horizontalCenter: parent.horizontalCenter
        y: (root.showControlPanel
            ? root.miniTop
            : (root.clockCustomizing ? Math.max(24, root.height * 0.14) : Math.max(24, (root.height - height) / 2))) + (1 - liquidGlassClock.intro) * 36
        width: digitRow.implicitWidth + 32
        height: digitRow.implicitHeight
        z: 25
        transformOrigin: Item.Top
        scale: (root.showControlPanel ? Math.min(0.36, root.miniHeight / Math.max(1, height)) : 1.0) * (0.92 + 0.08 * liquidGlassClock.intro)
        opacity: ((!root.isClockRetro && !root.showFocusedCountdown && !(root.ctx.wallpaperMode && !root.showControlPanel)) ? 1.0 : 0.0) * liquidGlassClock.intro
        visible: !root.isClockRetro && opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutExpo } }
        Behavior on scale { NumberAnimation { duration: root.revealDuration; easing.type: Easing.OutExpo } }
        Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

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

        readonly property int timePx: {
            let base = root.isLaptopScreen
                ? Math.round(Math.min(root.width * 0.34, root.height * 0.42))
                : Math.round(Math.min(root.width * 0.40, root.height * 0.50));
            return root.glassClockStyle === "tall" ? Math.round(base * 1.16) : base;
        }
        readonly property string timeFont: {
            switch (root.glassClockStyle) {
                case "ios_bold":
                case "ios_thin":     return "Adwaita Sans";
                case "tall":         return "Bebas Neue";
                case "freesans":     return "FreeSans";
                case "serif":        return "FreeSerif";
                case "serif_italic":
                case "serif_light":  return "Liberation Serif";
                case "mono":         return "JetBrainsMono Nerd Font";
                case "fira":         return "FiraCode Nerd Font";
                default:             return theme.fontFamily;
            }
        }
        readonly property int timeWeight: {
            switch (root.glassClockStyle) {
                case "tahoe":        return Font.Black;
                case "ios_bold":
                case "freesans":
                case "serif":
                case "serif_italic":
                case "rails":
                case "outline":      return Font.Bold;
                case "mono":         return Font.DemiBold;
                case "tall":
                case "serif_light":  return Font.Normal;
                case "ios_thin":
                case "fira":         return Font.ExtraLight;
                default:             return Font.Bold;
            }
        }
        readonly property bool timeItalic: root.glassClockStyle === "serif_italic"
        readonly property bool isHollow: root.glassClockStyle === "outline" || root.glassClockStyle === "rails"
        readonly property bool isRails: root.glassClockStyle === "rails"
        readonly property bool isPrism: false
        readonly property real timeSpacing: {
            switch (root.glassClockStyle) {
                case "tahoe":        return -3;
                case "ios_bold":     return -2;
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

        // WWDC25 Liquid Glass lens numerals — every digit is its own glass lens that
        // truly refracts whatever sits behind it (blurred wallpaper / album art),
        // specular rims + soft depth shadow, per-digit roll on each tick
        Item {
            id: glassTimeStage
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: digitRow.implicitWidth
            height: digitRow.implicitHeight
            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

            property string timeStr: Qt.formatDateTime(root.ctx.now, "h:mm")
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
                spacing: Math.round(liquidGlassClock.timeSpacing * 1.4)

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
                    model: charModel

                    delegate: Item {
                        id: digit
                        width: digitMask.implicitWidth
                        height: digitMask.implicitHeight
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        readonly property string targetCh: model.ch
                        property string shownCh: model.ch
                        property real rollY: 0.0

                        // Screen-space region behind this digit — sampled slightly
                        // inset so the glass reads as a mild magnifying lens
                        readonly property rect lensRect: {
                            const w = width * 0.94, h = height * 0.94;
                            const rx = liquidGlassClock.x + glassTimeStage.x + digitRow.x + digit.x;
                            const ry = liquidGlassClock.y + glassTimeStage.y + digitRow.y + digit.y;
                            return Qt.rect(rx + (width - w) / 2, ry + (height - h) / 2, w, h);
                        }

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
                                blur: 0.55
                                blurMax: 36
                                colorization: 1.0
                                colorizationColor: "black"
                                opacity: 0.48
                                transform: Translate { x: 1.5; y: 4.5 }
                            }

                            // Subtle prism chromatic glow ONLY when Prism style is active (no harsh Text.Outline)
                            Text {
                                visible: liquidGlassClock.isPrism
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: -1.8
                                anchors.verticalCenterOffset: -1.4
                                text: digit.shownCh
                                color: Qt.rgba(0.40, 0.91, 0.98, 0.35)
                                font.family: liquidGlassClock.timeFont
                                font.pixelSize: liquidGlassClock.timePx
                                font.weight: liquidGlassClock.timeWeight
                                font.italic: liquidGlassClock.timeItalic
                            }
                            Text {
                                visible: liquidGlassClock.isPrism
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: 1.8
                                anchors.verticalCenterOffset: 1.4
                                text: digit.shownCh
                                color: Qt.rgba(0.91, 0.47, 0.98, 0.30)
                                font.family: liquidGlassClock.timeFont
                                font.pixelSize: liquidGlassClock.timePx
                                font.weight: liquidGlassClock.timeWeight
                                font.italic: liquidGlassClock.timeItalic
                            }

                            // Hollow glass styles (Outline & Double-Rail) using native Text.Outline
                            Text {
                                visible: liquidGlassClock.isRails
                                anchors.centerIn: parent
                                scale: 1.03
                                text: digit.shownCh
                                color: "transparent"
                                style: Text.Outline
                                styleColor: Qt.rgba(1, 1, 1, 0.36)
                                font.family: liquidGlassClock.timeFont
                                font.pixelSize: liquidGlassClock.timePx
                                font.weight: liquidGlassClock.timeWeight
                                font.italic: liquidGlassClock.timeItalic
                            }

                            Text {
                                visible: liquidGlassClock.isHollow
                                anchors.centerIn: parent
                                text: digit.shownCh
                                color: Qt.rgba(1, 1, 1, 0.06)
                                style: Text.Outline
                                styleColor: Qt.rgba(1, 1, 1, root.isLight ? 0.92 : 0.85)
                                font.family: liquidGlassClock.timeFont
                                font.pixelSize: liquidGlassClock.timePx
                                font.weight: liquidGlassClock.timeWeight
                                font.italic: liquidGlassClock.timeItalic
                            }

                            // Direct Text mask (always renders reliably in OpacityMask & MultiEffect)
                            Text {
                                id: digitMask
                                anchors.centerIn: parent
                                text: digit.shownCh
                                color: "#ffffff"
                                font.family: liquidGlassClock.timeFont
                                font.pixelSize: liquidGlassClock.timePx
                                font.weight: liquidGlassClock.timeWeight
                                font.italic: liquidGlassClock.timeItalic
                                visible: false
                            }

                            // Pure neutral semitransparent Liquid Glass (no yellow/accent tint, no opaque white)
                            Rectangle {
                                id: glassFill
                                anchors.fill: parent
                                visible: false
                                color: "transparent"

                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.40) }
                                        GradientStop { position: 0.48; color: Qt.rgba(1.0, 1.0, 1.0, 0.18) }
                                        GradientStop { position: 1.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.28) }
                                    }
                                }
                            }

                            OpacityMask {
                                anchors.fill: parent
                                source: glassFill
                                maskSource: digitMask
                                opacity: liquidGlassClock.isHollow ? 0.0 : 1.0
                                visible: opacity > 0.01
                                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }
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

    // ==========================================================================
    // iOS 26 / macOS "FONT & COLOR" CUSTOMIZATION SHEET (on clock click)
    // ==========================================================================
    Rectangle {
        id: fontColorSheet
        visible: opacity > 0.01
        opacity: (root.clockCustomizing && !root.showControlPanel && !root.isClockRetro) ? 1.0 : 0.0
        anchors.horizontalCenter: parent.horizontalCenter
        y: liquidGlassClock.y + liquidGlassClock.height + 24
        width: 396
        height: 190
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

            // 12 distinct "12" preview tiles (2 rows x 6)
            Grid {
                Layout.fillWidth: true
                columns: 6
                columnSpacing: 10
                rowSpacing: 10
                Repeater {
                    model: [
                        { id: "tahoe",        fontFam: theme.fontFamily,          wt: Font.Black,      it: false, hol: false },
                        { id: "ios_bold",     fontFam: "Adwaita Sans",            wt: Font.Bold,       it: false, hol: false },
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
                        width: 52; height: 48; radius: 12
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
                            font.pixelSize: modelData.id === "tall" ? 26 : 21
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
                        property bool useFallbackArt: false
                        property string trackedArtUrl: root.artUrl
                        onTrackedArtUrlChanged: useFallbackArt = false
                        source: useFallbackArt ? root.artUrl : root.getResolvedArtUrl(root.artUrl)
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 64
                        sourceSize.height: 64
                        asynchronous: true
                        visible: status === Image.Ready

                        onStatusChanged: {
                            if (status === Image.Error && !useFallbackArt && source.toString().indexOf(".cache/spotify-covers") !== -1) {
                                useFallbackArt = true;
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
        y: root.miniTop + root.miniHeight + 24 + slide
        scale: Math.min(1, (root.width - 40) / Math.max(646, cardsRow.implicitWidth), (root.height - y - 24) / Math.max(1, implicitHeight)) * pop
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

        // The bar's media card (only when playing), calendar, and countdown cards
        Row {
            id: cardsRow
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 16
            readonly property real rowH: Math.max(330, lockMedia.hasTrack ? lockMedia.implicitHeight : 0)

            Item {
                width: 350
                height: parent.rowH
                visible: lockMedia.hasTrack
                MediaWidget {
                    id: lockMedia
                    anchors.fill: parent
                    parentWindow: null
                    embedded: true
                    embeddedActive: root.showControlPanel
                    embeddedRetro: root.isRetro
                    embeddedLight: root.isLight
                }
            }

            LockCalendarCard {
                id: lockCalendar
                width: 280
                height: parent.rowH
                now: root.ctx.now
                reminders: root.ctx.reminders
                accent: root.accent
                active: root.showControlPanel
                isRetro: root.isRetro
                isLight: root.isLight
            }

            Item {
                width: 280
                height: parent.rowH
                visible: root.ctx.closestCountdown === "doomsday"
                scale: doomsdayClickMa.pressed ? 0.97 : (doomsdayClickMa.containsMouse ? 1.02 : 1.0)
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                LockDoomsdayCountdownCard {
                    id: doomsdayCountdown
                    anchors.fill: parent
                    reminders: root.ctx.reminders
                    accent: "#10b981"
                    active: root.showControlPanel
                }

                MouseArea {
                    id: doomsdayClickMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.ctx.focusCountdown("doomsday", root.screenName);
                        input.forceActiveFocus();
                    }
                }
            }

            Item {
                width: 310
                height: parent.rowH
                visible: root.ctx.closestCountdown === "nsqk"
                scale: eventClickMa.pressed ? 0.97 : (eventClickMa.containsMouse ? 1.02 : 1.0)
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                LockEventCountdownCard {
                    id: eventCountdown
                    anchors.fill: parent
                    reminders: root.ctx.reminders
                    accent: root.accent
                    active: root.showControlPanel
                }

                MouseArea {
                    id: eventClickMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.ctx.focusCountdown("nsqk", root.screenName);
                        input.forceActiveFocus();
                    }
                }
            }

            Item {
                width: 280
                height: parent.rowH
                visible: root.ctx.closestCountdown === "spiderverse"
                scale: spiderVerseClickMa.pressed ? 0.97 : (spiderVerseClickMa.containsMouse ? 1.02 : 1.0)
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                LockSpiderVerseCountdownCard {
                    anchors.fill: parent
                    reminders: root.ctx.reminders
                    accent: "#ff2d55"
                    active: root.showControlPanel
                }

                MouseArea {
                    id: spiderVerseClickMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.ctx.focusCountdown("spiderverse", root.screenName);
                        input.forceActiveFocus();
                    }
                }
            }

            Item {
                width: 280
                height: parent.rowH
                visible: root.ctx.closestCountdown === "friendly_spidey"
                scale: friendlySpideyClickMa.pressed ? 0.97 : (friendlySpideyClickMa.containsMouse ? 1.02 : 1.0)
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                LockFriendlySpideyCountdownCard {
                    anchors.fill: parent
                    reminders: root.ctx.reminders
                    accent: "#3b82f6"
                    active: root.showControlPanel
                }

                MouseArea {
                    id: friendlySpideyClickMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.ctx.focusCountdown("friendly_spidey", root.screenName);
                        input.forceActiveFocus();
                    }
                }
            }
        }

        LockRemindersCard {
            anchors.horizontalCenter: parent.horizontalCenter
            width: cardsRow.implicitWidth
            now: root.ctx.now
            reminders: root.ctx.reminders
            accent: root.accent
            active: root.showControlPanel
            isRetro: root.isRetro
            isLight: root.isLight
        }


        // ---------------- AUTH ----------------
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12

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
                    LockDoomsdayCountdownCard {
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

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.ctx.clearFocusedCountdown();
                    input.forceActiveFocus();
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 20
            z: 30
            text: "Click or Esc to return  ·  Type to unlock"
            color: theme.textDim
            opacity: 0.60
            font.family: theme.fontFamily
            font.pixelSize: 12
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
