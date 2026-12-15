import QtQuick
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"

// ==============================================================================
// STANDBY CLOCK OVERLAY — Laptop screen (eDP-*) ambient lock-style clock
// Lets media keep playing on an external monitor; wakes on mouse/click/key.
// ==============================================================================
PanelWindow {
    id: win

    property bool active: false
    property string widgetTheme: "glass"
    signal dismissed()

    Theme { id: theme; isLight: false }

    readonly property var laptopScreen: {
        let screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) {
            if (screens[i] && screens[i].name && screens[i].name.indexOf("eDP") !== -1)
                return screens[i];
        }
        return screens.length > 0 ? screens[0] : null;
    }

    screen: laptopScreen
    visible: active || fadeItem.opacity > 0.01
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:standbyClock"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    property string lockClockMode: "auto"
    property string glassClockStyle: "tahoe"
    property bool clockBgBlur: true
    property string wallpaperUrl: wallSource.wallpaperUrl
    property date now: new Date()
    property bool armed: false
    property real intro: 0.0

    readonly property bool isRetro: widgetTheme === "retro"
    readonly property bool isClockRetro: lockClockMode === "retro" ? true : (lockClockMode === "glass" ? false : isRetro)

    onActiveChanged: {
        if (active) {
            now = new Date();
            armed = false;
            intro = 0.0;
            introAnim.restart();
            armTimer.restart();
        } else {
            armed = false;
            armTimer.stop();
        }
    }

    NumberAnimation {
        id: introAnim
        target: win
        property: "intro"
        from: 0.0
        to: 1.0
        duration: 850
        easing.type: Easing.OutCubic
    }

    Timer {
        id: armTimer
        interval: 350
        onTriggered: win.armed = true
    }

    Timer {
        interval: 1000
        running: win.visible
        repeat: true
        onTriggered: win.now = new Date()
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/quickshell-lock-clock-mode"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let v = text().trim();
            if (v === "auto" || v === "glass" || v === "retro") win.lockClockMode = v;
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/quickshell-lock-clock-style"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let v = text().trim();
            const validStyles = ["tahoe", "ios_bold", "rounded", "baloo", "liberation", "noto", "quicksand", "syncopate", "plex", "cascadia", "geist", "iosevka", "zed", "martian", "ios_thin", "tall", "freesans", "serif", "serif_italic", "serif_light", "outline", "rails", "mono", "fira"];
            if (validStyles.indexOf(v) !== -1) win.glassClockStyle = v;
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/quickshell-lock-clock-blur"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let v = text().trim();
            if (v === "on" || v === "off") win.clockBgBlur = (v === "on");
        }
    }

    WallpaperSource { id: wallSource }

    // Hidden data provider — shares MediaWidget's player detection + hi-res
    // art search (chromium /tmp thumbs -> yt-dlp ytsearch -> ytimg maxres).
    MediaWidget {
        id: standbyMedia
        embedded: true
        visible: false
        width: 0
        height: 0
    }

    Item {
        id: fadeItem
        anchors.fill: parent
        opacity: win.active ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            color: "black"
        }

        // Blurred wallpaper background matching LockSurface
        CrossfadeImage {
            id: wallImg
            anchors.fill: parent
            source: win.wallpaperUrl
            fillMode: Image.PreserveAspectCrop
            sourceSize: win.clockBgBlur ? Qt.size(512, 512) : Qt.size(2560, 2560)
            visible: false
        }
        MultiEffect {
            id: wallBlur
            anchors.fill: parent
            source: wallImg
            visible: !win.isClockRetro && wallImg.status === Image.Ready
            blurEnabled: win.clockBgBlur
            blur: 0.82
            blurMax: 56
            saturation: 0.30
            brightness: -0.14
            opacity: 0.94
        }

        // Blurred album art layer over the wallpaper — same treatment as the
        // lock backdrop so the display clock shows what's playing.
        CrossfadeImage {
            id: artImg
            anchors.fill: parent
            source: standbyMedia.hasTrack ? standbyMedia.getResolvedArtUrl(standbyMedia.artUrl) : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: win.clockBgBlur ? Qt.size(640, 640) : Qt.size(1280, 1280)
            fadeDuration: 800
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: artImg
            visible: opacity > 0.01
            blurEnabled: win.clockBgBlur
            blur: 0.34
            blurMax: 52
            saturation: 0.80
            brightness: -0.02
            opacity: (!win.isClockRetro && standbyMedia.hasTrack && artImg.status === Image.Ready) ? 0.95 : 0.0
            Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }
        }

        Rectangle {
            visible: !win.isClockRetro
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.22)
        }

        // ---------------- Retro Flip Clock ----------------
        Item {
            id: flipClock
            visible: win.isClockRetro
            width: 1308
            height: 820
            x: (fadeItem.width - width) / 2
            y: (fadeItem.height - height) / 2 + (1.0 - win.intro) * 32
            scale: Math.min(fadeItem.width / 1500, fadeItem.height / 940) * 0.85 * (0.92 + 0.08 * win.intro)
            opacity: win.intro
            transformOrigin: Item.Center

            FlipClockCard {
                value: Qt.formatDateTime(win.now, "h")
                accent: theme.blue
                outlined: false
            }
            FlipClockCard {
                x: 688
                value: Qt.formatDateTime(win.now, "mm")
                accent: theme.blue
                outlined: false
            }
            Text {
                x: 310 - 245 - width / 2
                y: 410 - 360 - height / 2
                text: Qt.formatDateTime(win.now, "AP")
                color: "#91969e"
                font.family: "Bebas Neue"
                font.pixelSize: 90
            }
        }

        // ---------------- Liquid Glass Clock ----------------
        Item {
            id: glassClock
            visible: !win.isClockRetro
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(24, (fadeItem.height - height) / 2) + (1.0 - win.intro) * 36
            scale: 0.92 + 0.08 * win.intro
            opacity: win.intro
            transformOrigin: Item.Center
            width: clockRow.implicitWidth + 32
            height: clockRow.implicitHeight

            // Shared Liquid Glass clock — identical digits as the lock screen
            GlassClock {
                id: clockRow
                anchors.centerIn: parent
                now: win.now
                style: win.glassClockStyle
                lensSource: wallBlur
                hostWidth: fadeItem.width
                hostHeight: fadeItem.height
                defaultFont: theme.fontFamily
                isLight: false
            }
        }

        // Wake ONLY on click on laptop screen or key press (moving cursor won't dismiss)
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: { if (win.armed) win.dismissed(); }
        }

        Item {
            anchors.fill: parent
            focus: win.active
            Keys.onPressed: { if (win.active) win.dismissed(); }
        }
    }
}
