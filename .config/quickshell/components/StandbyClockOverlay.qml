import QtQuick
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"

// ==============================================================================
// STANDBY CLOCK OVERLAY — Laptop screen (eDP-*) ambient lock-style clock
// Lets media keep playing on an external monitor; wakes on click only.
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
    // Never grab keyboard: keys belong to whatever is focused (e.g. the external
    // monitor). Only a click on this surface itself dismisses the standby clock.
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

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

    Item {
        id: fadeItem
        anchors.fill: parent
        opacity: win.active ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            color: "black"
        }

        // Blurred wallpaper background matching LockSurface — with blur off,
        // the raw wallpaper shows through untouched (no saturation/dim edits).
        CrossfadeImage {
            id: wallImg
            anchors.fill: parent
            source: win.wallpaperUrl
            fillMode: Image.PreserveAspectCrop
            sourceSize: win.clockBgBlur ? Qt.size(512, 512) : Qt.size(2560, 2560)
            visible: !win.clockBgBlur && !win.isClockRetro && status === Image.Ready
        }
        MultiEffect {
            id: wallBlur
            anchors.fill: parent
            source: wallImg
            visible: win.clockBgBlur && !win.isClockRetro && wallImg.status === Image.Ready
            blurEnabled: true
            blur: 0.82
            blurMax: 56
            saturation: 0.30
            brightness: -0.14
            opacity: 0.94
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

            // iOS-style date above the clock, same as the lock screen
            Text {
                id: standbyDate
                anchors.horizontalCenter: parent.horizontalCenter
                y: -implicitHeight + 2 + parent.height * parent.scale * 0.06
                readonly property var dayNames: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
                readonly property var monthNames: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
                text: {
                    let d = win.now;
                    return dayNames[d.getDay()] + ", " + monthNames[d.getMonth()] + " " + d.getDate();
                }
                color: Qt.rgba(1, 1, 1, 0.82)
                font.family: theme.fontFamily
                font.pixelSize: 15
                font.weight: Font.Medium
                font.letterSpacing: 0.3
            }

            // Shared Liquid Glass clock — identical digits as the lock screen
            GlassClock {
                id: clockRow
                anchors.centerIn: parent
                now: win.now
                style: win.glassClockStyle
                lensSource: win.clockBgBlur ? wallBlur : wallImg
                hostWidth: fadeItem.width
                hostHeight: fadeItem.height
                defaultFont: theme.fontFamily
                isLight: false
            }
        }

        // Wake ONLY on click on laptop screen (moving cursor or typing
        // elsewhere — e.g. on the external monitor — won't dismiss)
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: { if (win.armed) win.dismissed(); }
        }
    }
}
