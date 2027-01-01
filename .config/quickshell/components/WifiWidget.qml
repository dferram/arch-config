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
            if (!popupHover.hovered && !root.hoverPinned && root.activePopupId === "wifi")
                root.togglePopup("wifi");
        }
    }

    // Popup outro: keep the surface mapped ~450ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "wifi"
    property bool popupOutro: false
    property bool _reportedPopupOpen: false
    onPopupOpenChanged: {
        if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
        if (root.telemetryService && root.popupOpen !== root._reportedPopupOpen) {
            root._reportedPopupOpen = root.popupOpen;
            root.telemetryService.setPopupOpen("wifi", root.popupOpen);
        }
    }
    Component.onDestruction: {
        if (root.telemetryService && root._reportedPopupOpen) {
            root._reportedPopupOpen = false;
            root.telemetryService.setPopupOpen("wifi", false);
        }
    }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false
    readonly property bool barActive: (root.parentWindow && root.parentWindow.barActive !== undefined) ? root.parentWindow.barActive : true
    onBarActiveChanged: if (barActive && !root.telemetryService) root.refreshTelemetry()

    PopupPalette {
        id: skin
        isRetro: root.isRetro
        isLight: theme.isLight
        accent: root.isRetro ? (theme.isLight ? "#4c70a1" : "#6e93c2") : theme.blueLight
    }

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    // Internal state from wifi-details.py (delegated to telemetryService when wired)
    property bool _localIsConnected: false
    property bool _localIsSystemConnecting: false
    property bool _localWifiRadioOn: true
    property string _localCurrentSsid: "Disconnected"
    property string _localBand: ""
    property string _localLinkRate: ""
    property int _localSignalPercent: 0
    property string _localCurrentIp: "No IP"
    property string _localDeviceInterface: "wlp0s20f3"
    property string _localSecurityType: "None"
    property var _localNearbyNetworks: []

    readonly property bool isConnected: root.telemetryService ? root.telemetryService.wifiConnected : root._localIsConnected
    readonly property bool isSystemConnecting: root.telemetryService ? root.telemetryService.wifiSystemConnecting : root._localIsSystemConnecting
    readonly property bool wifiRadioOn: root.telemetryService ? root.telemetryService.wifiRadioOn : root._localWifiRadioOn
    readonly property string currentSsid: root.telemetryService ? root.telemetryService.wifiSsid : root._localCurrentSsid
    readonly property string band: root.telemetryService ? root.telemetryService.wifiBand : root._localBand
    readonly property string linkRate: root.telemetryService ? root.telemetryService.wifiLinkRate : root._localLinkRate
    readonly property int signalPercent: root.telemetryService ? root.telemetryService.wifiSignalPercent : root._localSignalPercent
    readonly property string signalQuality: root.signalPercent >= 75 ? "Excellent" : (root.signalPercent >= 50 ? "Good" : (root.signalPercent >= 30 ? "Fair" : "Weak"))
    readonly property color signalTint: root.signalPercent < 30 ? skin.danger : (root.signalPercent < 50 ? theme.peach : skin.accentLight)
    readonly property string currentIp: root.telemetryService ? root.telemetryService.wifiIp : root._localCurrentIp
    readonly property string deviceInterface: root.telemetryService ? root.telemetryService.wifiDevice : root._localDeviceInterface
    readonly property string securityType: root.telemetryService ? root.telemetryService.wifiSecurity : root._localSecurityType
    readonly property var nearbyNetworks: root.telemetryService ? root.telemetryService.wifiNearby : root._localNearbyNetworks
    property bool isCopied: false
    property bool isScanning: false

    // Action & prompt state
    property bool isConnecting: false
    property string connectingSsid: ""
    property string actionError: ""
    property string passwordPromptSsid: ""
    property bool showPassword: false
    property bool connectResultHandled: false
    readonly property bool busy: isConnecting || toggleProc.running

    function refreshTelemetry() {
        if (root.telemetryService) {
            root.telemetryService.refreshWifi();
            return;
        }
        if (!wifiProc.running) wifiProc.running = true;
    }

    function startConnect(ssid, password) {
        root.actionError = "";
        root.connectResultHandled = false;
        root.isConnecting = true;
        root.connectingSsid = ssid;
        connectProc.environment = (password !== null && password !== undefined) ? ({ WIFI_PASSWORD: password }) : ({});
        connectProc.command = ["python3", Quickshell.shellPath("scripts/wifi-connect.py"), "connect", ssid];
        connectProc.running = true;
    }

    function startDisconnect() {
        root.actionError = "";
        root.passwordPromptSsid = "";
        root.connectResultHandled = false;
        root.isConnecting = true;
        root.connectingSsid = root.currentSsid;
        connectProc.environment = ({});
        connectProc.command = ["python3", Quickshell.shellPath("scripts/wifi-connect.py"), "disconnect", root.deviceInterface];
        connectProc.running = true;
    }

    function toggleRadio() {
        if (!toggleProc.running) {
            let turnOn = !root.wifiRadioOn;
            toggleProc.command = [
                "sh", "-c",
                "nmcli radio wifi " + (turnOn ? "on" : "off") +
                " && systemctl --user " + (turnOn ? "start" : "stop") + " wifi-guard.service >/dev/null 2>&1 || true"
            ];
            toggleProc.running = true;
        }
    }

    onActivePopupIdChanged: {
        if (activePopupId === "wifi") {
            refreshTelemetry();
            focusPromptTimer.restart();
        } else {
            root.passwordPromptSsid = "";
            root.showPassword = false;
            passwordInput.text = "";
            root.hoverPinned = false;
        }
    }

    // Lucide Wi-Fi vector icon
    property string iconDataUri: root.iconUri(root.activePopupId === "wifi" ? "#ffffff" : (root.isConnected ? theme.blueLight : theme.textSub))

    function iconUri(color) {
        let col = theme.urlColor(color);
        if (!wifiRadioOn || (!isConnected && !isConnecting && !isSystemConnecting)) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.0' stroke-linecap='round' stroke-linejoin='round'>" +
                   "<line x1='2' y1='2' x2='22' y2='22'/>" +
                   "<path d='M12 20h.01'/>" +
                   "<path d='M8.5 16.4a5 5 0 0 1 7 0'/>" +
                   "<path d='M4.9 12.8a10 10 0 0 1 3.2 -2.1'/>" +
                   "<path d='M14.5 11.5a10 10 0 0 1 4.6 1.3'/>" +
                   "<path d='M1.5 8.5a15 15 0 0 1 4.2 -2.6'/>" +
                   "<path d='M10.7 5a15 15 0 0 1 11.8 3.5'/>" +
                   "</svg>";
        }

        let outerOp = root.signalPercent >= 70 ? "1" : "0.42";
        let midOp = root.signalPercent >= 35 ? "1" : "0.42";
        let dotOp = "1";

        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
               "<path d='M1.5 8.5a15 15 0 0 1 21 0' stroke='" + col + "' stroke-width='2.0' stroke-linecap='round' stroke-linejoin='round' stroke-opacity='" + outerOp + "'/>" +
               "<path d='M5 12.5a10 10 0 0 1 14 0' stroke='" + col + "' stroke-width='2.0' stroke-linecap='round' stroke-linejoin='round' stroke-opacity='" + midOp + "'/>" +
               "<path d='M8.5 16.5a5 5 0 0 1 7 0' stroke='" + col + "' stroke-width='2.0' stroke-linecap='round' stroke-linejoin='round' stroke-opacity='" + dotOp + "'/>" +
               "<circle cx='12' cy='20' r='1.4' fill='" + col + "' fill-opacity='" + dotOp + "'/>" +
               "</svg>";
    }

    // Telemetry process (fallback when telemetryService is not wired)
    Process {
        id: wifiProc
        command: ["python3", Quickshell.shellPath("scripts/wifi-details.py")]
        running: !root.telemetryService
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text.trim();
                if (!raw) return;
                try {
                    let d = JSON.parse(raw);
                    root._localIsConnected = !!d.connected;
                    root._localIsSystemConnecting = !!d.connecting;
                    root._localWifiRadioOn = d.radioOn !== undefined ? d.radioOn : true;
                    root._localCurrentSsid = d.ssid || "Disconnected";
                    root._localBand = d.band || "";
                    root._localLinkRate = d.rate || "";
                    root._localSignalPercent = d.signal || 0;
                    root._localCurrentIp = d.ip || "No IP";
                    root._localDeviceInterface = d.device || "wlp0s20f3";
                    root._localSecurityType = d.security || "None";
                    root._localNearbyNetworks = d.nearby || [];
                } catch (e) {
                    console.warn("Error parsing wifi-details:", e);
                }
            }
        }
    }

    // Refresh every 5 seconds
    Timer {
        interval: root.activePopupId === "wifi" ? 4000 : 15000
        running: !root.telemetryService && root.barActive
        repeat: true
        onTriggered: root.refreshTelemetry()
    }

    // Rescan process (nmcli dev wifi rescan kicks off async scan)
    Process {
        id: scanProc
        command: ["nmcli", "dev", "wifi", "rescan"]
        onExited: {
            scanRefreshTimer.restart();
            scanFollowupTimer.restart();
        }
    }

    Timer {
        id: scanRefreshTimer
        interval: 1500
        onTriggered: root.refreshTelemetry()
    }

    Timer {
        id: scanFollowupTimer
        interval: 3800
        onTriggered: {
            root.isScanning = false;
            root.refreshTelemetry();
        }
    }

    // Connect / Disconnect process
    Process {
        id: connectProc
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text.trim();
                if (!raw) return;
                try {
                    let res = JSON.parse(raw);
                    root.connectResultHandled = true;
                    if (res.ok) {
                        root.actionError = "";
                        root.passwordPromptSsid = "";
                        root.showPassword = false;
                        passwordInput.text = "";
                    } else if (res.needPassword) {
                        root.passwordPromptSsid = root.connectingSsid;
                        root.actionError = res.error || "";
                        passwordInput.text = "";
                        focusPromptTimer.restart();
                    } else {
                        root.actionError = res.error || "Could not connect to network.";
                    }
                } catch (e) {
                    console.warn("Error parsing wifi-connect output:", e);
                }
            }
        }
        onExited: (exitCode) => {
            connectProc.environment = ({});
            if (!root.connectResultHandled && exitCode !== 0) {
                root.actionError = "Could not complete Wi-Fi action.";
            }
            root.isConnecting = false;
            root.connectingSsid = "";
            root.refreshTelemetry();
            postActionTimer.restart();
        }
    }

    // Radio toggle process
    Process {
        id: toggleProc
        onExited: (exitCode) => {
            if (exitCode !== 0) {
                root.actionError = "Could not change Wi-Fi radio state.";
            }
            root.refreshTelemetry();
            postActionTimer.restart();
        }
    }

    // Independent process for Manage Wi-Fi (nmtui) so it never blocks widget actions
    Process {
        id: manageProc
        onExited: {
            root.refreshTelemetry();
        }
    }

    Timer {
        id: postActionTimer
        interval: 1200
        onTriggered: root.refreshTelemetry()
    }

    Timer {
        id: focusPromptTimer
        interval: 50
        onTriggered: {
            if (root.passwordPromptSsid !== "" && popup.visible) {
                passwordInput.grab();
            }
        }
    }

    Timer {
        id: copyFeedbackTimer
        interval: 1600
        onTriggered: root.isCopied = false
    }

    BarPill {
        id: pill
        iconSource: root.iconDataUri
        text: root.isConnected ? root.currentSsid : ""
        subText: (root.isConnecting || root.isSystemConnecting) ? "…" : ""
        showText: root.activePopupId === "wifi" || root.isConnecting || root.isSystemConnecting
        pulsingIcon: root.isConnecting || root.isSystemConnecting
        customPadding: pill.showText && (pill.text !== "" || pill.subText !== "") ? 10 : 8
        accentColor: theme.blue
        active: root.activePopupId === "wifi"

        onClicked: {
            if (root.activePopupId === "wifi" && !root.hoverPinned) { root.hoverPinned = true; return; }
            root.hoverPinned = root.activePopupId !== "wifi";
            root.togglePopup("wifi");
            root.refreshTelemetry();
        }
        onEntered: { hoverClose.stop(); if (root.activePopupId !== "wifi") { root.hoverPinned = false; root.togglePopup("wifi"); root.refreshTelemetry(); } }
        onExited: hoverClose.restart()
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
                        text: "Wi-Fi"
                        color: "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }
                }

                PopupHeader {
                    width: parent.width
                    card: skin
                    icon: root.isRetro ? root.iconUri("#ffffff") : root.iconUri(root.wifiRadioOn ? skin.accentLight : skin.inkMuted)
                    tint: root.wifiRadioOn ? "#0a84ff" : "#6b7280"
                    title: root.isConnected ? root.currentSsid : "Wi-Fi"
                    navTitle: "Wi-Fi"
                    subtitle: root.isConnecting ? "Connecting to " + root.connectingSsid + "…"
                              : root.isSystemConnecting ? "Connecting to " + root.currentSsid + "…"
                              : root.isConnected ? (root.band !== "" ? root.band + (root.linkRate !== "" ? " · " + root.linkRate : "") : (root.linkRate !== "" ? root.linkRate : "Connected"))
                              : root.wifiRadioOn ? "Not connected" : "Off"

                    RetroSwitch {
                        visible: root.isRetro
                        checked: root.wifiRadioOn
                        busy: root.busy
                        onToggled: root.toggleRadio()
                    }
                    PopupSwitch {
                        visible: !root.isRetro
                        card: skin
                        tint: skin.accent
                        checked: root.wifiRadioOn
                        busy: root.busy
                        onToggled: root.toggleRadio()
                    }
                }

                Column {
                    visible: root.isConnected
                    width: parent.width
                    spacing: 6

                    Item {
                        width: parent.width
                        height: sigLabel.implicitHeight

                        Text {
                            id: sigLabel
                            text: "Signal · " + root.signalQuality
                            color: skin.inkMuted
                            font.family: skin.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                        Text {
                            anchors.right: parent.right
                            text: root.signalPercent + "%"
                            color: root.signalPercent < 50 ? root.signalTint : skin.ink
                            font.family: skin.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            font.features: { "tnum": 1 }
                        }
                    }

                    Rectangle {
                        visible: !root.isRetro
                        width: parent.width
                        height: 6
                        radius: 3
                        color: skin.track

                        Rectangle {
                            width: Math.max(6, parent.width * Math.min(100, root.signalPercent) / 100)
                            height: parent.height
                            radius: 3
                            color: root.signalTint
                            Behavior on width { enabled: root.popupOpen; NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                        }
                    }

                    RetroProgressBar {
                        visible: root.isRetro
                        width: parent.width
                        height: 14
                        isRetro: true
                        isLight: theme.isLight
                        value: root.signalPercent
                        tint: root.signalTint
                    }
                }

                PopupGroup {
                    visible: root.isConnected
                    width: parent.width
                    card: skin

                    PopupRow {
                        width: parent.width
                        card: skin
                        glyph: "󰩟"
                        label: "IP address"
                        value: root.isCopied ? "Copied" : root.currentIp
                        clickable: root.currentIp !== "No IP"
                        onClicked: {
                            Quickshell.execDetached(["wl-copy", "--", root.currentIp]);
                            root.isCopied = true;
                            copyFeedbackTimer.restart();
                        }
                    }
                    PopupRow {
                        width: parent.width
                        card: skin
                        glyph: "󰒃"
                        label: "Security"
                        value: root.securityType
                    }
                }

                // Inline password prompt (connecting to an unsaved secured network)
                PopupGroup {
                    visible: root.passwordPromptSsid !== ""
                    width: parent.width
                    card: skin
                    framed: true

                    Column {
                        width: parent.width
                        topPadding: 10
                        bottomPadding: 10
                        spacing: 8

                        Text {
                            width: parent.width
                            text: "Password for " + root.passwordPromptSsid
                            color: skin.inkMuted
                            elide: Text.ElideRight
                            font.family: skin.fontFamily
                            font.pixelSize: 12
                        }

                        Item {
                            width: parent.width
                            height: passwordInput.implicitHeight

                            PhotoInput {
                                id: passwordInput
                                anchors.left: parent.left
                                anchors.right: eye.left
                                anchors.rightMargin: 10
                                card: skin
                                hint: "Password"
                                secret: !root.showPassword
                                onAccepted: {
                                    if (text.length > 0 && !root.busy) {
                                        root.startConnect(root.passwordPromptSsid, text);
                                    }
                                }
                            }
                            GoalsGlyph {
                                id: eye
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                card: skin
                                text: root.showPassword ? "󰈈" : "󰈉"
                                font.pixelSize: 16
                                onClicked: root.showPassword = !root.showPassword
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 8

                            PopupButton {
                                card: skin
                                label: "Cancel"
                                onClicked: {
                                    root.passwordPromptSsid = "";
                                    root.showPassword = false;
                                    passwordInput.text = "";
                                }
                            }
                            PopupButton {
                                card: skin
                                label: root.isConnecting ? "Connecting…" : "Connect"
                                enabled: passwordInput.text.length > 0 && !root.busy
                                onClicked: root.startConnect(root.passwordPromptSsid, passwordInput.text)
                            }
                        }
                    }
                }

                Text {
                    visible: root.actionError !== ""
                    width: parent.width
                    text: root.actionError
                    wrapMode: Text.WordWrap
                    color: skin.danger
                    font.family: skin.fontFamily
                    font.pixelSize: 12
                }

                PopupGroup {
                    id: networks
                    readonly property var others: root.nearbyNetworks.filter(n => !n.active)
                    visible: root.wifiRadioOn && others.length > 0
                    width: parent.width
                    card: skin
                    title: "Networks"

                    Flickable {
                        x: root.isRetro ? 0 : -7
                        width: parent.width + (root.isRetro ? 0 : 14)
                        height: Math.min(contentHeight, 5 * 30)
                        contentHeight: networkList.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: networkList
                            x: root.isRetro ? 0 : 7
                            width: parent.width - (root.isRetro ? 0 : 14)

                            Repeater {
                                // A count, so a poll updates the rows instead of rebuilding them
                                model: networks.others.length

                                delegate: PopupRow {
                                    id: netRow
                                    required property int index
                                    readonly property var network: networks.others[index] ?? ({ ssid: "", signal: 0, security: "Open" })
                                    readonly property bool connecting: root.isConnecting && root.connectingSsid === network.ssid
                                    width: networkList.width
                                    card: skin
                                    glyph: network.signal >= 65 ? "󰤨" : network.signal >= 40 ? "󰤥" : "󰤢"
                                    label: network.ssid
                                    value: connecting ? "Connecting…" : (network.signal > 0 ? network.signal + "%" : "")
                                    muted: !connecting
                                    trailing: connecting ? null : glyphs
                                    clickable: !root.busy
                                    onClicked: {
                                        root.passwordPromptSsid = "";
                                        root.showPassword = false;
                                        passwordInput.text = "";
                                        root.startConnect(network.ssid, null);
                                    }

                                    Component {
                                        id: glyphs

                                        Item {
                                            width: 16
                                            height: 16

                                            Text {
                                                visible: netRow.network.security !== "Open"
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "󰌾"
                                                color: skin.inkMuted
                                                font.family: "GeistMono Nerd Font Propo"
                                                font.pixelSize: 12
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8

                    PopupButton {
                        visible: root.wifiRadioOn
                        card: skin
                        label: root.isScanning ? "Scanning…" : "Scan"
                        onClicked: {
                            root.actionError = "";
                            root.isScanning = true;
                            if (!scanProc.running) scanProc.running = true;
                        }
                    }
                    PopupButton {
                        visible: root.isConnected
                        card: skin
                        label: "Disconnect"
                        enabled: !root.busy
                        onClicked: root.startDisconnect()
                    }
                    PopupButton {
                        card: skin
                        label: "Settings"
                        onClicked: {
                            root.togglePopup("");
                            if (!manageProc.running) {
                                manageProc.command = ["kitty", "--class", "wifi-manager", "--title", "Network Connections", "-e", "nmtui"];
                                manageProc.running = true;
                            } else {
                                Quickshell.execDetached(["kitty", "--class", "wifi-manager", "--title", "Network Connections", "-e", "nmtui"]);
                            }
                        }
                    }
                }
            }
        }
    }
}
