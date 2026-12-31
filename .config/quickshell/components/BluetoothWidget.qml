import QtQuick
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
            if (!popupHover.hovered && !root.hoverPinned && root.activePopupId === "bluetooth")
                root.togglePopup("bluetooth");
        }
    }

    // Popup outro: keep the surface mapped ~450ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "bluetooth"
    property bool popupOutro: false
    onPopupOpenChanged: if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false

    PopupPalette {
        id: skin
        isRetro: root.isRetro
        isLight: theme.isLight
        accent: root.isRetro ? (theme.isLight ? "#4c70a1" : "#6e93c2") : theme.blueLight
    }

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    readonly property string btScript: Quickshell.env("HOME") + "/.local/bin/hypr-bluetooth"

    // Telemetry state from hypr-bluetooth status-json
    property bool isPowered: false
    property bool isConnected: false
    property string connectedName: ""
    property string connectedMac: ""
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
    property string iconDataUri: root.iconUri(root.activePopupId === "bluetooth" ? "#ffffff" : (root.isPowered ? theme.blueLight : theme.textSub))

    function iconUri(color) {
        let col = theme.urlColor(color);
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
                    root.isConnected = !!data.connected;
                    root.connectedName = data.connected_name || "";
                    root.connectedMac = data.connected_mac || "";
                    root.connectedCount = data.connected_count || 0;
                    root.statusError = data.error || "";
                    root.pairedDevices = (data.devices || []).sort((a, b) => Number(b.connected) - Number(a.connected) || a.name.localeCompare(b.name));
                    if (root.expandedMac !== "" && !root.visibleDevices.some(d => d.mac === root.expandedMac)) root.expandedMac = "";

                    root.connectedBattery = -1;
                    if (root.isConnected) {
                        for (let d of root.pairedDevices) {
                            if (d.connected && (d.mac === root.connectedMac || d.name === root.connectedName)) {
                                root.connectedMac = d.mac;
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
                        text: "Bluetooth"
                        color: "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }
                }

                PopupHeader {
                    width: parent.width
                    card: skin
                    icon: root.iconUri("#ffffff")
                    tint: root.isPowered ? "#0a84ff" : "#6b7280"
                    title: root.isConnected && root.connectedName !== "" ? root.connectedName : "Bluetooth"
                    navTitle: "Bluetooth"
                    subtitle: toggleProc.running ? "Updating…"
                              : root.isConnecting ? (root.pendingAction === "pair" ? "Pairing " : root.pendingAction === "disconnect" ? "Disconnecting " : root.pendingAction === "remove" ? "Removing " : "Connecting to ") + root.connectingName + "…"
                              : root.isScanning ? "Scanning…"
                              : !root.isPowered ? "Off"
                              : root.isConnected ? "Connected" + (root.connectedBattery >= 0 ? ", " + root.connectedBattery + "%" : "")
                              : "Not connected"

                    RetroSwitch {
                        visible: root.isRetro
                        checked: root.isPowered
                        busy: root.busy
                        onToggled: root.startToggle()
                    }
                    PopupSwitch {
                        visible: !root.isRetro
                        card: skin
                        tint: "#0a84ff"
                        checked: root.isPowered
                        busy: root.busy
                        onToggled: root.startToggle()
                    }
                }

                Text {
                    visible: root.activeError !== ""
                    width: parent.width
                    text: root.activeError
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: skin.danger
                    font.family: skin.fontFamily
                    font.pixelSize: 12

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.actionError = ""
                    }
                }

                PopupGroup {
                    visible: root.isPowered && root.visibleDevices.length > 0
                    width: parent.width
                    card: skin
                    title: "Devices"

                    Flickable {
                        width: parent.width
                        // The open device gets its own room on top of the five rows
                        height: Math.min(contentHeight, 5 * 30 + (root.expandedMac !== "" ? 40 : 0))
                        contentHeight: deviceList.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: deviceList
                            width: parent.width

                            Repeater {
                                // A count, so a poll updates the rows instead of rebuilding them
                                model: root.visibleDevices.length

                                delegate: Column {
                                    id: device
                                    required property int index
                                    readonly property var info: root.visibleDevices[index] ?? ({ mac: "", name: "", type: "", battery: -1 })
                                    readonly property bool pending: root.isConnecting && root.connectingMac === info.mac
                                    readonly property bool expanded: root.expandedMac === info.mac
                                    width: deviceList.width

                                    PopupRow {
                                        width: parent.width
                                        card: skin
                                        divided: device.index > 0
                                        glyph: root.deviceIcon(device.info.type)
                                        label: device.info.name
                                        value: device.pending
                                               ? (root.pendingAction === "pair" ? "Pairing…" : root.pendingAction === "disconnect" ? "Disconnecting…" : root.pendingAction === "remove" ? "Removing…" : "Connecting…")
                                               : device.info.connected
                                               ? (device.info.battery >= 0 ? device.info.battery + "%" : "Connected")
                                               : device.info.discovered ? "New" : ""
                                        muted: !device.pending && !device.info.connected
                                        clickable: true
                                        onClicked: root.expandedMac = device.expanded ? "" : device.info.mac
                                    }

                                    Column {
                                        visible: device.expanded
                                        width: parent.width

                                        Row {
                                            x: 24
                                            spacing: 16

                                            PopupLink {
                                                card: skin
                                                text: device.info.discovered ? "Pair" : (device.info.connected ? "Disconnect" : "Connect")
                                                enabled: !root.busy
                                                onClicked: {
                                                    let act = device.info.discovered ? "pair" : (device.info.connected ? "disconnect" : "connect");
                                                    root.startDeviceAction(act, device.info.mac, device.info.name);
                                                }
                                            }
                                            PopupLink {
                                                visible: !device.info.discovered
                                                card: skin
                                                danger: true
                                                text: "Forget"
                                                enabled: !root.busy
                                                onClicked: {
                                                    root.expandedMac = "";
                                                    root.startDeviceAction("remove", device.info.mac, device.info.name);
                                                }
                                            }
                                        }

                                        Text {
                                            x: 24
                                            height: 18
                                            text: root.copiedMac === device.info.mac ? "Copied" : device.info.mac
                                            color: skin.inkMuted
                                            font.family: skin.fontFamily
                                            font.pixelSize: 11

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Quickshell.execDetached(["wl-copy", "--", device.info.mac]);
                                                    root.copiedMac = device.info.mac;
                                                    copyFeedbackTimer.restart();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: !root.isPowered || root.visibleDevices.length === 0
                    width: parent.width
                    text: !root.isPowered
                          ? "Turn Bluetooth on to connect devices."
                          : root.isScanning
                          ? "Searching for nearby devices…"
                          : (root.hasScanned ? "No new devices found." : "Put your device in pairing mode and scan.")
                    wrapMode: Text.WordWrap
                    color: skin.inkMuted
                    font.family: skin.fontFamily
                    font.pixelSize: 12
                }

                Text {
                    visible: root.isPowered && root.visibleDevices.length > 0 && root.hasScanned && !root.isScanning && root.nearbyDevices.filter(d => !root.pairedDevices.some(p => p.mac === d.mac)).length === 0
                    width: parent.width
                    text: "No new devices found."
                    color: skin.inkMuted
                    font.family: skin.fontFamily
                    font.pixelSize: 12
                }

                Row {
                    width: parent.width
                    spacing: 8

                    PopupButton {
                        visible: root.isPowered
                        card: skin
                        label: root.isScanning ? "Scanning…" : "Scan"
                        enabled: !root.busy
                        onClicked: root.startScan()
                    }
                    PopupButton {
                        card: skin
                        label: "Settings"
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
