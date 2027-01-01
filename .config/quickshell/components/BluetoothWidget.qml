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
    property var telemetryService: null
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
    property bool _reportedPopupOpen: false
    onPopupOpenChanged: {
        if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
        if (root.telemetryService && root.popupOpen !== root._reportedPopupOpen) {
            root._reportedPopupOpen = root.popupOpen;
            root.telemetryService.setPopupOpen("bluetooth", root.popupOpen);
        }
    }
    Component.onDestruction: {
        if (root.telemetryService && root._reportedPopupOpen) {
            root._reportedPopupOpen = false;
            root.telemetryService.setPopupOpen("bluetooth", false);
        }
    }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false
    readonly property bool barActive: (root.parentWindow && root.parentWindow.barActive !== undefined) ? root.parentWindow.barActive : true
    onBarActiveChanged: if (barActive && !root.telemetryService) root.refreshStatus()

    PopupPalette {
        id: skin
        isRetro: root.isRetro
        isLight: theme.isLight
        accent: root.isRetro ? (theme.isLight ? "#4c70a1" : "#6e93c2") : theme.blueLight
    }

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    readonly property string btScript: Paths.bin + "hypr-bluetooth"

    // Telemetry state from hypr-bluetooth status-json (delegated to telemetryService when wired)
    property bool _localIsPowered: false
    property bool _localIsConnected: false
    property string _localConnectedName: ""
    property string _localConnectedMac: ""
    property int _localConnectedBattery: -1
    property int _localConnectedCount: 0
    property var _localPairedDevices: []
    property string _localStatusError: ""

    readonly property bool isPowered: root.telemetryService ? root.telemetryService.btPowered : root._localIsPowered
    readonly property bool isConnected: root.telemetryService ? root.telemetryService.btConnected : root._localIsConnected
    readonly property string connectedName: root.telemetryService ? root.telemetryService.btConnectedName : root._localConnectedName
    readonly property string connectedMac: root.telemetryService ? root.telemetryService.btConnectedMac : root._localConnectedMac
    readonly property int connectedBattery: root.telemetryService ? root.telemetryService.btConnectedBattery : root._localConnectedBattery
    readonly property int connectedCount: root.telemetryService ? root.telemetryService.btConnectedCount : root._localConnectedCount
    readonly property var pairedDevices: root.telemetryService ? root.telemetryService.btPairedDevices : root._localPairedDevices
    property var nearbyDevices: []
    property bool hasScanned: false
    readonly property var connectedDevices: pairedDevices.filter(d => d.connected)
    readonly property var savedDevices: pairedDevices.filter(d => !d.connected)
    readonly property var discoveredDevices: nearbyDevices.filter(d => !pairedDevices.some(p => p.mac === d.mac))
    readonly property var visibleDevices: pairedDevices.concat(discoveredDevices)

    onIsPoweredChanged: {
        if (!root.isPowered) {
            root.nearbyDevices = [];
            root.hasScanned = false;
        }
    }
    onPairedDevicesChanged: {
        if (root.expandedMac !== "" && !root.visibleDevices.some(d => d.mac === root.expandedMac)) {
            root.expandedMac = "";
        }
    }

    // Action & error state
    readonly property string statusError: root.telemetryService ? root.telemetryService.btStatusError : root._localStatusError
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
        if (root.telemetryService) {
            root.telemetryService.refreshBluetooth();
            return;
        }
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

    // Status fetcher (fallback when telemetryService is not wired)
    Process {
        id: btProc
        command: [root.btScript, "status-json"]
        running: !root.telemetryService
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim();
                if (!out) return;
                try {
                    let data = JSON.parse(out);
                    root._localIsPowered = !!data.powered;
                    root._localIsConnected = !!data.connected;
                    root._localConnectedName = data.connected_name || "";
                    root._localConnectedMac = data.connected_mac || "";
                    root._localConnectedCount = data.connected_count || 0;
                    root._localStatusError = data.error || "";
                    root._localPairedDevices = (data.devices || []).sort((a, b) => Number(b.connected) - Number(a.connected) || a.name.localeCompare(b.name));
                    if (root.expandedMac !== "" && !root.visibleDevices.some(d => d.mac === root.expandedMac)) root.expandedMac = "";

                    root._localConnectedBattery = -1;
                    if (root._localIsConnected) {
                        for (let d of root._localPairedDevices) {
                            if (d.connected && (d.mac === root._localConnectedMac || d.name === root._localConnectedName)) {
                                root._localConnectedMac = d.mac;
                                if (d.battery >= 0) root._localConnectedBattery = d.battery;
                                break;
                            }
                        }
                    }
                    if (!root._localIsPowered) {
                        root.nearbyDevices = [];
                        root.hasScanned = false;
                    }
                } catch (e) {
                    root._localStatusError = "Could not parse Bluetooth status.";
                }
            }
        }
    }

    // Refresh periodically
    Timer {
        interval: root.activePopupId === "bluetooth" ? 5000 : 15000
        running: !root.telemetryService && root.barActive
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
                    icon: root.isRetro ? root.iconUri("#ffffff") : root.iconUri(root.isPowered ? skin.accentLight : skin.inkMuted)
                    tint: root.isPowered ? "#0a84ff" : "#6b7280"
                    title: "Bluetooth"
                    navTitle: "Bluetooth"
                    subtitle: toggleProc.running ? "Updating…"
                              : root.isConnecting ? (root.pendingAction === "pair" ? "Pairing " : root.pendingAction === "disconnect" ? "Disconnecting " : root.pendingAction === "remove" ? "Removing " : "Connecting to ") + root.connectingName + "…"
                              : root.isScanning ? "Scanning…"
                              : !root.isPowered ? "Off"
                              : root.isConnected ? (root.connectedCount > 1 ? root.connectedCount + " devices connected" : "Connected")
                              : "Ready"

                    RetroSwitch {
                        visible: root.isRetro
                        checked: root.isPowered
                        busy: root.busy
                        onToggled: root.startToggle()
                    }
                    PopupSwitch {
                        visible: !root.isRetro
                        card: skin
                        tint: skin.accent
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
                    visible: root.isPowered && root.connectedDevices.length > 0
                    width: parent.width
                    card: skin
                    framed: true
                    title: "Connected"

                    Repeater {
                        model: root.connectedDevices.length

                        delegate: Column {
                            id: connDev
                            required property int index
                            readonly property var dev: root.connectedDevices[index] ?? ({ mac: "", name: "", type: "", battery: -1 })
                            readonly property bool expanded: root.expandedMac === dev.mac
                            readonly property color battTint: dev.battery <= 15 ? skin.danger : (dev.battery <= 30 ? theme.peach : skin.accentLight)
                            width: parent.width

                            Rectangle {
                                visible: connDev.index > 0
                                width: parent.width
                                height: 1
                                color: skin.divider
                            }

                            Column {
                                width: parent.width
                                topPadding: 8
                                bottomPadding: 8
                                spacing: 6

                                Item {
                                    width: parent.width
                                    height: 22

                                    Item {
                                        anchors.left: parent.left
                                        anchors.right: connRight.left
                                        anchors.rightMargin: 8
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom

                                        Text {
                                            id: connIcon
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 22
                                            text: root.deviceIcon(connDev.dev.type)
                                            color: root.isRetro ? skin.accent : skin.accentLight
                                            font.family: "GeistMono Nerd Font Propo"
                                            font.pixelSize: 15
                                        }

                                        Text {
                                            anchors.left: connIcon.right
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: connDev.dev.name
                                            color: skin.ink
                                            elide: Text.ElideRight
                                            font.family: skin.fontFamily
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.expandedMac = connDev.expanded ? "" : connDev.dev.mac
                                        }
                                    }

                                    Row {
                                        id: connRight
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 8

                                        Text {
                                            visible: connDev.dev.battery >= 0
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: connDev.dev.battery + "%"
                                            color: connDev.dev.battery <= 30 ? connDev.battTint : skin.ink
                                            font.family: skin.fontFamily
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            font.features: { "tnum": 1 }
                                        }

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 20
                                            height: 20
                                            radius: 6
                                            color: discArea.containsMouse ? (theme.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.12)) : "transparent"

                                            Image {
                                                anchors.centerIn: parent
                                                width: 10
                                                height: 10
                                                sourceSize.width: 20
                                                sourceSize.height: 20
                                                smooth: true
                                                source: "data:image/svg+xml;utf8," +
                                                        "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='" +
                                                        theme.urlColor(discArea.containsMouse ? skin.danger : skin.inkMuted) +
                                                        "' stroke-width='2.2' stroke-linecap='round'>" +
                                                        "<line x1='5' y1='5' x2='19' y2='19'/><line x1='19' y1='5' x2='5' y2='19'/></svg>"
                                            }

                                            MouseArea {
                                                id: discArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: !root.busy
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.startDeviceAction("disconnect", connDev.dev.mac, connDev.dev.name)
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    visible: connDev.dev.battery >= 0
                                    width: parent.width
                                    height: 4
                                    radius: 2
                                    color: skin.track

                                    Rectangle {
                                        width: Math.max(4, parent.width * Math.min(100, connDev.dev.battery) / 100)
                                        height: parent.height
                                        radius: 2
                                        color: connDev.battTint
                                    }
                                }

                                Item {
                                    visible: connDev.expanded
                                    width: parent.width
                                    height: 20

                                    Text {
                                        anchors.left: parent.left
                                        anchors.right: connForget.left
                                        anchors.rightMargin: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.copiedMac === connDev.dev.mac ? "Copied" : connDev.dev.mac
                                        color: skin.inkMuted
                                        elide: Text.ElideRight
                                        font.family: skin.fontFamily
                                        font.pixelSize: 11

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Quickshell.execDetached(["wl-copy", "--", connDev.dev.mac]);
                                                root.copiedMac = connDev.dev.mac;
                                                copyFeedbackTimer.restart();
                                            }
                                        }
                                    }

                                    PopupLink {
                                        id: connForget
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        card: skin
                                        danger: true
                                        text: "Forget"
                                        enabled: !root.busy
                                        onClicked: {
                                            root.expandedMac = "";
                                            root.startDeviceAction("remove", connDev.dev.mac, connDev.dev.name);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                PopupGroup {
                    visible: root.isPowered && root.savedDevices.length > 0
                    width: parent.width
                    card: skin
                    title: "Paired"

                    Flickable {
                        x: root.isRetro ? 0 : -7
                        width: parent.width + (root.isRetro ? 0 : 14)
                        height: Math.min(contentHeight, 5 * 30 + (root.savedDevices.some(d => d.mac === root.expandedMac) ? 22 : 0))
                        contentHeight: deviceList.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: deviceList
                            x: root.isRetro ? 0 : 7
                            width: parent.width - (root.isRetro ? 0 : 14)

                            Repeater {
                                // A count, so a poll updates the rows instead of rebuilding them
                                model: root.savedDevices.length

                                delegate: Column {
                                    id: device
                                    required property int index
                                    readonly property var info: root.savedDevices[index] ?? ({ mac: "", name: "", type: "", battery: -1 })
                                    readonly property bool pending: root.isConnecting && root.connectingMac === info.mac
                                    readonly property bool expanded: root.expandedMac === info.mac
                                    width: deviceList.width

                                    PopupRow {
                                        width: parent.width
                                        card: skin
                                        divided: device.index > 0
                                        glyph: root.deviceIcon(device.info.type)
                                        label: device.info.name
                                        value: device.pending ? (root.pendingAction === "remove" ? "Removing…" : "Connecting…") : ""
                                        muted: !device.pending
                                        clickable: !root.busy
                                        trailing: devMoreComp
                                        onClicked: root.startDeviceAction("connect", device.info.mac, device.info.name)

                                        Component {
                                            id: devMoreComp

                                            Item {
                                                width: 22
                                                height: 22

                                                Rectangle {
                                                    anchors.right: parent.right
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 18
                                                    height: 18
                                                    radius: 5
                                                    color: moreArea.containsMouse ? (theme.isLight ? Qt.rgba(0, 0, 0, 0.07) : Qt.rgba(1, 1, 1, 0.10)) : "transparent"

                                                    Image {
                                                        anchors.centerIn: parent
                                                        width: 10
                                                        height: 10
                                                        sourceSize.width: 20
                                                        sourceSize.height: 20
                                                        smooth: true
                                                        rotation: device.expanded ? 180 : 0
                                                        Behavior on rotation { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                                        source: "data:image/svg+xml;utf8," +
                                                                "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='" +
                                                                theme.urlColor(skin.inkMuted) +
                                                                "' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'>" +
                                                                "<polyline points='6 9 12 15 18 9'/></svg>"
                                                    }

                                                    MouseArea {
                                                        id: moreArea
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.expandedMac = device.expanded ? "" : device.info.mac
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Item {
                                        visible: device.expanded
                                        width: parent.width
                                        height: 22

                                        Text {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 22
                                            anchors.right: pairedForget.left
                                            anchors.rightMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: root.copiedMac === device.info.mac ? "Copied" : device.info.mac
                                            color: skin.inkMuted
                                            elide: Text.ElideRight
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

                                        PopupLink {
                                            id: pairedForget
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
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
                                }
                            }
                        }
                    }
                }

                PopupGroup {
                    visible: root.isPowered && root.discoveredDevices.length > 0
                    width: parent.width
                    card: skin
                    title: "Nearby"

                    Repeater {
                        model: root.discoveredDevices.length

                        delegate: PopupRow {
                            id: nearDev
                            required property int index
                            readonly property var info: root.discoveredDevices[index] ?? ({ mac: "", name: "", type: "" })
                            readonly property bool pending: root.isConnecting && root.connectingMac === info.mac
                            width: parent.width
                            card: skin
                            divided: nearDev.index > 0
                            glyph: root.deviceIcon(nearDev.info.type)
                            label: nearDev.info.name
                            value: nearDev.pending ? "Pairing…" : "Pair"
                            muted: !nearDev.pending
                            clickable: !root.busy
                            onClicked: root.startDeviceAction("pair", nearDev.info.mac, nearDev.info.name)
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
                          : (root.hasScanned ? "No devices found." : "Put your device in pairing mode and scan.")
                    wrapMode: Text.WordWrap
                    color: skin.inkMuted
                    font.family: skin.fontFamily
                    font.pixelSize: 12
                }

                Text {
                    visible: root.isPowered && root.visibleDevices.length > 0 && root.hasScanned && !root.isScanning && root.discoveredDevices.length === 0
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
