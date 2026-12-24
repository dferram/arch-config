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
            if (!popupHover.containsMouse && !root.hoverPinned && root.activePopupId === "wifi")
                root.togglePopup("wifi");
        }
    }

    // Popup outro: keep the surface mapped ~450ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "wifi"
    property bool popupOutro: false
    onPopupOpenChanged: if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    // Internal state from wifi-details.py
    property bool isConnected: false
    property bool isSystemConnecting: false
    property bool wifiRadioOn: true
    property string currentSsid: "Disconnected"
    property string bssid: ""
    property string channel: ""
    property string frequency: ""
    property string band: ""
    property string linkRate: ""
    property int signalPercent: 0
    property string currentIp: "No IP"
    property string gatewayIp: ""
    property string dnsServer: ""
    property string deviceInterface: "wlp0s20f3"
    property string securityType: "None"
    property var nearbyNetworks: []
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
        if (!wifiProc.running) wifiProc.running = true;
    }

    function startConnect(ssid, password) {
        root.actionError = "";
        root.connectResultHandled = false;
        root.isConnecting = true;
        root.connectingSsid = ssid;
        if (password !== null && password !== undefined) {
            connectProc.command = ["python3", Quickshell.shellPath("scripts/wifi-connect.py"), "connect", ssid, password];
        } else {
            connectProc.command = ["python3", Quickshell.shellPath("scripts/wifi-connect.py"), "connect", ssid];
        }
        connectProc.running = true;
    }

    function startDisconnect() {
        root.actionError = "";
        root.passwordPromptSsid = "";
        root.connectResultHandled = false;
        root.isConnecting = true;
        root.connectingSsid = root.currentSsid;
        connectProc.command = ["python3", Quickshell.shellPath("scripts/wifi-connect.py"), "disconnect", root.deviceInterface];
        connectProc.running = true;
    }

    onActivePopupIdChanged: {
        if (activePopupId === "wifi") {
            refreshTelemetry();
        } else {
            root.passwordPromptSsid = "";
            root.showPassword = false;
            passwordInput.text = "";
            root.hoverPinned = false;
        }
    }

    // Lucide Wi-Fi vector icon
    property string iconDataUri: {
        let col = theme.urlColor(root.activePopupId === "wifi" ? "#ffffff" : (root.isConnected ? theme.blueLight : theme.textSub));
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

    // Telemetry process
    Process {
        id: wifiProc
        command: ["python3", Quickshell.shellPath("scripts/wifi-details.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text.trim();
                if (!raw) return;
                try {
                    let d = JSON.parse(raw);
                    root.isConnected = !!d.connected;
                    root.isSystemConnecting = !!d.connecting;
                    root.wifiRadioOn = d.radioOn !== undefined ? d.radioOn : true;
                    root.currentSsid = d.ssid || "Disconnected";
                    root.bssid = d.bssid || "";
                    root.channel = d.channel || "";
                    root.frequency = d.freq || "";
                    root.band = d.band || "";
                    root.linkRate = d.rate || "";
                    root.signalPercent = d.signal || 0;
                    root.currentIp = d.ip || "No IP";
                    root.gatewayIp = d.gateway || "";
                    root.dnsServer = d.dns || "";
                    root.deviceInterface = d.device || "wlp0s20f3";
                    root.securityType = d.security || "None";
                    root.nearbyNetworks = d.nearby || [];
                } catch (e) {
                    console.warn("Error parsing wifi-details:", e);
                }
            }
        }
    }

    // Refresh every 5 seconds
    Timer {
        interval: root.activePopupId === "wifi" ? 4000 : 15000
        running: true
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
                passwordInput.forceActiveFocus();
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
            anchors.topMargin: 5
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
                        text: "Wi-Fi"
                        color: "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }

                    RetroMetalButton {
                        visible: root.wifiRadioOn
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 54
                        height: 26
                        isRetro: true
                        isLight: theme.isLight
                        hovered: retroScanMa.containsMouse
                        pressed: retroScanMa.pressed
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
                            id: retroScanMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.actionError = "";
                                root.isScanning = true;
                                if (!scanProc.running) scanProc.running = true;
                            }
                        }
                    }
                }

                // 0b. Retro iOS 6 Grouped Wi-Fi Toggle Row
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
                            text: "Wi-Fi"
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }

                        RetroSwitch {
                            checked: root.wifiRadioOn
                            busy: root.busy
                            onToggled: {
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
                        }
                    }
                }

                // 1. Glass Header with SSID, Status, Disconnect and Rescan button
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
                                text: root.isConnected ? root.currentSsid : "Wi-Fi Network"
                                color: root.isRetro ? "#ffffff" : theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Rectangle {
                                visible: root.isConnected && root.band !== ""
                                Layout.preferredWidth: bandTxt.implicitWidth + 10
                                Layout.preferredHeight: 16
                                radius: 8
                                color: root.isRetro ? Qt.rgba(0, 0, 0, 0.25) : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.20)
                                border.color: root.isRetro ? Qt.rgba(1, 1, 1, 0.35) : theme.blue
                                border.width: 1
                                Text {
                                    id: bandTxt
                                    anchors.centerIn: parent
                                    text: root.band
                                    color: root.isRetro ? "#ffffff" : theme.blueLight
                                    font.family: theme.fontFamily
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.isConnecting
                                  ? ("Connecting to " + root.connectingSsid + "…")
                                  : root.isSystemConnecting
                                  ? ("Connecting to " + root.currentSsid + "…")
                                  : root.isConnected
                                  ? ("Connected  ·  " + root.signalPercent + "%" + (root.linkRate !== "" ? "  ·  " + root.linkRate : ""))
                                  : (root.wifiRadioOn ? "Not connected" : "Radio Disabled")
                            color: root.isRetro ? "#e2e8f0" : ((root.isConnected || root.isConnecting || root.isSystemConnecting) ? theme.blueLight : theme.textMuted)
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }

                    // Disconnect button (only when connected)
                    RetroMetalButton {
                        visible: root.isConnected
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
                            text: "󰖪"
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
                            onClicked: root.startDisconnect()
                        }
                    }

                    // Rescan icon button
                    RetroMetalButton {
                        visible: root.wifiRadioOn
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: rescanMa.containsMouse
                        pressed: rescanMa.pressed
                        retroRadius: 13
                        flatColor: rescanMa.containsMouse ? theme.surfaceHover : theme.surface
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
                            id: rescanMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.actionError = "";
                                root.isScanning = true;
                                if (!scanProc.running) scanProc.running = true;
                            }
                        }
                    }
                }

                // 2. Signal Strength Progress Bar (iOS 6 glossy segmented in Retro)
                RetroProgressBar {
                    visible: root.isConnected
                    width: parent.width
                    value: root.signalPercent
                    isRetro: root.isRetro
                    isLight: theme.isLight
                    level: root.signalPercent < 35 ? 1 : 0
                    flatTrackColor: theme.surface
                    flatRadius: 2.5
                    flatFillStart: theme.blueDeep
                    flatFillEnd: theme.blue
                }

                // 3. Technical Network Telemetry — grouped iOS 6 table in Retro
                Rectangle {
                    id: detailsCard
                    visible: root.isConnected
                    width: parent.width
                    height: detailsCol.implicitHeight + (root.isRetro ? 2 : 18)
                    radius: root.isRetro ? 10 : theme.radiusSmall
                    color: root.isRetro ? (theme.isLight ? "#ffffff" : "#151e2b") : theme.surface
                    border.color: root.isRetro ? (theme.isLight ? "#b9c2ce" : "#243244") : theme.borderSubtle
                    border.width: 1
                    clip: true

                    readonly property color divCol: theme.isLight ? "#e2e6ec" : "#233042"

                    Column {
                        id: detailsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: root.isRetro ? 1 : 10
                        spacing: root.isRetro ? 0 : 6

                        // IP Address with Quick Copy button
                        RowLayout {
                            width: parent.width
                            height: root.isRetro ? 32 : implicitHeight
                            spacing: 8
                            Text {
                                Layout.leftMargin: root.isRetro ? 11 : 0
                                text: "IPv4:"
                                color: theme.textSub
                                font.pixelSize: root.isRetro ? 12 : 11
                                font.weight: root.isRetro ? Font.Medium : Font.Normal
                                font.family: theme.fontFamily
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: ipRow.implicitWidth + 10
                                Layout.preferredHeight: 18
                                Layout.rightMargin: root.isRetro ? 11 : 0
                                radius: 4
                                color: copyMa.containsMouse ? theme.surfaceHover : "transparent"
                                Row {
                                    id: ipRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        text: root.isCopied ? "Copied!" : root.currentIp
                                        color: root.isCopied ? theme.green : theme.text
                                        font.pixelSize: root.isRetro ? 12 : 11
                                        font.family: theme.fontFamily
                                        font.weight: Font.Medium
                                    }
                                    Text {
                                        visible: !root.isCopied
                                        text: "󰅍"
                                        font.family: "GeistMono Nerd Font Propo"
                                        font.pixelSize: 10
                                        color: theme.textDim
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    id: copyMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.currentIp && root.currentIp !== "No IP") {
                                            Quickshell.execDetached(["wl-copy", "--", root.currentIp]);
                                            root.isCopied = true;
                                            copyFeedbackTimer.restart();
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: root.isRetro && gwRow.visible
                            width: parent.width
                            height: 1
                            color: detailsCard.divCol
                        }

                        // Gateway
                        RowLayout {
                            id: gwRow
                            visible: root.gatewayIp !== ""
                            width: parent.width
                            height: root.isRetro ? 32 : implicitHeight
                            spacing: 8
                            Text {
                                Layout.leftMargin: root.isRetro ? 11 : 0
                                text: "Gateway:"
                                color: theme.textSub
                                font.pixelSize: root.isRetro ? 12 : 11
                                font.weight: root.isRetro ? Font.Medium : Font.Normal
                                font.family: theme.fontFamily
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.rightMargin: root.isRetro ? 11 : 0
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideRight
                                text: root.gatewayIp
                                color: theme.text
                                font.pixelSize: root.isRetro ? 12 : 11
                                font.weight: root.isRetro ? Font.DemiBold : Font.Medium
                                font.family: theme.fontFamily
                            }
                        }

                        Rectangle {
                            visible: root.isRetro
                            width: parent.width
                            height: 1
                            color: detailsCard.divCol
                        }

                        // Security & Interface
                        RowLayout {
                            width: parent.width
                            height: root.isRetro ? 32 : implicitHeight
                            spacing: 8
                            Text {
                                Layout.leftMargin: root.isRetro ? 11 : 0
                                text: "Security:"
                                color: theme.textSub
                                font.pixelSize: root.isRetro ? 12 : 11
                                font.weight: root.isRetro ? Font.Medium : Font.Normal
                                font.family: theme.fontFamily
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.rightMargin: root.isRetro ? 11 : 0
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideRight
                                text: root.securityType + " (" + root.deviceInterface + ")"
                                color: theme.text
                                font.pixelSize: root.isRetro ? 12 : 11
                                font.weight: root.isRetro ? Font.DemiBold : Font.Medium
                                font.family: theme.fontFamily
                            }
                        }
                    }
                }

                // 4. Inline Password Prompt (when connecting to an unsaved secured network)
                RetroWell {
                    visible: root.passwordPromptSsid !== ""
                    width: parent.width
                    height: pwdCol.implicitHeight + 18
                    isRetro: root.isRetro
                    isLight: theme.isLight
                    flatColor: theme.surface
                    flatBorder: theme.blueDeep
                    flatRadius: theme.radiusSmall

                    Column {
                        id: pwdCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 8

                        Text {
                            width: parent.width
                            text: "Password for " + root.passwordPromptSsid
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        RetroWell {
                            width: parent.width
                            height: 28
                            isRetro: root.isRetro
                            isLight: theme.isLight
                            flatColor: theme.popupBg
                            flatBorder: passwordInput.activeFocus ? theme.blue : theme.borderSubtle
                            flatRadius: 6

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 6
                                spacing: 4

                                TextInput {
                                    id: passwordInput
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    color: theme.text
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                    clip: true
                                    selectByMouse: true
                                    onAccepted: {
                                        if (text.length > 0 && !root.busy) {
                                            root.startConnect(root.passwordPromptSsid, text);
                                        }
                                    }

                                    Text {
                                        anchors.fill: parent
                                        visible: !parent.text
                                        text: "Enter Wi-Fi password…"
                                        color: theme.textDim
                                        font.family: theme.fontFamily
                                        font.pixelSize: 11
                                    }
                                }

                                Text {
                                    text: root.showPassword ? "󰈈" : "󰈉"
                                    font.family: "GeistMono Nerd Font Propo"
                                    font.pixelSize: 13
                                    color: eyeMa.containsMouse ? theme.text : theme.textMuted
                                    MouseArea {
                                        id: eyeMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.showPassword = !root.showPassword
                                    }
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 6

                            RetroMetalButton {
                                width: (parent.width - 6) / 2
                                height: 24
                                isRetro: root.isRetro
                                isLight: theme.isLight
                                hovered: pwdCancelMa.containsMouse
                                pressed: pwdCancelMa.pressed
                                retroRadius: 6
                                flatColor: pwdCancelMa.containsMouse ? theme.surfaceHover : "transparent"
                                flatBorder: theme.borderSubtle
                                Text {
                                    anchors.centerIn: parent
                                    text: "Cancel"
                                    color: theme.textMuted
                                    font.family: theme.fontFamily
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                }
                                MouseArea {
                                    id: pwdCancelMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.passwordPromptSsid = "";
                                        root.showPassword = false;
                                        passwordInput.text = "";
                                    }
                                }
                            }

                            RetroMetalButton {
                                width: (parent.width - 6) / 2
                                height: 24
                                isRetro: root.isRetro
                                isLight: theme.isLight
                                hovered: pwdOkMa.containsMouse
                                pressed: pwdOkMa.pressed
                                retroRadius: 6
                                opacity: (passwordInput.text.length > 0 && !root.busy) ? 1.0 : 0.45
                                flatColor: pwdOkMa.containsMouse ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.30) : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.18)
                                flatBorder: theme.blue
                                Text {
                                    anchors.centerIn: parent
                                    text: root.isConnecting ? "Connecting…" : "Connect"
                                    color: theme.blueLight
                                    font.family: theme.fontFamily
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    id: pwdOkMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: passwordInput.text.length > 0 && !root.busy
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.startConnect(root.passwordPromptSsid, passwordInput.text)
                                }
                            }
                        }
                    }
                }

                // 5. Error Feedback Banner
                Text {
                    visible: root.actionError !== ""
                    width: parent.width
                    text: root.actionError
                    wrapMode: Text.WordWrap
                    color: theme.red
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                }

                // 6. Nearby Available Networks List
                Column {
                    visible: root.wifiRadioOn && root.nearbyNetworks.length > 0
                    width: parent.width
                    spacing: 6

                    RowLayout {
                        width: parent.width
                        Text {
                            Layout.fillWidth: true
                            text: root.isRetro ? "Choose a Network..." : "Nearby Networks"
                            color: root.isRetro ? (theme.isLight ? "#4c566c" : "#8fa1b5") : theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: root.isRetro ? 12 : 11
                            font.weight: root.isRetro ? Font.Bold : Font.DemiBold
                        }
                        Text {
                            visible: !root.isRetro
                            text: root.nearbyNetworks.length
                            color: theme.textMuted
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    Rectangle {
                        width: parent.width
                        implicitHeight: nearbyScroll.height
                        radius: root.isRetro ? 10 : 8
                        color: root.isRetro ? (theme.isLight ? "#ffffff" : "#151e2b") : "transparent"
                        border.color: root.isRetro ? (theme.isLight ? "#b9c2ce" : "#243244") : "transparent"
                        border.width: root.isRetro ? 1 : 0
                        clip: true

                        ScrollView {
                            id: nearbyScroll
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            height: Math.min(nearbyList.implicitHeight, 190)
                            contentWidth: availableWidth
                            clip: true
                            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                        Column {
                            id: nearbyList
                            width: parent.width
                            spacing: root.isRetro ? 0 : 4

                            Repeater {
                                model: root.nearbyNetworks
                                delegate: Rectangle {
                                    id: netRow
                                    required property var modelData
                                    required property int index
                                    readonly property bool rowConnecting: root.isConnecting && root.connectingSsid === modelData.ssid
                                    width: nearbyList.width
                                    height: root.isRetro ? 36 : 30
                                    radius: root.isRetro ? 0 : 6
                                    color: netMa.containsMouse
                                           ? (root.isRetro ? (theme.isLight ? "#eef2f8" : "#1d293a") : theme.surfaceHover)
                                           : (modelData.active && !root.isRetro ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.12) : "transparent")
                                    border.color: (!root.isRetro && (modelData.active || rowConnecting)) ? theme.blueDeep : "transparent"
                                    border.width: root.isRetro ? 0 : 1

                                    Rectangle {
                                        visible: root.isRetro && netRow.index > 0
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 1
                                        color: theme.isLight ? "#e2e6ec" : "#233042"
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: root.isRetro ? 10 : 8
                                        anchors.rightMargin: root.isRetro ? 10 : 8
                                        spacing: 7

                                        Text {
                                            visible: root.isRetro && netRow.modelData.active
                                            text: "✓"
                                            color: theme.isLight ? "#324f85" : "#60a5fa"
                                            font.family: theme.fontFamily
                                            font.pixelSize: 13
                                            font.weight: Font.Bold
                                        }

                                        Text {
                                            visible: !root.isRetro
                                            text: netRow.modelData.signal >= 65 ? "󰤨" : netRow.modelData.signal >= 40 ? "󰤥" : "󰤢"
                                            font.family: "GeistMono Nerd Font Propo"
                                            font.pixelSize: 12
                                            color: netRow.modelData.active ? theme.blue : theme.textMuted
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: netRow.modelData.ssid
                                            elide: Text.ElideRight
                                            color: netRow.modelData.active
                                                   ? (root.isRetro ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.blueLight)
                                                   : theme.text
                                            font.family: theme.fontFamily
                                            font.pixelSize: root.isRetro ? 12 : 11
                                            font.weight: netRow.modelData.active ? Font.Bold : Font.Medium
                                        }

                                        Text {
                                            visible: netRow.modelData.security !== "Open" && !netRow.rowConnecting
                                            text: "󰌾"
                                            font.family: "GeistMono Nerd Font Propo"
                                            font.pixelSize: 10
                                            color: netRow.modelData.saved ? (root.isRetro ? theme.textSub : theme.blue) : theme.textDim
                                        }

                                        Text {
                                            visible: netRow.rowConnecting
                                            text: "Connecting…"
                                            color: root.isRetro ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.blueLight
                                            font.family: theme.fontFamily
                                            font.pixelSize: 10
                                        }

                                        Text {
                                            visible: root.isRetro && !netRow.rowConnecting
                                            text: netRow.modelData.signal >= 65 ? "󰤨" : netRow.modelData.signal >= 40 ? "󰤥" : "󰤢"
                                            font.family: "GeistMono Nerd Font Propo"
                                            font.pixelSize: 12
                                            color: netRow.modelData.active ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.textMuted
                                        }

                                        Text {
                                            visible: !root.isRetro && !netRow.rowConnecting
                                            text: netRow.modelData.band
                                            color: theme.textDim
                                            font.family: theme.fontFamily
                                            font.pixelSize: 10
                                        }

                                        Text {
                                            visible: !root.isRetro && !netRow.rowConnecting
                                            text: netRow.modelData.signal + "%"
                                            color: theme.textMuted
                                            font.family: theme.fontFamily
                                            font.pixelSize: 10
                                        }

                                        Text {
                                            visible: root.isRetro && !netRow.rowConnecting
                                            text: ">"
                                            color: theme.isLight ? "#9aa5b4" : "#64748b"
                                            font.family: theme.fontFamily
                                            font.pixelSize: 12
                                            font.weight: Font.Bold
                                        }
                                    }

                                    MouseArea {
                                        id: netMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: !root.busy
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (!netRow.modelData.active) {
                                                root.passwordPromptSsid = "";
                                                root.showPassword = false;
                                                passwordInput.text = "";
                                                root.startConnect(netRow.modelData.ssid, null);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        }
                    }
                }

                // 7. Action Buttons (Toggle Radio, Manage)
                Row {
                    width: parent.width
                    spacing: 8

                    // Manage (nmtui) Button (Full Width)
                    RetroMetalButton {
                        width: parent.width
                        height: 28
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: manageMouse.containsMouse
                        pressed: manageMouse.pressed
                        flatColor: manageMouse.containsMouse ? theme.surfaceHover : theme.surface
                        flatBorder: theme.blueDeep
                        flatRadius: theme.radiusSmall

                        Text {
                            anchors.centerIn: parent
                            text: "Manage Wi-Fi"
                            color: root.isRetro ? theme.text : theme.blueLight
                            font.pixelSize: 11
                            font.family: theme.fontFamily
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: manageMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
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
}
