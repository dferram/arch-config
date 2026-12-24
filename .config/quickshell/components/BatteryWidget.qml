import QtQuick
import QtQuick.Layouts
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
            if (!popupHover.containsMouse && !root.hoverPinned && root.activePopupId === "battery")
                root.togglePopup("battery");
        }
    }

    // Popup outro: keep the surface mapped ~450ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "battery"
    property bool popupOutro: false
    onPopupOpenChanged: if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    // Internal reactive states
    property int fallbackPercent: 100
    property string fallbackStatus: "Discharging"
    property int cycleCount: 0
    property real energyNow: 0.0
    property real energyFull: 0.0
    property real energyDesign: 0.0
    property real voltageNow: 0.0
    property real powerNow: 0.0
    property real healthPct: 0.0
    property string tech: "Li-ion"
    property string modelName: ""
    property string manufacturer: ""
    property string thresholds: ""
    property string calcTimeStr: ""
    property bool showPercentageInBar: false
    property string currentProfile: "balanced"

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

    // Comprehensive battery telemetry read
    Process {
        id: sysfsProc
        command: ["python3", Quickshell.shellPath("scripts/battery-details.py")]
        running: true
        stdout: StdioCollector {
            onTextChanged: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    if (d.capacity !== undefined && d.capacity > 0) root.fallbackPercent = d.capacity;
                    if (d.status) root.fallbackStatus = d.status;
                    if (d.cycle_count !== undefined) root.cycleCount = d.cycle_count;
                    if (d.energy_now_wh !== undefined) root.energyNow = d.energy_now_wh;
                    if (d.energy_full_wh !== undefined) root.energyFull = d.energy_full_wh;
                    if (d.energy_design_wh !== undefined) root.energyDesign = d.energy_design_wh;
                    if (d.power_now_w !== undefined) root.powerNow = d.power_now_w;
                    if (d.voltage_now_v !== undefined) root.voltageNow = d.voltage_now_v;
                    if (d.health_pct !== undefined) root.healthPct = d.health_pct;
                    if (d.technology) root.tech = d.technology;
                    if (d.model) root.modelName = d.model;
                    if (d.manufacturer) root.manufacturer = d.manufacturer;
                    if (d.thresholds) root.thresholds = d.thresholds;
                    if (d.time_str) root.calcTimeStr = d.time_str;
                    if (d.power_profile) root.currentProfile = d.power_profile;
                } catch(e) {}
            }
        }
    }

    // Periodic fallback update
    Timer {
        interval: root.activePopupId === "battery" ? 5000 : 30000
        running: true
        repeat: true
        onTriggered: sysfsProc.running = true
    }

    Process {
        id: setProfileProc
        function setProfile(name) {
            root.currentProfile = name;
            command = ["powerprofilesctl", "set", name];
            running = true;
        }
    }

    // Format time helper (seconds -> "Xh Ym")
    function formatSeconds(secs) {
        if (!secs || secs <= 0 || isNaN(secs)) return "Calculating...";
        let hours = Math.floor(secs / 3600);
        let mins = Math.floor((secs % 3600) / 60);
        if (hours > 0) {
            return hours + "h " + (mins < 10 ? "0" : "") + mins + "m";
        }
        return mins + " mins";
    }

    // State description string
    function getStateText() {
        if (isCharging) {
            if (currentPercent >= 100) return "Fully Charged";
            return "Charging on AC";
        }
        if (UPower.displayDevice && UPower.displayDevice.ready) {
            switch(UPower.displayDevice.state) {
                case 1: return "Charging";
                case 2: return "Discharging";
                case 3: return "Empty";
                case 4: return "Fully Charged";
                case 5: return "Pending Charge";
                case 6: return "Pending Discharge";
                default: return "On Battery";
            }
        }
        return root.fallbackStatus;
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
    property string iconDataUri: {
        let col = theme.urlColor(root.activePopupId === "battery" ? "#ffffff" : root.batteryColor);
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
        anchor.margins.top: 8

        visible: root.popupOpen || root.popupOutro
        implicitWidth: 290
        implicitHeight: cardLayout.implicitHeight + 38
        color: "transparent"

        // Hover bridge: keeps the popup alive while the pointer is inside it
        MouseArea {
            id: popupHover
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            propagateComposedEvents: true
            onEntered: hoverClose.stop()
            onExited: hoverClose.restart()
        }

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 10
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

            opacity: root.popupOpen ? 1.0 : 0.0
            scale: root.popupOpen ? 1.0 : 0.96
            transformOrigin: Item.Top
            transform: Translate {
                y: root.popupOpen ? 0 : -10
                Behavior on y { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
            }

            Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
            Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }

            Column {
                id: cardLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: root.isRetro ? 0 : 12
                anchors.bottomMargin: 12
                spacing: 10

                // 0. Retro iOS 6 Navigation Bar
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

                // 0b. Retro iOS 6 Battery Level Summary Row
                Rectangle {
                    visible: root.isRetro
                    width: parent.width
                    height: 40
                    radius: 10
                    color: theme.isLight ? "#ffffff" : "#151e2b"
                    border.color: theme.isLight ? "#b9c2ce" : "#243244"
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12

                        Text {
                            Layout.fillWidth: true
                            text: root.isCharging ? "Charging" : "Battery Level"
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }

                        Text {
                            text: root.currentPercent + "%"
                            color: root.batteryColor
                            font.family: theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                    }
                }

                // Glass Header
                RowLayout {
                    visible: !root.isRetro
                    width: parent.width
                    height: 32
                    spacing: 8
                    Image {
                        source: root.iconDataUri
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                        Layout.alignment: Qt.AlignVCenter
                    }
                    Text {
                        text: "Battery " + root.currentPercent + "%"
                        color: root.isRetro ? "#ffffff" : theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 14
                        font.weight: Font.Bold
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                    }
                }

                // Progress Bar
                RetroWell {
                    width: parent.width
                    height: 8
                    isRetro: root.isRetro
                    isLight: theme.isLight
                    flatColor: theme.surface
                    flatRadius: 4
                    flatBorderWidth: 0

                    Rectangle {
                        width: Math.max(4, parent.width * (root.currentPercent / 100.0))
                        height: parent.height
                        radius: 4
                        color: root.batteryColor

                        Behavior on width { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                    }
                }

                // Grouped iOS 6 / Glass Table Card
                Rectangle {
                    width: parent.width
                    height: detailsCol.implicitHeight + 4
                    radius: root.isRetro ? 10 : theme.radiusSmall
                    color: root.isRetro ? (theme.isLight ? "#ffffff" : "#131c28") : theme.surface
                    border.color: root.isRetro ? (theme.isLight ? "#cbd5e1" : "#2c3b4f") : theme.borderSubtle
                    border.width: 1

                    readonly property color divCol: root.isRetro ? (theme.isLight ? "#e2e8f0" : "#1e293b") : Qt.rgba(1, 1, 1, 0.08)

                    ColumnLayout {
                        id: detailsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 2
                        spacing: 0

                        // Time Remaining
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            Layout.leftMargin: 10; Layout.rightMargin: 10
                            Text { text: "Time Remaining"; color: theme.textSub; font.pixelSize: 11; font.family: theme.fontFamily; font.weight: Font.Medium }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: {
                                    if (root.calcTimeStr !== "") return root.calcTimeStr;
                                    if (root.isCharging) {
                                        return UPower.displayDevice ? root.formatSeconds(UPower.displayDevice.timeToFull) : "Calculating...";
                                    } else {
                                        return UPower.displayDevice ? root.formatSeconds(UPower.displayDevice.timeToEmpty) : "Calculating...";
                                    }
                                }
                                color: theme.text
                                font.pixelSize: 11; font.family: theme.fontFamily; font.weight: Font.DemiBold
                            }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: parent.parent.divCol }

                        // Power Rate
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            Layout.leftMargin: 10; Layout.rightMargin: 10
                            Text { text: "Power Rate"; color: theme.textSub; font.pixelSize: 11; font.family: theme.fontFamily; font.weight: Font.Medium }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.powerNow > 0 ? (root.powerNow + " W") : ((UPower.displayDevice && UPower.displayDevice.changeRate > 0) ? (UPower.displayDevice.changeRate.toFixed(1) + " W") : "Adaptive")
                                color: theme.text
                                font.pixelSize: 11; font.family: theme.fontFamily; font.weight: Font.DemiBold
                            }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: parent.parent.divCol }

                        // Health & Cycles
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            Layout.leftMargin: 10; Layout.rightMargin: 10
                            Text { text: "Health"; color: theme.textSub; font.pixelSize: 11; font.family: theme.fontFamily; font.weight: Font.Medium }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: (root.healthPct > 0 ? (root.healthPct + "% (" + root.energyFull + "/" + root.energyDesign + " Wh)") : "Normal") + (root.cycleCount > 0 ? (" · " + root.cycleCount + " cycles") : "")
                                color: theme.blueLight
                                font.pixelSize: 11; font.family: theme.fontFamily; font.weight: Font.DemiBold
                            }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: parent.parent.divCol; visible: root.thresholds !== "" }

                        // Thresholds
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            Layout.leftMargin: 10; Layout.rightMargin: 10
                            visible: root.thresholds !== ""
                            Text { text: "Charge Limit"; color: theme.textSub; font.pixelSize: 11; font.family: theme.fontFamily; font.weight: Font.Medium }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.thresholds + " (Protected)"
                                color: theme.green
                                font.pixelSize: 11; font.family: theme.fontFamily; font.weight: Font.DemiBold
                            }
                        }
                    }
                }

                // Power Profiles quick switch
                Column {
                    width: parent.width
                    spacing: 6
                    visible: true

                    Text {
                        text: "Power Profile"
                        color: theme.textSub
                        font.pixelSize: 11
                        font.family: theme.fontFamily
                        font.weight: Font.Medium
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        // Power Saver
                        RetroMetalButton {
                            width: (parent.width - 12) / 3
                            height: 24
                            property bool isCurrent: root.currentProfile === "power-saver"
                            isRetro: root.isRetro
                            isLight: theme.isLight
                            hovered: saverMouse.containsMouse
                            retroRadius: 4
                            flatColor: isCurrent ? theme.surfaceActive : (saverMouse.containsMouse ? theme.surfaceHover : theme.surface)
                            flatBorder: isCurrent ? theme.green : theme.borderSubtle

                            scale: saverMouse.pressed ? 0.97 : (saverMouse.containsMouse ? 1.015 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                            Behavior on color { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                            Behavior on border.color { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }

                            Text {
                                anchors.centerIn: parent
                                text: "Saver"
                                color: parent.isCurrent ? theme.green : theme.text
                                font.pixelSize: 10
                                font.weight: parent.isCurrent ? Font.Bold : Font.Normal
                            }

                            MouseArea {
                                id: saverMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    setProfileProc.setProfile("power-saver");
                                }
                            }
                        }

                        // Balanced
                        RetroMetalButton {
                            width: (parent.width - 12) / 3
                            height: 24
                            property bool isCurrent: root.currentProfile === "balanced"
                            isRetro: root.isRetro
                            isLight: theme.isLight
                            hovered: balMouse.containsMouse
                            retroRadius: 4
                            flatColor: isCurrent ? theme.surfaceActive : (balMouse.containsMouse ? theme.surfaceHover : theme.surface)
                            flatBorder: isCurrent ? theme.blue : theme.borderSubtle

                            scale: balMouse.pressed ? 0.97 : (balMouse.containsMouse ? 1.015 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                            Behavior on color { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                            Behavior on border.color { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }

                            Text {
                                anchors.centerIn: parent
                                text: "Balanced"
                                color: parent.isCurrent ? theme.blue : theme.text
                                font.pixelSize: 10
                                font.weight: parent.isCurrent ? Font.Bold : Font.Normal
                            }

                            MouseArea {
                                id: balMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    setProfileProc.setProfile("balanced");
                                }
                            }
                        }

                        // Performance
                        RetroMetalButton {
                            width: (parent.width - 12) / 3
                            height: 24
                            property bool isCurrent: root.currentProfile === "performance"
                            isRetro: root.isRetro
                            isLight: theme.isLight
                            hovered: perfMouse.containsMouse
                            retroRadius: 4
                            flatColor: isCurrent ? theme.surfaceActive : (perfMouse.containsMouse ? theme.surfaceHover : theme.surface)
                            flatBorder: isCurrent ? theme.peach : theme.borderSubtle

                            scale: perfMouse.pressed ? 0.97 : (perfMouse.containsMouse ? 1.015 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                            Behavior on color { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                            Behavior on border.color { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }

                            Text {
                                anchors.centerIn: parent
                                text: "Perf"
                                color: parent.isCurrent ? theme.peach : theme.text
                                font.pixelSize: 10
                                font.weight: parent.isCurrent ? Font.Bold : Font.Normal
                            }

                            MouseArea {
                                id: perfMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    setProfileProc.setProfile("performance");
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
