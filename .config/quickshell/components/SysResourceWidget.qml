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
        interval: root.activePopupId === "resources" ? 2000 : 3000
        running: true
        repeat: true
        onTriggered: root.refreshTelemetry()
    }

    property color statusColor: {
        if (root.cpuPct >= 85 || root.ramPct >= 88 || root.tempC >= 88) return theme.red;
        if (root.cpuPct >= 60 || root.ramPct >= 75 || root.tempC >= 75) return theme.peach;
        return theme.blueLight;
    }

    property color tempColor: {
        if (root.tempC >= 85) return theme.red;
        if (root.tempC >= 70) return theme.peach;
        return theme.blueLight;
    }

    property color ramColor: {
        if (root.ramPct >= 85) return theme.red;
        if (root.ramPct >= 70) return theme.peach;
        return theme.blue;
    }

    // Lucide CPU icon
    property string iconDataUri: {
        let col = theme.urlColor(root.statusColor);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'>" +
               "<rect x='4' y='4' width='16' height='16' rx='2.5'/>" +
               "<rect x='9' y='9' width='6' height='6' rx='1' fill='" + col + "' stroke='none'/>" +
               "<path d='M9 1v3 M15 1v3 M9 20v3 M15 20v3 M20 9h3 M20 15h3 M1 9h3 M1 15h3'/>" +
               "</svg>";
    }

    BarPill {
        id: pill
        iconSource: root.iconDataUri
        text: root.cpuPct + "%"
        subText: root.ramUsed > 0 ? root.ramUsed.toFixed(1) + "G" : ""
        accentColor: root.statusColor
        active: root.activePopupId === "resources"
        customPadding: 8

        onClicked: root.togglePopup("resources")
    }

    PopupWindow {
        id: popup
        anchor.window: root.parentWindow
        anchor.item: pill
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 8

        visible: root.activePopupId === "resources"
        implicitWidth: 320
        implicitHeight: cardLayout.implicitHeight + 36
        color: "transparent"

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
            }

            opacity: popup.visible ? 1.0 : 0.0
            scale: popup.visible ? 1.0 : 0.95
            transformOrigin: Item.Top
            transform: Translate {
                y: popup.visible ? 0 : -6
                Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            }

            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

            Column {
                id: cardLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 11

                // 1. Header (matches WifiWidget & BatteryWidget)
                RowLayout {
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
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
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

                            Rectangle {
                                width: parent.width
                                height: 6
                                radius: 3
                                color: Qt.rgba(1, 1, 1, 0.08)

                                Rectangle {
                                    width: Math.max(4, parent.width * (Math.min(100, root.cpuPct) / 100.0))
                                    height: parent.height
                                    radius: 3
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: root.cpuPct >= 60 ? root.statusColor : theme.blueDeep }
                                        GradientStop { position: 1.0; color: root.statusColor }
                                    }
                                    Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                                }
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
                                    color: root.ramPct >= 70 ? root.ramColor : theme.blueLight
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 6
                                radius: 3
                                color: Qt.rgba(1, 1, 1, 0.08)

                                Rectangle {
                                    width: Math.max(4, parent.width * (Math.min(100, root.ramPct) / 100.0))
                                    height: parent.height
                                    radius: 3
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: root.ramPct >= 70 ? root.ramColor : theme.blueDeep }
                                        GradientStop { position: 1.0; color: root.ramColor }
                                    }
                                    Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                                }
                            }
                        }
                    }
                }

                // 4. Hardware & System Telemetry Box (matches BatteryWidget & WifiWidget)
                RetroWell {
                    width: parent.width
                    height: detailsCol.implicitHeight + 18
                    isRetro: root.isRetro
                    isLight: theme.isLight
                    flatColor: theme.surface
                    flatBorder: theme.borderSubtle
                    flatRadius: theme.radiusSmall

                    Column {
                        id: detailsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 6

                        // Clock Speed
                        RowLayout {
                            visible: root.freqGhz > 0
                            width: parent.width
                            spacing: 8
                            Text {
                                text: "Clock Speed:"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: root.freqGhz.toFixed(2) + " GHz" + (root.freqMaxGhz > 0 ? (" / " + root.freqMaxGhz.toFixed(1) + " GHz") : "")
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }

                        // Fan Speed
                        RowLayout {
                            width: parent.width
                            spacing: 8
                            Text {
                                text: "Cooling Fan:"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: root.fanRpm > 0 ? (root.fanRpm + " RPM") : "Passive / Idle"
                                color: root.fanRpm >= 4500 ? theme.peach : theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }

                        // Swap
                        RowLayout {
                            visible: root.swapTotal > 0
                            width: parent.width
                            spacing: 8
                            Text {
                                text: "Swap:"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: root.swapUsed.toFixed(1) + " / " + root.swapTotal.toFixed(1) + " GB (" + root.swapPct + "%)"
                                color: root.swapPct >= 60 ? theme.peach : theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }

                        // Load Average
                        RowLayout {
                            visible: root.loadAvg !== ""
                            width: parent.width
                            spacing: 8
                            Text {
                                text: "Load Average:"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: root.loadAvg
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }

                        // Uptime & Thermal
                        RowLayout {
                            visible: root.uptimeStr !== ""
                            width: parent.width
                            spacing: 8
                            Text {
                                text: "Uptime:"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: root.uptimeStr + (root.thermaldActive ? "  ·  thermald" : "")
                                color: theme.blueLight
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }
                    }
                }

                // 5. Top Active Processes
                Column {
                    visible: root.topProcs.length > 0
                    width: parent.width
                    spacing: 6

                    RowLayout {
                        width: parent.width
                        Text {
                            Layout.fillWidth: true
                            text: "Top Processes"
                            color: theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: "CPU · MEM"
                            color: theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.Medium
                        }
                    }

                    RetroWell {
                        width: parent.width
                        height: procsCol.implicitHeight + 12
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        flatColor: theme.surface
                        flatBorder: theme.borderSubtle
                        flatRadius: theme.radiusSmall

                        Column {
                            id: procsCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 6
                            spacing: 4

                            Repeater {
                                model: root.topProcs
                                delegate: RowLayout {
                                    required property var modelData
                                    width: procsCol.width
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.name
                                        color: theme.text
                                        font.family: theme.fontFamily
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: modelData.cpu.toFixed(1) + "%"
                                        color: modelData.cpu >= 50 ? theme.peach : theme.blueLight
                                        font.family: theme.fontFamily
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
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
                            }
                        }
                    }
                }

                // 6. Action Buttons (matches WifiWidget footer)
                Row {
                    width: parent.width
                    spacing: 8

                    // Open btop Monitor
                    RetroMetalButton {
                        width: (parent.width - 8) / 2
                        height: 28
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: btopMa.containsMouse
                        pressed: btopMa.pressed
                        flatColor: btopMa.containsMouse ? theme.surfaceHover : theme.surface
                        flatBorder: btopMa.containsMouse ? theme.blue : theme.blueDeep
                        flatRadius: theme.radiusSmall
                        accentEdge: theme.blueDeep

                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: "Open btop"
                            color: theme.blueLight
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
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

                    // Laptop Diagnostics Report
                    RetroMetalButton {
                        width: (parent.width - 8) / 2
                        height: 28
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: reportMa.containsMouse
                        pressed: reportMa.pressed
                        flatColor: reportMa.containsMouse ? theme.surfaceHover : theme.surface
                        flatBorder: reportMa.containsMouse ? theme.blue : theme.borderSubtle
                        flatRadius: theme.radiusSmall

                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: "Laptop Report"
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: reportMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.togglePopup("");
                                Quickshell.execDetached([
                                    "kitty", "--class", "btop-popup", "--title", "Laptop Report",
                                    "-e", "bash", "-lc", "laptop-report; echo ''; read -n 1 -s -r -p 'Press any key to close...'"
                                ]);
                            }
                        }
                    }
                }
            }
        }
    }
}
