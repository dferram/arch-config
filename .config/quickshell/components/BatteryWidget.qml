import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Io
import "../theme"

Item {
    id: root

    Theme {
        id: theme
        isLight: (root.parentWindow && root.parentWindow.isLight) ? true : false
    }

    required property var parentWindow
    property var telemetryService: null
    property string activePopupId: ""
    signal togglePopup(string id)

    // Hover-open: hovering reveals the popup unpinned; a click pins it open
    // so it survives mouse-leave (e.g. while typing in a field).
    property bool hoverPinned: false
    onActivePopupIdChanged: if (root.activePopupId !== "battery") root.hoverPinned = false

    Timer {
        id: hoverClose
        interval: 400
        onTriggered: {
            if (!popupHover.hovered && !root.hoverPinned && root.activePopupId === "battery")
                root.togglePopup("battery");
        }
    }

    // Popup outro: keep the surface mapped ~450ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "battery"
    property bool popupOutro: false
    property bool _reportedPopupOpen: false
    onPopupOpenChanged: {
        if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
        if (root.telemetryService && root.popupOpen !== root._reportedPopupOpen) {
            root._reportedPopupOpen = root.popupOpen;
            root.telemetryService.setPopupOpen("battery", root.popupOpen);
        }
        if (popupOpen) root.refreshBattery();
    }
    Component.onDestruction: {
        if (root.telemetryService && root._reportedPopupOpen) {
            root._reportedPopupOpen = false;
            root.telemetryService.setPopupOpen("battery", false);
        }
    }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false
    readonly property bool barActive: (root.parentWindow && root.parentWindow.barActive !== undefined) ? root.parentWindow.barActive : true
    onBarActiveChanged: if (barActive && !root.telemetryService) root.refreshBattery()

    PopupPalette {
        id: skin
        isRetro: root.isRetro
        isLight: theme.isLight
    }

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    // Internal reactive states (delegated to telemetryService when wired)
    property int _localFallbackPercent: 100
    property string _localFallbackStatus: "Discharging"
    property int _localCycleCount: 0
    property real _localPowerNow: 0.0
    property real _localHealthPct: 0.0
    property string _localThresholds: ""
    property string _localCalcTimeStr: ""
    property string _localCurrentProfile: "balanced"

    readonly property int fallbackPercent: root.telemetryService ? root.telemetryService.batCapacity : root._localFallbackPercent
    readonly property string fallbackStatus: root.telemetryService ? root.telemetryService.batStatus : root._localFallbackStatus
    readonly property int cycleCount: root.telemetryService ? root.telemetryService.batCycleCount : root._localCycleCount
    readonly property real powerNow: root.telemetryService ? root.telemetryService.batPowerNow : root._localPowerNow
    readonly property real healthPct: root.telemetryService ? root.telemetryService.batHealthPct : root._localHealthPct
    readonly property string thresholds: root.telemetryService ? root.telemetryService.batThresholds : root._localThresholds
    readonly property string calcTimeStr: root.telemetryService ? root.telemetryService.batTimeStr : root._localCalcTimeStr
    property bool showPercentageInBar: false
    readonly property string currentProfile: root.telemetryService ? root.telemetryService.batProfile : root._localCurrentProfile

    function refreshBattery() {
        if (root.telemetryService) {
            root.telemetryService.refreshBattery();
            return;
        }
        if (!sysfsProc.running) sysfsProc.running = true;
    }

    property real currentPercent: {
        if (UPower.displayDevice && UPower.displayDevice.ready && UPower.displayDevice.percentage > 0) {
            return Math.round(UPower.displayDevice.percentage * 100);
        }
        return fallbackPercent;
    }

    property bool isCharging: {
        if (UPower.displayDevice && UPower.displayDevice.ready) {
            let s = UPower.displayDevice.state;
            return s === 1 || s === 4 || s === 5 || (!UPower.onBattery && currentPercent < 100);
        }
        return fallbackStatus.toLowerCase().indexOf("charging") !== -1;
    }

    // Comprehensive battery telemetry read (fallback when telemetryService is not wired)
    Process {
        id: sysfsProc
        command: ["python3", Quickshell.shellPath("scripts/battery-details.py")]
        running: !root.telemetryService
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    if (d.capacity !== undefined && d.capacity > 0) root._localFallbackPercent = d.capacity;
                    if (d.status) root._localFallbackStatus = d.status;
                    if (d.cycle_count !== undefined) root._localCycleCount = d.cycle_count;
                    if (d.power_now_w !== undefined) root._localPowerNow = d.power_now_w;
                    if (d.health_pct !== undefined) root._localHealthPct = d.health_pct;
                    if (d.thresholds) root._localThresholds = d.thresholds;
                    root._localCalcTimeStr = d.time_str || "";
                    if (d.power_profile) root._localCurrentProfile = d.power_profile;
                } catch(e) {}
            }
        }
    }

    // Periodic fallback update
    Timer {
        interval: root.activePopupId === "battery" ? 5000 : 30000
        running: !root.telemetryService && root.barActive
        repeat: true
        onTriggered: root.refreshBattery()
    }

    Process {
        id: setProfileProc
        function setProfile(name) {
            if (root.telemetryService) root.telemetryService.batProfile = name;
            else root._localCurrentProfile = name;
            command = ["powerprofilesctl", "set", name];
            running = true;
        }
        onExited: root.refreshBattery()
    }

    // Format time helper (seconds -> "X h Y min", "" when unknown)
    function formatSeconds(secs) {
        if (!secs || secs <= 0 || isNaN(secs)) return "";
        let hours = Math.floor(secs / 3600);
        let mins = Math.floor((secs % 3600) / 60);
        return hours > 0 ? hours + " h " + mins + " min" : mins + " min";
    }

    readonly property string timeLeft: {
        // The script writes "3h 05m" or "45 mins"
        if (root.calcTimeStr !== "") return root.calcTimeStr.replace(/h 0?/, " h ").replace(/m(ins)?$/, " min");
        if (!UPower.displayDevice) return "";
        return root.formatSeconds(root.isCharging ? UPower.displayDevice.timeToFull : UPower.displayDevice.timeToEmpty);
    }

    readonly property real watts: root.powerNow > 0 ? root.powerNow : (UPower.displayDevice ? UPower.displayDevice.changeRate : 0)

    readonly property bool charging: {
        let device = UPower.displayDevice;
        return device && device.ready ? device.state === 1 : root.fallbackStatus === "Charging";
    }

    readonly property bool discharging: {
        let device = UPower.displayDevice;
        return device && device.ready ? device.state === 2 : root.fallbackStatus === "Discharging";
    }

    readonly property color graphicTint: root.isRetro && theme.isLight && root.batteryColor === theme.blue ? "#4c70a1" : root.batteryColor

    readonly property string statusCaption: {
        let device = UPower.displayDevice;
        let ready = device && device.ready;
        if (root.charging)
            return root.timeLeft !== "" ? "Charging, " + root.timeLeft + " left" : "Charging";
        // isCharging is also true when full or held by the charge limit
        if (ready ? root.isCharging : root.fallbackStatus !== "Discharging") return "Plugged in";
        return root.timeLeft !== "" ? root.timeLeft + " left" : "On battery";
    }

    // Dynamic status color: reflects active power profile (Saver: green, Balanced: blue, Performance: peach)
    property color batteryColor: {
        if (currentPercent <= 5 && !isCharging) return theme.red;
        if (currentPercent <= 10 && !isCharging) return theme.peach;
        if (root.currentProfile === "power-saver") return theme.green;
        if (root.currentProfile === "performance") return theme.peach;
        return theme.blue;
    }

    // Lucide horizontal battery icon — wider-than-tall silhouette like the original
    property string iconDataUri: root.iconUri(root.activePopupId === "battery" ? "#ffffff" : root.batteryColor)

    function iconUri(color) {
        let col = theme.urlColor(color);
        let fillW = Math.max(1.9, Math.min(14.5, (currentPercent / 100.0) * 14.5));
        let nub = "<path d='M20 9.6 h1.3 c0.7 0 1.2 0.5 1.2 1.2 v2.4 c0 0.7 -0.5 1.2 -1.2 1.2 H20' fill='" + col + "'/>";
        if (isCharging) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
                   "<rect x='1.5' y='5.5' width='18.5' height='13' rx='2.8' stroke='" + col + "' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'/>" + nub +
                   "<path d='M11.7 6.4 L7.9 12.2 h4.1 L9.7 17.8 L14.8 11.5 h-4 z' fill='" + col + "'/></svg>";
        } else {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
                   "<rect x='1.5' y='5.5' width='18.5' height='13' rx='2.8' stroke='" + col + "' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'/>" + nub +
                   "<rect x='3.5' y='7.3' width='14.5' height='9.4' rx='1.5' fill='" + col + "' fill-opacity='0.16'/>" +
                   "<rect x='3.5' y='7.3' width='" + fillW + "' height='9.4' rx='1.5' fill='" + col + "'/></svg>";
        }
    }

    BarPill {
        id: pill
        iconSource: root.iconDataUri
        text: root.currentPercent + "%"
        showText: root.showPercentageInBar || root.activePopupId === "battery"
        customPadding: pill.showText ? 10 : 8
        accentColor: root.batteryColor
        active: root.activePopupId === "battery"
        pulsingIcon: root.currentPercent <= 10 && !root.isCharging

        onClicked: {
            if (root.activePopupId === "battery" && !root.hoverPinned) { root.hoverPinned = true; return; }
            root.hoverPinned = root.activePopupId !== "battery";
            root.togglePopup("battery");
        }
        onEntered: { hoverClose.stop(); if (root.activePopupId !== "battery") { root.hoverPinned = false; root.togglePopup("battery"); } }
        onExited: hoverClose.restart()
        onRightClicked: {
            root.showPercentageInBar = !root.showPercentageInBar;
        }
    }

    // Detailed Popover Card
    PopupWindow {
        id: popup
        anchor.window: root.parentWindow
        anchor.item: pill
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 0

        visible: root.popupOpen || root.popupOutro
        implicitWidth: 280
        implicitHeight: cardLayout.implicitHeight + (root.isRetro ? 15 : 31)
        color: "transparent"

        Rectangle {
            id: motionCard
            // Hover bridge: keeps the popup alive while the pointer is inside it
            HoverHandler {
                id: popupHover
                margin: 3
                onHoveredChanged: hovered ? hoverClose.stop() : hoverClose.restart()
            }

            anchors.fill: parent
            anchors.topMargin: 3
            color: (root.parentWindow && root.parentWindow.isRetro) ? "transparent" : theme.popupBg
            border.color: theme.border
            border.width: (root.parentWindow && root.parentWindow.isRetro) ? 0 : 1
            radius: theme.radiusLarge

            PopupThemeBackdrop {
                isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false
                isLight: theme.isLight
                cardRadius: parent.radius
                retroHeaderHeight: 44
            }

            readonly property RevealMotion motion: RevealMotion { open: root.popupOpen }
            opacity: motion.fade
            scale: 0.97 + 0.03 * motion.progress
            transformOrigin: Item.Top
            transform: Translate { y: -6 * (1 - motionCard.motion.progress) }

            Column {
                id: cardLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: root.isRetro ? 12 : 14
                anchors.rightMargin: root.isRetro ? 12 : 14
                anchors.topMargin: root.isRetro ? 0 : 14
                spacing: 12

                // Retro iOS 6 Navigation Bar
                Item {
                    visible: root.isRetro
                    width: parent.width
                    height: 44

                    Text {
                        anchors.centerIn: parent
                        text: "Battery"
                        color: "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }
                }

                PopupHeader {
                    width: parent.width
                    card: skin
                    icon: root.isRetro ? root.iconUri("#ffffff") : root.iconUri(root.batteryColor)
                    tint: root.graphicTint
                    title: "Battery"
                    navTitle: "Battery"
                    subtitle: (root.isRetro ? root.currentPercent + "% · " : "") + root.statusCaption + ((root.charging || root.discharging) && root.watts > 0 ? " · " + root.watts.toFixed(1) + " W" : "")

                    Row {
                        visible: !root.isRetro
                        spacing: 4
                        Text {
                            visible: root.charging
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󱐋"
                            color: root.batteryColor
                            font.family: "GeistMono Nerd Font Propo"
                            font.pixelSize: 15
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.currentPercent + "%"
                            color: skin.ink
                            font.family: skin.fontFamily
                            font.pixelSize: 18
                            font.weight: Font.DemiBold
                            font.features: { "tnum": 1 }
                        }
                    }
                }

                Item {
                    id: chargeBar
                    visible: !root.isRetro
                    width: parent.width
                    height: 10

                    readonly property int limitPct: {
                        if (root.thresholds === "") return 0;
                        const n = parseInt(root.thresholds.split("-").pop().trim(), 10);
                        return (!isNaN(n) && n > 0 && n < 100) ? n : 0;
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 6
                        radius: 3
                        color: skin.track

                        Rectangle {
                            height: parent.height
                            radius: 3
                            width: Math.max(6, parent.width * Math.min(100, root.currentPercent) / 100)
                            color: root.graphicTint
                            Behavior on width { enabled: root.popupOpen; NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                        }
                    }

                    Rectangle {
                        visible: chargeBar.limitPct > 0
                        x: Math.round(parent.width * chargeBar.limitPct / 100) - 1
                        y: 0
                        width: 1.5
                        height: 10
                        radius: 1
                        color: Qt.rgba(1, 1, 1, 0.65)
                    }
                }

                RetroProgressBar {
                    visible: root.isRetro
                    width: parent.width
                    height: 14
                    isRetro: true
                    isLight: theme.isLight
                    value: root.currentPercent
                    tint: root.graphicTint
                }

                Row {
                    visible: root.healthPct > 0 || root.cycleCount > 0 || root.thresholds !== ""
                    width: parent.width
                    spacing: 8

                    PopupStat {
                        visible: root.healthPct > 0
                        card: skin
                        value: Math.round(root.healthPct) + "%"
                        label: "Health"
                        danger: root.healthPct < 60
                    }
                    PopupStat {
                        visible: root.cycleCount > 0
                        card: skin
                        value: root.cycleCount
                        label: "Cycles"
                    }
                    PopupStat {
                        visible: root.thresholds !== ""
                        card: skin
                        value: root.thresholds.split("-").pop().trim()
                        label: "Limit"
                    }
                }

                PhotoSegments {
                    width: parent.width
                    height: 28
                    fontSize: 11
                    card: skin
                    options: [{ label: "Saver", value: "power-saver" }, { label: "Balanced", value: "balanced" }, { label: "Performance", value: "performance" }]
                    value: root.currentProfile
                    onPicked: value => setProfileProc.setProfile(value)
                }
            }
        }
    }
}
