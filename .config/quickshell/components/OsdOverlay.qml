import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"

PanelWindow {
    id: osdWindow

    property var osdService: null
    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    readonly property bool isRetro: widgetTheme === "retro"
    readonly property bool isLight: false

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell"

    anchors {
        bottom: true
    }
    margins {
        bottom: 110
    }

    readonly property bool isBrightness: osdType === "brightness"
    readonly property bool isKbdBrightness: osdType === "kbdbrightness"
    readonly property bool isOpacity: osdType === "opacity"
    readonly property bool isMic: osdType === "mic"
    readonly property bool isNight: osdType === "nightmode"
    readonly property bool isCaps: osdType === "capslock"
    readonly property bool isDnd: osdType === "dnd"
    readonly property bool isVolumeMute: osdType === "volumemute"
    readonly property bool isToggle: isMic || isNight || isCaps || isDnd || isVolumeMute
    readonly property bool isToggleActive: isToggle && !isMuted
    readonly property bool isIconOnly: isMic || isDnd || isVolumeMute

    implicitWidth: 184
    implicitHeight: 184
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: isShowing || pillContainer.opacity > 0

    Theme {
        id: theme
        isLight: osdWindow.isLight
    }

    property bool isShowing: false
    property string osdType: osdService ? osdService.osdType : "volume"
    property int level: osdService ? osdService.level : 50
    property bool isMuted: osdService ? osdService.isMuted : false
    property string customText: osdService ? osdService.customText : ""

    readonly property color accentColor: {
        if (isBrightness || isKbdBrightness) return theme.peach;
        if (isMic) return isMuted ? "#ff5555" : "#ffffff";
        if (isNight) return isMuted ? theme.textDim : theme.peach;
        if (isCaps) return isMuted ? theme.textDim : theme.red;
        if (isDnd) return isMuted ? theme.textDim : "#a855f7";
        if (isMuted) return theme.red;
        if (level > 100) return theme.peach;
        return theme.blue;
    }

    readonly property color accentHighlight: {
        if (isBrightness || isKbdBrightness) return theme.yellow;
        if (isMic) return isMuted ? "#ff6961" : "#ffffff";
        if (isNight) return isMuted ? theme.textMuted : theme.yellow;
        if (isCaps) return isMuted ? theme.textMuted : "#ff6961";
        if (isDnd) return isMuted ? theme.textMuted : "#c084fc";
        if (isMuted) return "#ff6961";
        if (level > 100) return theme.yellow;
        return theme.blueLight;
    }

    readonly property string hudTitle: {
        if (isBrightness) return "Brightness";
        if (isKbdBrightness) return "Keyboard";
        if (isMic) return "Microphone";
        if (isNight) return "Night Mode";
        if (isCaps) return "Caps Lock";
        if (isDnd) return "Do Not Disturb";
        if (isOpacity) return "Terminal Opacity";
        return isMuted ? "Volume Muted" : "Volume";
    }

    readonly property string toggleSubtitle: {
        if (isMic) return isMuted ? "Input muted" : "Input active";
        if (isNight) return isMuted ? "Warm display off" : "Warm display on";
        if (isCaps) return isMuted ? "Standard case" : "Uppercase lock";
        return "";
    }

    readonly property string statusText: {
        if (customText && customText.length > 0) return customText;
        if (isMuted) return "MUTED";
        return level + "%";
    }

    // Lucide SVG vector icons (Volume, Brightness, Keyboard Backlight, Mic, Night Light, Caps Lock)
    property string iconDataUri: {
        if (isOpacity) {
            return "file:///home/ferram/.local/share/icons/kitty.svg";
        }
        if (isKbdBrightness) {
            var kbdCol = theme.urlColor(isMuted ? theme.textMuted : theme.yellow);
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + kbdCol + "' stroke-width='2.0' stroke-linecap='round' stroke-linejoin='round'>" +
                   "<path d='M12 3v3'/><path d='m6.3 5.3 2.1 2.1'/><path d='m17.7 5.3-2.1 2.1'/>" +
                   "<path d='M3 10h2'/><path d='M19 10h2'/>" +
                   "<rect x='3' y='13' width='18' height='7' rx='2'/>" +
                   "<line x1='7' y1='17' x2='17' y2='17'/>" +
                   "</svg>";
        }

        if (isBrightness) {
            let col = theme.urlColor(theme.yellow);
            if (level < 35) {
                return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                       "<circle cx='12' cy='12' r='4'/>" +
                       "<path d='M12 2v2'/><path d='M12 20v2'/><path d='m4.93 4.93 1.41 1.41'/><path d='m17.66 17.66 1.41 1.41'/><path d='M2 12h2'/><path d='M20 12h2'/><path d='m6.34 17.66-1.41 1.41'/><path d='m19.07 4.93-1.41 1.41'/>" +
                       "</svg>";
            }
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                   "<circle cx='12' cy='12' r='4'/>" +
                   "<line x1='12' y1='2' x2='12' y2='4'/><line x1='12' y1='20' x2='12' y2='22'/>" +
                   "<line x1='4.93' y1='4.93' x2='6.34' y2='6.34'/><line x1='17.66' y1='17.66' x2='19.07' y2='19.07'/>" +
                   "<line x1='2' y1='12' x2='4' y2='12'/><line x1='20' y1='12' x2='22' y2='12'/>" +
                   "<line x1='4.93' y1='19.07' x2='6.34' y2='17.66'/><line x1='17.66' y1='6.34' x2='19.07' y2='4.93'/>" +
                   "</svg>";
        }

        if (isMic) {
            if (isMuted) {
                let col = theme.urlColor("#ff5555");
                return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                       "<line x1='2' y1='2' x2='22' y2='22'/>" +
                       "<path d='M18.89 13.23A7.12 7.12 0 0 0 19 12v-2'/>" +
                       "<path d='M5 10v2a7 7 0 0 0 12 5'/>" +
                       "<path d='M15 9.34V5a3 3 0 0 0-5.68-1.33'/>" +
                       "<path d='M9 9v3a3 3 0 0 0 5.12 2.12'/>" +
                       "<line x1='12' y1='19' x2='12' y2='22'/>" +
                       "</svg>";
            }
            let col = theme.urlColor("#ffffff");
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                   "<path d='M12 2a3 3 0 0 0-3 3v7a3 3 0 0 0 6 0V5a3 3 0 0 0-3-3Z'/>" +
                   "<path d='M19 10v2a7 7 0 0 1-14 0v-2'/>" +
                   "<line x1='12' y1='19' x2='12' y2='22'/>" +
                   "</svg>";
        }

        if (isNight) {
            let col = theme.urlColor(isMuted ? theme.textMuted : theme.peach);
            let fillCol = isMuted ? "none" : theme.urlColor(theme.peach);
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='" + fillCol + "' fill-opacity='" + (isMuted ? "0" : "0.25") + "' stroke='" + col + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                   "<path d='M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z'/>" +
                   "</svg>";
        }

        if (isCaps) {
            let col = theme.urlColor(isMuted ? theme.textMuted : theme.red);
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                   "<polyline points='7 11 12 6 17 11'/>" +
                   "<line x1='12' y1='18' x2='12' y2='6'/>" +
                   "</svg>";
        }

        if (isDnd) {
            if (!isMuted) {
                var dndOnCol = theme.urlColor("#a855f7");
                return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + dndOnCol + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                       "<path d='M8.7 3A6 6 0 0 1 18 8a21.3 21.3 0 0 0 .6 5'/>" +
                       "<path d='M17 17H3s3-2 3-9a4.67 4.67 0 0 1 .3-1.7'/>" +
                       "<path d='M10.3 21a1.94 1.94 0 0 0 3.4 0'/>" +
                       "<line x1='2' y1='2' x2='22' y2='22'/>" +
                       "</svg>";
            }
            var dndOffCol = theme.urlColor(theme.text);
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + dndOffCol + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                   "<path d='M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9'/>" +
                   "<path d='M10.3 21a1.94 1.94 0 0 0 3.4 0'/>" +
                   "</svg>";
        }

        if (isVolumeMute) {
            if (isMuted) {
                var vmuteCol = theme.urlColor(theme.red);
                return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + vmuteCol + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                       "<polygon points='11 5 6 9 2 9 2 15 6 15 11 19 11 5'/>" +
                       "<line x1='22' y1='9' x2='16' y2='15'/>" +
                       "<line x1='16' y1='9' x2='22' y2='15'/>" +
                       "</svg>";
            }
            var vunmuteCol = theme.urlColor(theme.text);
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + vunmuteCol + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                   "<polygon points='11 5 6 9 2 9 2 15 6 15 11 19 11 5'/>" +
                   "<path d='M15.54 8.46a5 5 0 0 1 0 7.07'/>" +
                   "<path d='M19.07 4.93a10 10 0 0 1 0 14.14'/>" +
                   "</svg>";
        }

        // Volume Icons
        if (isMuted) {
            var muteCol = theme.urlColor(theme.red);
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + muteCol + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                   "<polygon points='11 5 6 9 2 9 2 15 6 15 11 19 11 5'/>" +
                   "<line x1='22' y1='9' x2='16' y2='15'/>" +
                   "<line x1='16' y1='9' x2='22' y2='15'/>" +
                   "</svg>";
        }

        var volCol = theme.urlColor(theme.text);
        if (level === 0) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + theme.urlColor(theme.textMuted) + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                   "<polygon points='11 5 6 9 2 9 2 15 6 15 11 19 11 5'/>" +
                   "</svg>";
        } else if (level < 35) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + volCol + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                   "<polygon points='11 5 6 9 2 9 2 15 6 15 11 19 11 5'/>" +
                   "<path d='M15.54 8.46a5 5 0 0 1 0 7.07'/>" +
                   "</svg>";
        }
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + volCol + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
               "<polygon points='11 5 6 9 2 9 2 15 6 15 11 19 11 5'/>" +
               "<path d='M15.54 8.46a5 5 0 0 1 0 7.07'/>" +
               "<path d='M19.07 4.93a10 10 0 0 1 0 14.14'/>" +
               "</svg>";
    }

    Timer {
        id: hideTimer
        interval: 1500
        repeat: false
        onTriggered: {
            osdWindow.isShowing = false;
        }
    }

    Connections {
        target: osdWindow.osdService
        enabled: !!osdWindow.osdService
        function onTriggered() {
            osdWindow.isShowing = true;
            hideTimer.interval = 1500;
            hideTimer.restart();
        }
    }

    Item {
        id: pillContainer
        anchors.fill: parent

        opacity: osdWindow.isShowing ? 1.0 : 0.0
        scale: osdWindow.isShowing ? 1.0 : 0.94
        y: osdWindow.isShowing ? 0 : -10

        Behavior on opacity {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }
        Behavior on y {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        // Soft ambient drop shadow beneath the square HUD
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 2
            anchors.bottomMargin: -2
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            radius: osdWindow.isRetro ? retroMacOsd.radius + 1 : glassPill.radius + 1
            color: "#000000"
            opacity: osdWindow.isRetro ? 0.28 : (osdWindow.isLight ? 0.14 : 0.34)
            z: -2
        }

        // Classic Mac OS X Square Bezel OSD (Retro mode)
        Rectangle {
            id: retroMacOsd
            visible: osdWindow.isRetro
            anchors.fill: parent
            radius: 18
            color: osdWindow.isLight ? Qt.rgba(218/255, 224/255, 232/255, 0.86) : Qt.rgba(68/255, 70/255, 75/255, 0.84)
            border.color: osdWindow.isLight ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(1, 1, 1, 0.16)
            border.width: 1
            clip: true

            MouseArea {
                anchors.fill: parent
                onClicked: osdWindow.isShowing = false
            }

            Image {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: osdWindow.isIconOnly ? 0 : -14
                width: 78
                height: 78
                source: osdWindow.iconDataUri
                sourceSize: Qt.size(128, 128)
                fillMode: Image.PreserveAspectFit
                mipmap: true
                smooth: true
            }

            // 16-segment Mac OS X square block meter (Volume & Brightness)
            Row {
                visible: !osdWindow.isToggle
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18
                spacing: 2.5

                Repeater {
                    model: 16
                    delegate: Rectangle {
                        required property int index
                        readonly property int filledCount: osdWindow.isMuted ? 0 : Math.round(Math.max(0, Math.min(100, osdWindow.level)) / 100.0 * 16)
                        width: 7.5
                        height: 7.5
                        radius: 1
                        color: index < filledCount
                            ? (osdWindow.isLight ? "#0f172a" : "#ffffff")
                            : (osdWindow.isLight ? Qt.rgba(0, 0, 0, 0.22) : Qt.rgba(0, 0, 0, 0.48))
                    }
                }
            }

            // Toggle label for Night Mode / Caps Lock (Mic & DND use icon only)
            Text {
                visible: osdWindow.isToggle && !osdWindow.isIconOnly
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18
                text: osdWindow.hudTitle + " · " + (osdWindow.isMic ? (osdWindow.isMuted ? "MUTED" : "ON") : (osdWindow.isToggleActive ? "ON" : "OFF"))
                color: osdWindow.isLight ? "#0f172a" : "#ffffff"
                font.family: theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.Bold
            }
        }

        // Modern Minimalist Liquid Glass Square HUD (Glass mode)
        Rectangle {
            id: glassPill
            visible: !osdWindow.isRetro
            anchors.fill: parent
            radius: 28
            color: osdWindow.isLight ? Qt.rgba(0.96, 0.98, 1.0, 0.42) : Qt.rgba(0.10, 0.12, 0.16, 0.42)
            border.color: osdWindow.isLight ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.28)
            border.width: 1.2
            clip: true

            // Liquid Glass inner refraction rim
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1.2
                radius: Math.max(0, parent.radius - 1.2)
                color: "transparent"
                border.width: 1
                border.color: osdWindow.isLight ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.12)
                z: 0
            }

            // Liquid Glass curved top specular highlight
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 1.5
                height: parent.height * 0.48
                radius: Math.max(0, parent.radius - 1.5)
                z: 0
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, osdWindow.isLight ? 0.58 : 0.22) }
                    GradientStop { position: 0.6; color: Qt.rgba(1, 1, 1, osdWindow.isLight ? 0.16 : 0.05) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // Interactive dismissal on click
            MouseArea {
                anchors.fill: parent
                onClicked: osdWindow.isShowing = false
            }

            // Minimalist centered icon
            Image {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: osdWindow.isIconOnly ? 0 : -16
                width: 68
                height: 68
                source: osdWindow.iconDataUri
                sourceSize: Qt.size(128, 128)
                fillMode: Image.PreserveAspectFit
                mipmap: true
                smooth: true
                z: 1
            }

            // Mode A: Minimalist Continuous Pill Meter (Volume & Brightness)
            Rectangle {
                id: sliderTrack
                visible: !osdWindow.isToggle
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 22
                width: 132
                height: 5
                radius: 2.5
                color: osdWindow.isLight ? Qt.rgba(0, 0, 0, 0.14) : Qt.rgba(1, 1, 1, 0.16)
                clip: true
                z: 1

                Rectangle {
                    id: sliderFill
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: osdWindow.isMuted ? 0 : Math.round(Math.max(0, Math.min(1, osdWindow.level / 100.0)) * parent.width)
                    radius: parent.radius
                    color: osdWindow.accentColor

                    Behavior on width {
                        NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                    }
                }
            }

            // Mode B: Minimalist Toggle Label (Night Mode / Caps Lock; Mic & DND use icon only)
            Column {
                visible: osdWindow.isToggle && !osdWindow.isIconOnly
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 16
                spacing: 2
                z: 1

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: osdWindow.hudTitle
                    color: theme.text
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: osdWindow.isMic ? (osdWindow.isMuted ? "MUTED" : "ACTIVE") : (osdWindow.isToggleActive ? "ON" : "OFF")
                    color: (osdWindow.isMic && osdWindow.isMuted) ? "#ff5555" : (osdWindow.isToggleActive ? osdWindow.accentColor : theme.textDim)
                    font.family: theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }
            }
        }
    }
}
