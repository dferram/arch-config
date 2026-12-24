import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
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

    Timer {
        id: hoverClose
        interval: 400
        onTriggered: {
            if (!popupHover.containsMouse && !root.hoverPinned && root.activePopupId === "bluetooth")
                root.togglePopup("bluetooth");
        }
    }

    // Popup outro: keep the surface mapped ~450ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "bluetooth"
    property bool popupOutro: false
    onPopupOpenChanged: if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    readonly property string btScript: Quickshell.env("HOME") + "/.local/bin/hypr-bluetooth"

    // Telemetry state from hypr-bluetooth status-json
    property bool isPowered: false
    property bool isAvailable: true
    property bool isRfkillBlocked: false
    property string adapterName: ""
    property string adapterMac: ""
    property bool isConnected: false
    property string connectedName: ""
    property string connectedMac: ""
    property string connectedType: "generic"
    property int connectedBattery: -1
    property int connectedCount: 0
    property var pairedDevices: []
    property var nearbyDevices: []
    property bool hasScanned: false
    readonly property var visibleDevices: pairedDevices.concat(nearbyDevices.filter(d => !pairedDevices.some(p => p.mac === d.mac)))

    // Action & error state
    property string statusError: ""
    property string actionError: ""
    property string pendingAction: ""
    property bool isConnecting: false
    property string connectingMac: ""
    property string connectingName: ""
    property bool actionResultHandled: false
    property bool toggleResultHandled: false
    property bool isScanning: false
    property string copiedMac: ""
    property string expandedMac: ""
    readonly property bool busy: isConnecting || toggleProc.running || isScanning
    readonly property string activeError: actionError !== "" ? actionError : statusError

    function deviceIcon(devType) {
        switch (devType) {
            case "headphones": return "󰋋";
            case "speaker":    return "󰓃";
            case "keyboard":   return "󰌌";
            case "mouse":      return "󰍽";
            case "controller": return "󰊴";
            case "phone":      return "󰄜";
            case "audio":      return "󰋋";
            default:           return "󰂯";
        }
    }

    function deviceTypeLabel(devType) {
        switch (devType) {
            case "headphones": return "Headphones";
            case "speaker":    return "Speaker";
            case "keyboard":   return "Keyboard";
            case "mouse":      return "Mouse";
            case "controller": return "Controller";
            case "phone":      return "Phone";
            case "audio":      return "Audio";
            default:           return "Bluetooth Device";
        }
    }

    function refreshStatus() {
        if (!btProc.running) {
            btProc.running = true;
        }
    }

    function startDeviceAction(action, mac, name) {
        if (root.busy) return;
        root.actionError = "";
        root.actionResultHandled = false;
        root.pendingAction = action;
        root.isConnecting = true;
        root.connectingMac = mac;
        root.connectingName = name || mac;
        actionProc.command = [root.btScript, action, mac, name || mac];
        actionProc.running = true;
        actionWatchdog.restart();
    }

    function startScan() {
        if (root.busy || !root.isPowered) return;
        root.actionError = "";
        root.nearbyDevices = [];
        root.hasScanned = false;
        root.isScanning = true;
        scanProc.running = true;
        scanWatchdog.restart();
    }

    function startToggle() {
        if (root.busy) return;
        root.actionError = "";
        root.toggleResultHandled = false;
        toggleProc.command = [root.btScript, "toggle"];
        toggleProc.running = true;
    }

    onActivePopupIdChanged: {
        if (activePopupId === "bluetooth") {
            refreshStatus();
        } else {
            root.expandedMac = "";
            root.hoverPinned = false;
        }
    }

    // Pill text (transient connecting target; connected name only while popup is open)
    property string pillText: {
        if (root.isConnecting && root.connectingName !== "") return root.connectingName;
        if (root.activePopupId === "bluetooth" && root.isConnected)
            return root.connectedCount > 1 ? (root.connectedCount + " devices") : root.connectedName;
        return "";
    }

    // Lucide Bluetooth vector icon
    property string iconDataUri: {
        let col = theme.urlColor(root.activePopupId === "bluetooth" ? "#ffffff" : (root.isPowered ? theme.blueLight : theme.textSub));
        let op = !root.isPowered ? "0.55" : "1.0";
        let dot = root.isConnected ? "<circle cx='18.5' cy='12' r='1.7' fill='" + col + "' stroke='none'/>" : "";
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
               "<path d='M6.5 6.5 L17.5 17.5 L12 23 L12 1 L17.5 6.5 L6.5 17.5' stroke='" + col + "' stroke-width='2.0' stroke-linecap='round' stroke-linejoin='round' stroke-opacity='" + op + "'/>" +
               dot + "</svg>";
    }

    // Status fetcher
    Process {
        id: btProc
        command: [root.btScript, "status-json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim();
                if (!out) return;
                try {
                    let data = JSON.parse(out);
                    root.isPowered = !!data.powered;
                    root.isAvailable = data.available !== undefined ? !!data.available : true;
                    root.isRfkillBlocked = !!data.rfkill_blocked;
                    root.adapterName = data.adapter_name || "";
                    root.adapterMac = data.adapter_mac || "";
                    root.isConnected = !!data.connected;
                    root.connectedName = data.connected_name || "";
                    root.connectedMac = data.connected_mac || "";
                    root.connectedCount = data.connected_count || 0;
                    root.statusError = data.error || "";
                    root.pairedDevices = (data.devices || []).sort((a, b) => Number(b.connected) - Number(a.connected) || a.name.localeCompare(b.name));
                    if (root.expandedMac !== "" && !root.visibleDevices.some(d => d.mac === root.expandedMac)) root.expandedMac = "";

                    root.connectedBattery = -1;
                    root.connectedType = "generic";
                    if (root.isConnected) {
                        for (let d of root.pairedDevices) {
                            if (d.connected && (d.mac === root.connectedMac || d.name === root.connectedName)) {
                                root.connectedMac = d.mac;
                                root.connectedType = d.type || "generic";
                                if (d.battery >= 0) root.connectedBattery = d.battery;
                                break;
                            }
                        }
                    }
                    if (!root.isPowered) {
                        root.nearbyDevices = [];
                        root.hasScanned = false;
                    }
                } catch (e) {
                    root.statusError = "Could not parse Bluetooth status.";
                }
            }
        }
    }

    // Refresh periodically
    Timer {
        interval: root.activePopupId === "bluetooth" ? 5000 : 15000
        running: true
        repeat: true
        onTriggered: root.refreshStatus()
    }

    // Toggle power process
    Process {
        id: toggleProc
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text.trim();
                if (!raw) return;
                try {
                    let res = JSON.parse(raw);
                    root.toggleResultHandled = true;
                    if (!res.ok) {
                        root.actionError = res.error || "Could not change Bluetooth power state.";
                    } else {
                        root.actionError = "";
                    }
                } catch (e) {}
            }
        }
        onExited: (exitCode) => {
            if (!root.toggleResultHandled && exitCode !== 0) {
                root.actionError = "Could not toggle Bluetooth adapter.";
            }
            root.refreshStatus();
            postActionTimer.restart();
        }
    }

    // Device connect / disconnect / pair / remove process
    Process {
        id: actionProc
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text.trim();
                if (!raw) return;
                try {
                    let res = JSON.parse(raw);
                    root.actionResultHandled = true;
                    if (res.ok) {
                        root.actionError = "";
                        if (root.pendingAction === "pair" || root.pendingAction === "remove") {
                            root.nearbyDevices = root.nearbyDevices.filter(d => d.mac !== root.connectingMac);
                        }
                    } else {
                        root.actionError = res.error || ("Could not " + root.pendingAction + " " + root.connectingName + ".");
                    }
                } catch (e) {}
            }
        }
        onExited: (exitCode) => {
            actionWatchdog.stop();
            if (!root.actionResultHandled && exitCode !== 0) {
                root.actionError = root.pendingAction === "pair"
                    ? "Could not pair. Put the device in pairing mode and try again."
                    : "Could not " + root.pendingAction + " " + root.connectingName + ".";
            }
            root.isConnecting = false;
            root.connectingMac = "";
            root.connectingName = "";
            root.pendingAction = "";
            root.refreshStatus();
            postActionTimer.restart();
        }
    }

    // Watchdog so a hung bluetoothctl call can never lock the UI
    Timer {
        id: actionWatchdog
        interval: 25000
        repeat: false
        onTriggered: {
            if (root.isConnecting) {
                actionProc.running = false;
                root.actionError = "Bluetooth request timed out. Check the device and try again.";
                root.isConnecting = false;
                root.connectingMac = "";
                root.connectingName = "";
                root.pendingAction = "";
                root.refreshStatus();
            }
        }
    }

    // Nearby scan process
    Process {
        id: scanProc
        command: [root.btScript, "scan-json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text.trim();
                if (!raw) return;
                try {
                    let parsed = JSON.parse(raw);
                    if (Array.isArray(parsed)) {
                        root.nearbyDevices = parsed;
                        root.hasScanned = true;
                    } else {
                        if (parsed.ok) {
                            root.nearbyDevices = parsed.devices || [];
                            root.hasScanned = true;
                            root.actionError = "";
                        } else {
                            root.actionError = parsed.error || "Could not scan for nearby devices.";
                        }
                    }
                } catch (e) {
                    root.actionError = "Could not read scan results.";
                }
            }
        }
        onExited: (exitCode) => {
            scanWatchdog.stop();
            root.isScanning = false;
            if (exitCode !== 0 && root.actionError === "") {
                root.actionError = "Could not search for nearby devices.";
            }
            root.refreshStatus();
        }
    }

    Timer {
        id: scanWatchdog
        interval: 15000
        repeat: false
        onTriggered: {
            if (root.isScanning) {
                scanProc.running = false;
                root.isScanning = false;
                root.actionError = "Device scan timed out. Try scanning again.";
            }
        }
    }

    Timer {
        id: postActionTimer
        interval: 1200
        onTriggered: root.refreshStatus()
    }

    Timer {
        id: copyFeedbackTimer
        interval: 1600
        onTriggered: root.copiedMac = ""
    }

    BarPill {
        id: pill
        iconSource: root.iconDataUri
        text: root.pillText
        subText: root.isConnecting
                 ? "…"
                 : (root.isConnected && root.connectedBattery >= 0 ? (root.connectedBattery + "%") : "")
        showText: root.activePopupId === "bluetooth" || root.isConnecting
        pulsingIcon: root.isConnecting || root.isScanning
        customPadding: root.pillText !== "" ? 10 : 8
        accentColor: theme.blue
        active: root.activePopupId === "bluetooth"

        onClicked: {
            if (root.activePopupId === "bluetooth" && !root.hoverPinned) { root.hoverPinned = true; return; }
            root.hoverPinned = root.activePopupId !== "bluetooth";
            root.togglePopup("bluetooth");
            root.refreshStatus();
        }
        onEntered: { hoverClose.stop(); if (root.activePopupId !== "bluetooth") { root.hoverPinned = false; root.togglePopup("bluetooth"); root.refreshStatus(); } }
        onExited: hoverClose.restart()
    }

    PopupWindow {
        id: popup
        anchor.window: root.parentWindow
        anchor.item: pill
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 8
        visible: root.popupOpen || root.popupOutro
        implicitWidth: 320
        implicitHeight: cardLayout.implicitHeight + 36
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
            anchors.topMargin: 8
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
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: root.isRetro ? 0 : 14
                anchors.bottomMargin: 14
                spacing: 10

                // 0. Retro iOS 6 Navigation Bar
                Item {
                    visible: root.isRetro
                    width: parent.width
                    height: 44

                    Text {
                        anchors.centerIn: parent
                        text: "Bluetooth"
                        color: "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }

                    RetroMetalButton {
                        visible: root.isPowered
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 54
                        height: 26
                        isRetro: true
                        isLight: theme.isLight
                        hovered: retroBtScanMa.containsMouse
                        pressed: retroBtScanMa.pressed
                        retroRadius: 6

                        Text {
                            anchors.centerIn: parent
                            text: root.isScanning ? "..." : "Scan"
                            color: "#ffffff"
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: retroBtScanMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !root.busy
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.startScan()
                        }
                    }
                }

                // 0b. Retro iOS 6 Grouped Bluetooth Toggle Row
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
                        anchors.rightMargin: 10

                        Text {
                            Layout.fillWidth: true
                            text: "Bluetooth"
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }

                        RetroSwitch {
                            checked: root.isPowered
                            busy: root.busy
                            onToggled: root.startToggle()
                        }
                    }
                }

                // 1. Glass Header (matches WifiWidget & BatteryWidget)
                RowLayout {
                    visible: !root.isRetro
                    width: parent.width
                    spacing: 10

                    Image {
                        source: root.iconDataUri
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        Layout.alignment: Qt.AlignVCenter
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: root.isConnected && root.connectedName !== "" ? root.connectedName : "Bluetooth"
                                color: root.isRetro ? "#ffffff" : theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            // Battery pill badge (only shown when the device reports battery)
                            Rectangle {
                                visible: root.isConnected && root.connectedBattery >= 0
                                Layout.preferredWidth: statusBadgeTxt.implicitWidth + 8
                                Layout.preferredHeight: 16
                                radius: 4
                                color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.20)
                                border.color: theme.blue
                                border.width: 1

                                Text {
                                    id: statusBadgeTxt
                                    anchors.centerIn: parent
                                    text: root.connectedBattery + "%"
                                    color: theme.blueLight
                                    font.family: theme.fontFamily
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: toggleProc.running ? "Updating Bluetooth…"
                                : root.isConnecting ? ((root.pendingAction === "pair" ? "Pairing " : root.pendingAction === "disconnect" ? "Disconnecting " : root.pendingAction === "remove" ? "Removing " : "Connecting ") + root.connectingName + "…")
                                : root.isScanning ? "Scanning for nearby devices…"
                                : !root.isPowered ? "Adapter Disabled"
                                : root.isConnected ? ("Connected  ·  " + root.connectedCount + (root.connectedCount === 1 ? " device" : " devices"))
                                : (root.pairedDevices.length > 0 ? ("Ready  ·  " + root.pairedDevices.length + " paired") : "Not connected")
                            color: (root.isConnected || root.isConnecting || root.isScanning) ? theme.blueLight : theme.textMuted
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }

                    // Quick Disconnect icon button (only when connected, matches Wi-Fi header)
                    RetroMetalButton {
                        visible: root.isConnected && root.connectedMac !== ""
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: discMa.containsMouse
                        pressed: discMa.pressed
                        retroRadius: 13
                        flatColor: discMa.containsMouse ? theme.surfaceHover : theme.surface
                        flatBorder: discMa.containsMouse ? theme.red : theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: "󰂲"
                            font.family: "GeistMono Nerd Font Propo"
                            font.pixelSize: 12
                            color: discMa.containsMouse ? theme.red : theme.textMuted
                        }

                        MouseArea {
                            id: discMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !root.busy
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.startDeviceAction("disconnect", root.connectedMac, root.connectedName)
                        }
                    }

                    // Scan / Refresh icon button (matches Wi-Fi rescan button)
                    RetroMetalButton {
                        visible: root.isPowered
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: scanIconMa.containsMouse
                        pressed: scanIconMa.pressed
                        retroRadius: 13
                        flatColor: scanIconMa.containsMouse ? theme.surfaceHover : theme.surface
                        flatBorder: theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: "󰑐"
                            font.family: "GeistMono Nerd Font Propo"
                            font.pixelSize: 13
                            color: root.isScanning ? theme.blue : theme.textMuted
                            rotation: root.isScanning ? 360 : 0
                            Behavior on rotation { NumberAnimation { duration: 600 } }
                        }

                        MouseArea {
                            id: scanIconMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !root.busy
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.startScan()
                        }
                    }
                }

                // 2. Active Device Battery Meter (iOS 6 glossy segmented in Retro)
                RetroBatteryMeter {
                    visible: root.isConnected && root.connectedBattery >= 0
                    width: parent.width
                    value: root.connectedBattery
                    isRetro: root.isRetro
                    isLight: theme.isLight
                    flatTrackColor: theme.surface
                    flatFillStart: root.connectedBattery <= 15 ? theme.red : theme.blueDeep
                    flatFillEnd: root.connectedBattery <= 15 ? theme.red : (root.connectedBattery <= 30 ? theme.peach : theme.blue)
                }

                // 3. Connected Device Telemetry Card — grouped iOS 6 table in Retro
                Rectangle {
                    id: activeCard
                    visible: root.isConnected
                    width: parent.width
                    height: activeDetailsCol.implicitHeight + (root.isRetro ? 2 : 18)
                    radius: root.isRetro ? 10 : theme.radiusSmall
                    color: root.isRetro ? (theme.isLight ? "#ffffff" : "#151e2b") : theme.surface
                    border.color: root.isRetro ? (theme.isLight ? "#b9c2ce" : "#243244") : theme.borderSubtle
                    border.width: 1
                    clip: true

                    readonly property color divCol: theme.isLight ? "#e2e6ec" : "#233042"

                    Column {
                        id: activeDetailsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: root.isRetro ? 1 : 10
                        spacing: root.isRetro ? 0 : 6

                        RowLayout {
                            width: parent.width
                            height: root.isRetro ? 32 : implicitHeight
                            spacing: 8
                            Text {
                                Layout.leftMargin: root.isRetro ? 11 : 0
                                text: "Device Type:"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: root.isRetro ? 12 : 11
                                font.weight: root.isRetro ? Font.Medium : Font.Normal
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.rightMargin: root.isRetro ? 11 : 0
                                horizontalAlignment: Text.AlignRight
                                text: root.deviceTypeLabel(root.connectedType)
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: root.isRetro ? 12 : 11
                                font.weight: root.isRetro ? Font.DemiBold : Font.Medium
                            }
                        }

                        Rectangle {
                            visible: root.isRetro && (batRow.visible || macRowWrap.visible)
                            width: parent.width
                            height: 1
                            color: activeCard.divCol
                        }

                        RowLayout {
                            id: batRow
                            visible: root.connectedBattery >= 0
                            width: parent.width
                            height: root.isRetro ? 32 : implicitHeight
                            spacing: 8
                            Text {
                                Layout.leftMargin: root.isRetro ? 11 : 0
                                text: "Battery:"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: root.isRetro ? 12 : 11
                                font.weight: root.isRetro ? Font.Medium : Font.Normal
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.rightMargin: root.isRetro ? 11 : 0
                                horizontalAlignment: Text.AlignRight
                                text: root.connectedBattery + "%"
                                color: root.connectedBattery <= 15 ? theme.red : (root.connectedBattery <= 30 ? theme.peach : (root.isRetro ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.blueLight))
                                font.family: theme.fontFamily
                                font.pixelSize: root.isRetro ? 12 : 11
                                font.weight: Font.DemiBold
                            }
                        }

                        Rectangle {
                            visible: root.isRetro && macRowWrap.visible
                            width: parent.width
                            height: 1
                            color: activeCard.divCol
                        }

                        // MAC Address with Click-to-Copy (matches Wi-Fi IPv4 copy)
                        RowLayout {
                            id: macRowWrap
                            visible: root.connectedMac !== ""
                            width: parent.width
                            height: root.isRetro ? 32 : implicitHeight
                            spacing: 8
                            Text {
                                Layout.leftMargin: root.isRetro ? 11 : 0
                                text: "Address:"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: root.isRetro ? 12 : 11
                                font.weight: root.isRetro ? Font.Medium : Font.Normal
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: macRow.implicitWidth + 10
                                Layout.preferredHeight: 18
                                Layout.rightMargin: root.isRetro ? 11 : 0
                                radius: 4
                                color: copyMacMa.containsMouse ? theme.surfaceHover : "transparent"

                                Row {
                                    id: macRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        text: root.copiedMac === root.connectedMac ? "Copied!" : root.connectedMac
                                        color: root.copiedMac === root.connectedMac ? theme.green : theme.text
                                        font.family: theme.fontFamily
                                        font.pixelSize: root.isRetro ? 12 : 11
                                        font.weight: Font.Medium
                                    }
                                    Text {
                                        visible: root.copiedMac !== root.connectedMac
                                        text: "󰅍"
                                        font.family: "GeistMono Nerd Font Propo"
                                        font.pixelSize: 10
                                        color: theme.textDim
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: copyMacMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.connectedMac !== "") {
                                            Quickshell.execDetached(["wl-copy", "--", root.connectedMac]);
                                            root.copiedMac = root.connectedMac;
                                            copyFeedbackTimer.restart();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 4. Styled Error Feedback Banner (dismissible)
                Rectangle {
                    visible: root.activeError !== ""
                    width: parent.width
                    height: errLayout.implicitHeight + 12
                    radius: theme.radiusSmall
                    color: Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.14)
                    border.color: Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.45)
                    border.width: 1

                    RowLayout {
                        id: errLayout
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: 8
                        spacing: 6

                        Text {
                            text: "󰀪"
                            font.family: "GeistMono Nerd Font Propo"
                            font.pixelSize: 12
                            color: theme.red
                            Layout.alignment: Qt.AlignTop
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.activeError
                            wrapMode: Text.WordWrap
                            color: theme.red
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                        }

                        Text {
                            visible: root.actionError !== ""
                            text: "󰅖"
                            font.family: "GeistMono Nerd Font Propo"
                            font.pixelSize: 11
                            color: dismissErrMa.containsMouse ? theme.text : theme.red
                            Layout.alignment: Qt.AlignTop

                            MouseArea {
                                id: dismissErrMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.actionError = ""
                            }
                        }
                    }
                }

                // 5. Paired & Nearby Devices List (matches WifiWidget Nearby Networks)
                Column {
                    visible: root.isPowered && root.visibleDevices.length > 0
                    width: parent.width
                    spacing: 6

                    RowLayout {
                        width: parent.width
                        Text {
                            Layout.fillWidth: true
                            text: root.isRetro ? "Devices" : (root.hasScanned ? "Paired & Nearby Devices" : "Paired Devices")
                            color: root.isRetro ? (theme.isLight ? "#4c566c" : "#8fa1b5") : theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: root.isRetro ? 12 : 11
                            font.weight: root.isRetro ? Font.Bold : Font.DemiBold
                        }
                        Text {
                            visible: !root.isRetro
                            text: root.visibleDevices.length
                            color: theme.textMuted
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    Rectangle {
                        width: parent.width
                        implicitHeight: deviceScroll.height
                        radius: root.isRetro ? 10 : 8
                        color: root.isRetro ? (theme.isLight ? "#ffffff" : "#151e2b") : "transparent"
                        border.color: root.isRetro ? (theme.isLight ? "#b9c2ce" : "#243244") : "transparent"
                        border.width: root.isRetro ? 1 : 0
                        clip: true

                        ScrollView {
                            id: deviceScroll
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            height: Math.min(deviceList.implicitHeight, 210)
                            contentWidth: availableWidth
                            clip: true
                            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                        Column {
                            id: deviceList
                            width: parent.width
                            spacing: root.isRetro ? 0 : 4

                            Repeater {
                                model: root.visibleDevices
                                delegate: Column {
                                    id: deviceCell
                                    required property var modelData
                                    required property int index
                                    readonly property bool pending: root.isConnecting && root.connectingMac === modelData.mac
                                    readonly property bool isExp: root.expandedMac === modelData.mac
                                    width: deviceList.width
                                    spacing: 0

                                    Rectangle {
                                        id: deviceRow
                                        width: deviceCell.width
                                        height: root.isRetro ? 42 : 40
                                        radius: root.isRetro ? 0 : 7
                                        color: rowHover.containsMouse
                                               ? (root.isRetro ? (theme.isLight ? "#eef2f8" : "#1d293a") : theme.surfaceHover)
                                               : (deviceCell.modelData.connected && !root.isRetro ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.12) : "transparent")
                                        border.color: (!root.isRetro && (deviceCell.modelData.connected || deviceCell.pending)) ? theme.blueDeep : "transparent"
                                        border.width: root.isRetro ? 0 : 1

                                        Rectangle {
                                            visible: root.isRetro && deviceCell.index > 0
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: 1
                                            color: theme.isLight ? "#e2e6ec" : "#233042"
                                        }

                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        MouseArea {
                                            id: rowHover
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.expandedMac = (root.expandedMac === deviceCell.modelData.mac) ? "" : deviceCell.modelData.mac;
                                            }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: root.isRetro ? 10 : 8
                                            anchors.rightMargin: root.isRetro ? 10 : 8
                                            spacing: 8

                                            Text {
                                                visible: root.isRetro && deviceCell.modelData.connected
                                                text: "✓"
                                                color: theme.isLight ? "#324f85" : "#60a5fa"
                                                font.family: theme.fontFamily
                                                font.pixelSize: 13
                                                font.weight: Font.Bold
                                            }

                                            Text {
                                                text: root.deviceIcon(deviceCell.modelData.type)
                                                font.family: "GeistMono Nerd Font Propo"
                                                font.pixelSize: 14
                                                color: deviceCell.modelData.connected
                                                       ? (root.isRetro ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.blueLight)
                                                       : theme.textMuted
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: deviceCell.modelData.name
                                                    elide: Text.ElideRight
                                                    color: deviceCell.modelData.connected
                                                           ? (root.isRetro ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.blueLight)
                                                           : theme.text
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: root.isRetro ? 12 : 11
                                                    font.weight: deviceCell.modelData.connected ? Font.Bold : Font.Medium
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: deviceCell.pending
                                                          ? (root.pendingAction === "pair" ? "Pairing…" : root.pendingAction === "disconnect" ? "Disconnecting…" : root.pendingAction === "remove" ? "Removing…" : "Connecting…")
                                                          : deviceCell.modelData.connected
                                                          ? ("Connected" + (deviceCell.modelData.battery >= 0 ? "  ·  " + deviceCell.modelData.battery + "%" : ""))
                                                          : deviceCell.modelData.discovered
                                                          ? "Nearby"
                                                          : "Paired"
                                                    elide: Text.ElideRight
                                                    color: deviceCell.pending ? (root.isRetro ? theme.textSub : theme.blueLight) : theme.textDim
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: 9
                                                }
                                            }

                                            Text {
                                                visible: !deviceCell.pending
                                                text: ">"
                                                rotation: deviceCell.isExp ? 90 : 0
                                                Behavior on rotation { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                                color: root.isRetro ? (theme.isLight ? "#9aa5b4" : "#64748b") : theme.textDim
                                                font.family: theme.fontFamily
                                                font.pixelSize: 12
                                                font.weight: Font.Bold
                                            }
                                        }
                                    }

                                    // Expanded device details dropdown
                                    Rectangle {
                                        width: deviceCell.width
                                        height: deviceCell.isExp ? devDetailsCol.implicitHeight + 16 : 0
                                        clip: true
                                        color: root.isRetro ? (theme.isLight ? "#f4f7fb" : "#0e1520") : theme.surface

                                        Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: 1
                                            color: root.isRetro ? (theme.isLight ? "#e2e6ec" : "#233042") : theme.borderSubtle
                                        }

                                        Column {
                                            id: devDetailsCol
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.margins: 10
                                            spacing: 6

                                            Repeater {
                                                model: [
                                                    { label: "Type:",    value: root.deviceTypeLabel(deviceCell.modelData.type) },
                                                    { label: "Status:",  value: deviceCell.pending ? "Working…" : deviceCell.modelData.connected ? "Connected" : deviceCell.modelData.discovered ? "Nearby" : "Paired" },
                                                    { label: "Trusted:", value: deviceCell.modelData.trusted ? "Yes" : "No" },
                                                    { label: "Battery:", value: deviceCell.modelData.battery >= 0 ? deviceCell.modelData.battery + "%" : "" }
                                                ]
                                                delegate: RowLayout {
                                                    required property var modelData
                                                    visible: modelData.value !== ""
                                                    width: devDetailsCol.width
                                                    spacing: 8
                                                    Text {
                                                        text: modelData.label
                                                        color: theme.textSub
                                                        font.family: theme.fontFamily
                                                        font.pixelSize: root.isRetro ? 12 : 11
                                                        font.weight: root.isRetro ? Font.Medium : Font.Normal
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        horizontalAlignment: Text.AlignRight
                                                        text: modelData.value
                                                        color: theme.text
                                                        font.family: theme.fontFamily
                                                        font.pixelSize: root.isRetro ? 12 : 11
                                                        font.weight: root.isRetro ? Font.DemiBold : Font.Medium
                                                    }
                                                }
                                            }

                                            // Address with click-to-copy
                                            RowLayout {
                                                width: devDetailsCol.width
                                                spacing: 8
                                                Text {
                                                    text: "Address:"
                                                    color: theme.textSub
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: root.isRetro ? 12 : 11
                                                    font.weight: root.isRetro ? Font.Medium : Font.Normal
                                                }
                                                Item { Layout.fillWidth: true }
                                                Rectangle {
                                                    Layout.preferredWidth: devMacRow.implicitWidth + 10
                                                    Layout.preferredHeight: 18
                                                    radius: 4
                                                    color: copyDevMacMa.containsMouse ? theme.surfaceHover : "transparent"
                                                    Row {
                                                        id: devMacRow
                                                        anchors.centerIn: parent
                                                        spacing: 4
                                                        Text {
                                                            text: root.copiedMac === deviceCell.modelData.mac ? "Copied!" : deviceCell.modelData.mac
                                                            color: root.copiedMac === deviceCell.modelData.mac ? theme.green : theme.text
                                                            font.family: theme.fontFamily
                                                            font.pixelSize: root.isRetro ? 12 : 11
                                                            font.weight: Font.Medium
                                                        }
                                                        Text {
                                                            visible: root.copiedMac !== deviceCell.modelData.mac
                                                            text: "󰅍"
                                                            font.family: "GeistMono Nerd Font Propo"
                                                            font.pixelSize: 10
                                                            color: theme.textDim
                                                            anchors.verticalCenter: parent.verticalCenter
                                                        }
                                                    }
                                                    MouseArea {
                                                        id: copyDevMacMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            Quickshell.execDetached(["wl-copy", "--", deviceCell.modelData.mac]);
                                                            root.copiedMac = deviceCell.modelData.mac;
                                                            copyFeedbackTimer.restart();
                                                        }
                                                    }
                                                }
                                            }

                                            // Action buttons
                                            RowLayout {
                                                width: devDetailsCol.width
                                                spacing: 8

                                                RetroMetalButton {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 26
                                                    isRetro: root.isRetro
                                                    isLight: theme.isLight
                                                    hovered: actMa.containsMouse
                                                    pressed: actMa.pressed
                                                    retroRadius: 6
                                                    flatColor: actMa.containsMouse ? theme.surfaceHover : theme.surface
                                                    flatBorder: actMa.containsMouse ? theme.blue : theme.blueDeep
                                                    flatRadius: 7

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: deviceCell.modelData.discovered
                                                              ? "Pair"
                                                              : (deviceCell.modelData.connected ? "Disconnect" : "Connect")
                                                        color: root.isRetro ? theme.text : theme.blueLight
                                                        font.family: theme.fontFamily
                                                        font.pixelSize: 11
                                                        font.weight: Font.DemiBold
                                                    }

                                                    MouseArea {
                                                        id: actMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        enabled: !root.busy
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            let act = deviceCell.modelData.discovered
                                                                ? "pair"
                                                                : (deviceCell.modelData.connected ? "disconnect" : "connect");
                                                            root.startDeviceAction(act, deviceCell.modelData.mac, deviceCell.modelData.name);
                                                        }
                                                    }
                                                }

                                                RetroMetalButton {
                                                    visible: !deviceCell.modelData.discovered
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 26
                                                    isRetro: root.isRetro
                                                    isLight: theme.isLight
                                                    danger: true
                                                    accentEdge: "#8c2b21"
                                                    hovered: unpairMa.containsMouse
                                                    pressed: unpairMa.pressed
                                                    retroRadius: 6
                                                    flatColor: unpairMa.containsMouse ? Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.22) : Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.14)
                                                    flatBorder: Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.45)
                                                    flatRadius: 7

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "Unpair"
                                                        color: root.isRetro ? "#ffffff" : theme.red
                                                        font.family: theme.fontFamily
                                                        font.pixelSize: 11
                                                        font.weight: Font.DemiBold
                                                    }

                                                    MouseArea {
                                                        id: unpairMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        enabled: !root.busy
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            root.expandedMac = "";
                                                            root.startDeviceAction("remove", deviceCell.modelData.mac, deviceCell.modelData.name);
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        }
                    }
                }

                // 6. Empty / Off State Card — grouped iOS 6 style in Retro
                Rectangle {
                    visible: !root.isPowered || root.visibleDevices.length === 0
                    width: parent.width
                    height: emptyText.implicitHeight + (root.isRetro ? 24 : 20)
                    radius: root.isRetro ? 10 : theme.radiusSmall
                    color: root.isRetro ? (theme.isLight ? "#ffffff" : "#151e2b") : theme.surface
                    border.color: root.isRetro ? (theme.isLight ? "#b9c2ce" : "#243244") : theme.borderSubtle
                    border.width: 1

                    Text {
                        id: emptyText
                        anchors.centerIn: parent
                        width: parent.width - 20
                        text: !root.isPowered
                              ? "Bluetooth is off. Turn it on to connect or pair devices."
                              : root.isScanning
                              ? "Searching for nearby Bluetooth devices…"
                              : "No paired devices yet. Put your device in pairing mode and scan."
                        wrapMode: Text.WordWrap
                        color: theme.textMuted
                        font.family: theme.fontFamily
                        font.pixelSize: root.isRetro ? 12 : 11
                        font.weight: root.isRetro ? Font.Medium : Font.Normal
                    }
                }

                // 7. Scan status hint
                Text {
                    visible: root.isPowered && root.hasScanned && !root.isScanning && root.nearbyDevices.filter(d => !root.pairedDevices.some(p => p.mac === d.mac)).length === 0
                    width: parent.width
                    text: "No new nearby devices found. Enable pairing mode and scan again."
                    wrapMode: Text.WordWrap
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 10
                }

                // 8. Footer Action Buttons (matches WifiWidget exactly)
                Row {
                    width: parent.width
                    spacing: 8

                    // Manage Bluetooth (Full Width)
                    RetroMetalButton {
                        width: parent.width
                        height: 28
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: manageMouse.containsMouse
                        pressed: manageMouse.pressed
                        flatColor: manageMouse.containsMouse ? theme.surfaceHover : theme.surface
                        flatBorder: manageMouse.containsMouse ? theme.blue : theme.blueDeep
                        flatRadius: theme.radiusSmall

                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: "Manage BT"
                            color: root.isRetro ? theme.text : theme.blueLight
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: manageMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.actionError = "";
                                root.togglePopup("");
                                Quickshell.execDetached([root.btScript, "menu"]);
                            }
                        }
                    }
                }
            }
        }
    }
}
