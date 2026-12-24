import QtQuick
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
            if (!popupHover.containsMouse && !root.hoverPinned && root.activePopupId === "resources")
                root.togglePopup("resources");
        }
    }

    // Popup outro: keep the surface mapped ~450ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "resources"
    property bool popupOutro: false
    onPopupOpenChanged: if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    // Telemetry state
    property int cpuPct: 0
    property int ramPct: 0
    property real ramUsed: 0.0
    property real ramTotal: 0.0
    property int swapPct: 0
    property real swapUsed: 0.0
    property real swapTotal: 0.0
    property int tempC: 0
    property int fanRpm: 0
    property real freqGhz: 0.0
    property real freqMaxGhz: 0.0
    property int cores: 0
    property string loadAvg: ""
    property string uptimeStr: ""
    property bool thermaldActive: false
    property string cpuName: "Ultra 5"
    property string cpuFull: "System Telemetry"
    property var topProcs: []
    property string fetchError: ""
    property bool isRefreshing: false

    function refreshTelemetry() {
        if (!resProc.running) {
            resProc.running = true;
        }
    }

    onActivePopupIdChanged: {
        if (activePopupId === "resources") {
            refreshTelemetry();
        } else {
            root.hoverPinned = false;
        }
    }

    // Fetch resources
    Process {
        id: resProc
        command: [Quickshell.env("HOME") + "/.local/bin/hypr-resources"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.isRefreshing = false;
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.fetchError = "";
                    root.cpuPct = d.cpu || 0;
                    root.ramPct = d.ram_pct || 0;
                    root.ramUsed = d.ram_used || 0;
                    root.ramTotal = d.ram_total || 0;
                    root.swapPct = d.swap_pct || 0;
                    root.swapUsed = d.swap_used || 0;
                    root.swapTotal = d.swap_total || 0;
                    root.tempC = d.temp || 0;
                    if (d.fan !== undefined) root.fanRpm = d.fan;
                    if (d.freq !== undefined) root.freqGhz = d.freq;
                    if (d.freq_max !== undefined) root.freqMaxGhz = d.freq_max;
                    if (d.cores !== undefined) root.cores = d.cores;
                    if (d.load_avg !== undefined) root.loadAvg = d.load_avg;
                    if (d.uptime !== undefined) root.uptimeStr = d.uptime;
                    if (d.thermald !== undefined) root.thermaldActive = d.thermald;
                    if (d.cpu_name) root.cpuName = d.cpu_name;
                    if (d.cpu_full) root.cpuFull = d.cpu_full;
                    if (Array.isArray(d.top_procs)) root.topProcs = d.top_procs;
                } catch (e) {
                    root.fetchError = "Could not parse system telemetry.";
                }
            }
        }
        onExited: (exitCode) => {
            root.isRefreshing = false;
            if (exitCode !== 0 && root.fetchError === "") {
                root.fetchError = "Telemetry service unavailable.";
            }
        }
    }

    Timer {
        interval: root.activePopupId === "resources" ? 2000 : 6000
        running: true
        repeat: true
        onTriggered: root.refreshTelemetry()
    }

    // iOS 6 active-text blue in Retro (theme.blue* maps to red/orange there)
    property color normalAccent: root.isRetro ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.blueLight

    property color statusColor: {
        if (root.cpuPct >= 85 || root.ramPct >= 88 || root.tempC >= 96) return theme.red;
        if (root.cpuPct >= 60 || root.ramPct >= 75 || root.tempC >= 82) return theme.peach;
        return root.normalAccent;
    }

    property color tempColor: {
        if (root.tempC >= 96) return theme.red;
        if (root.tempC >= 82) return theme.peach;
        return root.normalAccent;
    }

    property color ramColor: {
        if (root.ramPct >= 85) return theme.red;
        if (root.ramPct >= 70) return theme.peach;
        return root.isRetro ? root.normalAccent : theme.blue;
    }

    // Lucide CPU icon
    property string iconDataUri: {
        let col = theme.urlColor(root.activePopupId === "resources" ? "#ffffff" : root.statusColor);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'>" +
               "<rect x='4' y='4' width='16' height='16' rx='2.5'/>" +
               "<rect x='9' y='9' width='6' height='6' rx='1' fill='" + col + "' stroke='none'/>" +
               "<path d='M9 1v3 M15 1v3 M9 20v3 M15 20v3 M20 9h3 M20 15h3 M1 9h3 M1 15h3'/>" +
               "</svg>";
    }

    BarPill {
        id: pill
        iconSource: root.iconDataUri
        text: "CPU " + root.cpuPct + "% · RAM " + root.ramPct + "%"
        subText: ""
        showText: root.activePopupId === "resources"
        accentColor: root.statusColor
        active: root.activePopupId === "resources"
        customPadding: 8

        onClicked: {
            if (root.activePopupId === "resources" && !root.hoverPinned) { root.hoverPinned = true; return; }
            root.hoverPinned = root.activePopupId !== "resources";
            root.togglePopup("resources");
        }
        onEntered: { hoverClose.stop(); if (root.activePopupId !== "resources") { root.hoverPinned = false; root.togglePopup("resources"); } }
        onExited: hoverClose.restart()
    }

    property int expandedProcPid: -1

    function isCoreSystemProc(name) {
        let low = (name || "").toLowerCase();
        return low === "hyprland" || low === "quickshell" || low === "systemd" || low === "pipewire" || low === "wireplumber" || low === "dbus-daemon" || low === "dbus-broker" || low === "kwin" || low === "xwayland";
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
                        text: "System"
                        color: "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }

                    RetroMetalButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 56
                        height: 26
                        isRetro: true
                        isLight: theme.isLight
                        hovered: retroSysRefMa.containsMouse
                        pressed: retroSysRefMa.pressed
                        retroRadius: 6

                        Text {
                            anchors.centerIn: parent
                            text: root.isRefreshing ? "..." : "Refresh"
                            color: "#ffffff"
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: retroSysRefMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.isRefreshing = true;
                                root.refreshTelemetry();
                            }
                        }
                    }
                }

                // 0b. Retro iOS 6 CPU Summary Row
                Rectangle {
                    visible: root.isRetro
                    width: parent.width
                    height: 42
                    radius: 10
                    color: theme.isLight ? "#ffffff" : "#151e2b"
                    border.color: theme.isLight ? "#b9c2ce" : "#243244"
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: root.cpuFull !== "" ? root.cpuFull : "Processor"
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: root.tempC > 0
                            text: root.tempC + "°C"
                            color: root.tempColor
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Bold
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
                                text: root.cpuFull !== "" ? root.cpuFull : "System Telemetry"
                                color: root.isRetro ? "#ffffff" : theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            // Live thermal pill badge
                            Rectangle {
                                visible: root.tempC > 0
                                Layout.preferredWidth: tempBadgeTxt.implicitWidth + 8
                                Layout.preferredHeight: 16
                                radius: 4
                                color: Qt.rgba(root.tempColor.r, root.tempColor.g, root.tempColor.b, 0.20)
                                border.color: root.tempColor
                                border.width: 1

                                Text {
                                    id: tempBadgeTxt
                                    anchors.centerIn: parent
                                    text: root.tempC + "°C"
                                    color: root.tempColor
                                    font.family: theme.fontFamily
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: {
                                let parts = [];
                                parts.push("CPU " + root.cpuPct + "%");
                                if (root.freqGhz > 0) parts.push(root.freqGhz.toFixed(2) + " GHz");
                                if (root.fanRpm > 0) parts.push((root.fanRpm / 1000).toFixed(1) + "k RPM");
                                return parts.join("  ·  ");
                            }
                            color: root.statusColor
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }

                    // Manual refresh icon button
                    RetroMetalButton {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: refreshMa.containsMouse
                        pressed: refreshMa.pressed
                        retroRadius: 13
                        flatColor: refreshMa.containsMouse ? theme.surfaceHover : theme.surface
                        flatBorder: theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: "󰑐"
                            font.family: "GeistMono Nerd Font Propo"
                            font.pixelSize: 13
                            color: root.isRefreshing ? theme.blue : theme.textMuted
                            rotation: root.isRefreshing ? 360 : 0
                            Behavior on rotation { NumberAnimation { duration: 500 } }
                        }

                        MouseArea {
                            id: refreshMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.isRefreshing = true;
                                root.refreshTelemetry();
                            }
                        }
                    }
                }

                // 2. Error Banner (if any)
                Rectangle {
                    visible: root.fetchError !== ""
                    width: parent.width
                    height: errRow.implicitHeight + 12
                    radius: theme.radiusSmall
                    color: Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.14)
                    border.color: Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.45)
                    border.width: 1

                    RowLayout {
                        id: errRow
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
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.fetchError
                            color: theme.red
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                // 3. CPU & RAM Progress Bars Card
                RetroWell {
                    width: parent.width
                    height: barsCol.implicitHeight + 20
                    isRetro: root.isRetro
                    isLight: theme.isLight
                    flatColor: theme.surface
                    flatBorder: theme.borderSubtle
                    flatRadius: theme.radiusSmall

                    Column {
                        id: barsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 10

                        // CPU Bar
                        Column {
                            width: parent.width
                            spacing: 5

                            RowLayout {
                                width: parent.width
                                Text {
                                    text: "Processor"
                                    color: theme.textSub
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: root.cpuPct + "%" + (root.cores > 0 ? ("  (" + root.cores + " threads)") : "")
                                    color: root.statusColor
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }

                            RetroProgressBar {
                                width: parent.width
                                value: root.cpuPct
                                isRetro: root.isRetro
                                isLight: theme.isLight
                                level: root.cpuPct >= 85 ? 2 : (root.cpuPct >= 60 ? 1 : 0)
                                flatTrackColor: Qt.rgba(1, 1, 1, 0.08)
                                flatFillStart: root.cpuPct >= 60 ? root.statusColor : theme.blueDeep
                                flatFillEnd: root.statusColor
                            }
                        }

                        // RAM Bar
                        Column {
                            width: parent.width
                            spacing: 5

                            RowLayout {
                                width: parent.width
                                Text {
                                    text: "Memory (RAM)"
                                    color: theme.textSub
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: root.ramUsed.toFixed(1) + " / " + root.ramTotal.toFixed(1) + " GB (" + root.ramPct + "%)"
                                    color: root.ramPct >= 70 ? root.ramColor : root.normalAccent
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }

                            RetroProgressBar {
                                width: parent.width
                                value: root.ramPct
                                isRetro: root.isRetro
                                isLight: theme.isLight
                                level: root.ramPct >= 85 ? 2 : (root.ramPct >= 70 ? 1 : 0)
                                flatTrackColor: Qt.rgba(1, 1, 1, 0.08)
                                flatFillStart: root.ramPct >= 70 ? root.ramColor : theme.blueDeep
                                flatFillEnd: root.ramColor
                            }
                        }
                    }
                }

                // 4. Top Active Processes (Grouped iOS 6 / Glass Card with expandable details)
                Column {
                    visible: root.topProcs.length > 0
                    width: parent.width
                    spacing: 6

                    RowLayout {
                        width: parent.width
                        Text {
                            Layout.fillWidth: true
                            text: root.isRetro ? "Top Processes" : "TOP PROCESSES (CLICK FOR DETAILS)"
                            color: root.isRetro ? (theme.isLight ? "#4c566c" : "#8fa1b5") : theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: root.isRetro ? 12 : 9
                            font.weight: Font.Bold
                        }
                        Text {
                            text: "CPU · MEM"
                            color: root.isRetro ? (theme.isLight ? "#4c566c" : "#8fa1b5") : theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: root.isRetro ? 10 : 9
                            font.weight: Font.Medium
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: procsCol.implicitHeight + 4
                        radius: root.isRetro ? 10 : theme.radiusSmall
                        color: root.isRetro ? (theme.isLight ? "#ffffff" : "#131c28") : theme.surface
                        border.color: root.isRetro ? (theme.isLight ? "#cbd5e1" : "#2c3b4f") : theme.borderSubtle
                        border.width: 1

                        readonly property color divCol: root.isRetro ? (theme.isLight ? "#e2e8f0" : "#1e293b") : Qt.rgba(1, 1, 1, 0.08)

                        ColumnLayout {
                            id: procsCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 2
                            spacing: 0

                            Repeater {
                                model: root.topProcs
                                delegate: ColumnLayout {
                                    required property var modelData
                                    required property int index
                                    readonly property bool isExp: modelData.pid !== undefined && modelData.pid === root.expandedProcPid
                                    readonly property bool isCore: root.isCoreSystemProc(modelData.name)
                                    Layout.fillWidth: true
                                    spacing: 0

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 30
                                        color: procMa.containsMouse ? (root.isRetro ? (theme.isLight ? "#f1f5f9" : "#1b2738") : Qt.rgba(1, 1, 1, 0.05)) : "transparent"

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            spacing: 8

                                            Text {
                                                text: isExp ? "▾" : "▸"
                                                color: theme.textDim
                                                font.pixelSize: 10
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.name
                                                color: theme.text
                                                font.family: theme.fontFamily
                                                font.pixelSize: 11
                                                font.weight: Font.Medium
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                text: modelData.cpu.toFixed(1) + "%"
                                                color: modelData.cpu >= 50 ? theme.peach : root.normalAccent
                                                font.family: theme.fontFamily
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                            }
                                            Text {
                                                text: modelData.mem.toFixed(1) + "%"
                                                color: theme.textMuted
                                                font.family: theme.fontFamily
                                                font.pixelSize: 10
                                                Layout.preferredWidth: 36
                                                horizontalAlignment: Text.AlignRight
                                            }
                                        }

                                        MouseArea {
                                            id: procMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.pid !== undefined) {
                                                    root.expandedProcPid = (root.expandedProcPid === modelData.pid) ? -1 : modelData.pid;
                                                }
                                            }
                                        }
                                    }

                                    // Expanded Process Details + Safe Close button
                                    Rectangle {
                                        visible: isExp
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: expCol.implicitHeight + 12
                                        color: root.isRetro ? (theme.isLight ? "#f8fafc" : "#0e1520") : Qt.rgba(0, 0, 0, 0.25)

                                        ColumnLayout {
                                            id: expCol
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            spacing: 5

                                            Text {
                                                Layout.fillWidth: true
                                                text: "PID " + (modelData.pid || "?") + " • " + (modelData.cmd || modelData.name)
                                                color: theme.textMuted
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 9
                                                wrapMode: Text.WrapAnywhere
                                                maximumLineCount: 2
                                                elide: Text.ElideRight
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 6
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: isCore ? "Core system process (keep running)" : "User process (safe to close if stuck)"
                                                    color: isCore ? theme.peach : theme.textDim
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: 9
                                                }
                                                RetroMetalButton {
                                                    visible: !isCore && modelData.pid > 0
                                                    width: 72; height: 22
                                                    isRetro: root.isRetro; isLight: theme.isLight
                                                    hovered: killMa.containsMouse; pressed: killMa.pressed
                                                    flatColor: killMa.containsMouse ? Qt.rgba(239/255, 68/255, 68/255, 0.28) : Qt.rgba(239/255, 68/255, 68/255, 0.14)
                                                    flatBorder: theme.red
                                                    flatRadius: 5
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "Close"
                                                        color: theme.red
                                                        font.family: theme.fontFamily
                                                        font.pixelSize: 10
                                                        font.weight: Font.Bold
                                                    }
                                                    MouseArea {
                                                        id: killMa
                                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            Quickshell.execDetached(["kill", String(modelData.pid)]);
                                                            root.expandedProcPid = -1;
                                                            root.refreshTelemetry();
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        visible: index < root.topProcs.length - 1
                                        Layout.fillWidth: true
                                        height: 1
                                        color: procsCol.parent.divCol
                                    }
                                }
                            }
                        }
                    }
                }

                // 5. Action Button (Open btop)
                RetroMetalButton {
                    width: parent.width
                    height: 30
                    isRetro: root.isRetro
                    isLight: theme.isLight
                    hovered: btopMa.containsMouse
                    pressed: btopMa.pressed
                    flatColor: btopMa.containsMouse ? theme.surfaceHover : theme.surface
                    flatBorder: btopMa.containsMouse ? theme.blue : theme.blueDeep
                    flatRadius: theme.radiusSmall

                    Text {
                        anchors.centerIn: parent
                        text: "Open btop"
                        color: root.isRetro ? theme.text : theme.blueLight
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        id: btopMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.togglePopup("");
                            Quickshell.execDetached(["kitty", "--class", "btop-popup", "-e", "btop"]);
                        }
                    }
                }
            }
        }
    }
}
