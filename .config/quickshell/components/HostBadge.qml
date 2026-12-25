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

    // Official Arch Linux accurate SVG scaled to match standard icon size
    property string archSvgUri: {
        let col = theme.urlColor(theme.blue);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'><g transform='translate(13.1, 12) scale(0.78) translate(-10.15, -12.1)'><path d='M11.39.605C10.376 3.092 9.764 4.72 8.635 7.132c.693.734 1.543 1.589 2.923 2.554-1.484-.61-2.496-1.224-3.252-1.86C6.86 10.842 4.596 15.138 0 23.395c3.612-2.085 6.412-3.37 9.021-3.862a6.61 6.61 0 01-.171-1.547l.003-.115c.058-2.315 1.261-4.095 2.687-3.973 1.426.12 2.534 2.096 2.478 4.409a6.52 6.52 0 01-.146 1.243c2.58.505 5.352 1.787 8.914 3.844-.702-1.293-1.33-2.459-1.929-3.57-.943-.73-1.926-1.682-3.933-2.713 1.38.359 2.367.772 3.137 1.234-6.09-11.334-6.582-12.84-8.67-17.74z' fill='" + col + "'/></g></svg>";
    }

    property string archPillSvgUri: {
        let col = theme.urlColor(root.activePopupId === "host" ? "#ffffff" : theme.blue);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'><g transform='translate(14.0, 12) scale(0.78) translate(-10.15, -12.1)'><path d='M11.39.605C10.376 3.092 9.764 4.72 8.635 7.132c.693.734 1.543 1.589 2.923 2.554-1.484-.61-2.496-1.224-3.252-1.86C6.86 10.842 4.596 15.138 0 23.395c3.612-2.085 6.412-3.37 9.021-3.862a6.61 6.61 0 01-.171-1.547l.003-.115c.058-2.315 1.261-4.095 2.687-3.973 1.426.12 2.534 2.096 2.478 4.409a6.52 6.52 0 01-.146 1.243c2.58.505 5.352 1.787 8.914 3.844-.702-1.293-1.33-2.459-1.929-3.57-.943-.73-1.926-1.682-3.933-2.713 1.38.359 2.367.772 3.137 1.234-6.09-11.334-6.582-12.84-8.67-17.74z' fill='" + col + "'/></g></svg>";
    }

    // Telemetry state
    property string kernelVer: "Linux"
    property string uptimeStr: "Online"
    property string pkgsCount: "pacman"
    property string cpuModel: "Intel Ultra"
    property string ramInfo: "RAM"
    property string hostName: "ferram@ferram"
    property string hwModel: "HUAWEI MateBook 14"
    property string wmName: "Hyprland Wayland"
    property int pendingUpdates: 0
    property bool checkingUpdates: false

    // Night light state (hypr-night-mode + hyprsunset IPC)
    property bool nightOn: false
    property int nightTemp: 4200
    readonly property int nightTempMin: 2500
    readonly property int nightTempMax: 6500

    // Laptop standby clock state (shell.qml IPC target "standby")
    property bool standbyActive: false

    // Hover-open: hovering reveals the popup unpinned; a click pins it open
    // so it survives mouse-leave (e.g. while typing in a field).
    property bool hoverPinned: false
    onActivePopupIdChanged: if (root.activePopupId !== "host") root.hoverPinned = false

    Timer {
        id: hoverClose
        interval: 400
        onTriggered: {
            if (!popupHover.containsMouse && !root.hoverPinned && root.activePopupId === "host")
                root.togglePopup("host");
        }
    }

    // Popup outro: keep the surface mapped ~450ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "host"
    property bool popupOutro: false
    onPopupOpenChanged: if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    function activatePopup(pinned) {
        root.hoverPinned = pinned;
        sysInfoProc.running = true;
        nightStatusProc.running = true;
        standbyStatusProc.running = true;
        if (!updatesProc.running) {
            root.checkingUpdates = true;
            updatesProc.running = true;
        }
        root.togglePopup("host");
    }

    Process {
        id: standbyStatusProc
        command: ["qs", "ipc", "call", "standby", "isActive"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.standbyActive = (text.trim().toLowerCase() === "true");
            }
        }
    }

    Process {
        id: nightStatusProc
        command: ["bash", "-c", "/home/ferram/.local/bin/hypr-night-mode status; /home/ferram/.local/bin/hypr-night-mode temp"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length > 0) root.nightOn = (lines[0].trim() === "on");
                if (lines.length > 1) {
                    let t = parseInt(lines[1].trim(), 10);
                    if (!isNaN(t)) root.nightTemp = t;
                }
            }
        }
    }

    Process {
        id: nightToggleProc
        command: ["/home/ferram/.local/bin/hypr-night-mode", "toggle"]
        onExited: nightStatusProc.running = true
    }

    Process {
        id: nightTempProc
        command: ["true"]
    }

    Timer {
        id: nightTempDebounce
        interval: 200
        onTriggered: {
            nightTempProc.command = ["/home/ferram/.local/bin/hypr-night-mode", "temp", String(root.nightTemp)];
            nightTempProc.running = true;
        }
    }

    Process {
        id: updatesProc
        command: ["bash", "-c", "checkupdates 2>/dev/null | wc -l"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.checkingUpdates = false;
                let n = parseInt(text.trim(), 10);
                root.pendingUpdates = isNaN(n) ? 0 : n;
            }
        }
        onExited: root.checkingUpdates = false
    }

    Process {
        id: sysInfoProc
        command: ["/home/ferram/.local/bin/hypr-telemetry"]
        running: true
        stdout: StdioCollector {
            onTextChanged: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    if (d.kernel) root.kernelVer = d.kernel;
                    if (d.uptime) root.uptimeStr = d.uptime;
                    if (d.pkgs) root.pkgsCount = d.pkgs;
                    if (d.cpu) root.cpuModel = d.cpu;
                    if (d.ram) root.ramInfo = d.ram;
                    if (d.host) root.hwModel = d.host;
                    if (d.user) root.hostName = d.user;
                    if (d.wm) root.wmName = d.wm;
                } catch(e) {}
            }
        }
    }

    BarPill {
        id: pill
        iconSource: root.archPillSvgUri
        iconOffsetX: 2
        text: "Arch"
        showText: pill.hovered || root.activePopupId === "host"
        customPadding: 14
        accentColor: theme.blue
        active: root.activePopupId === "host"
        pulsingIcon: root.activePopupId === "host"

        onClicked: {
            if (root.activePopupId === "host" && !root.hoverPinned) { root.hoverPinned = true; return; }
            root.activatePopup(root.activePopupId !== "host");
        }
        onEntered: { hoverClose.stop(); if (root.activePopupId !== "host") root.activatePopup(false); }
        onExited: hoverClose.restart()
    }

    // Clean Obsidian Frosted Glass Popover
    PopupWindow {
        id: popup
        anchor.window: root.parentWindow
        anchor.item: pill
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 0

        visible: root.popupOpen || root.popupOutro
        implicitWidth: 320
        implicitHeight: cardContent.implicitHeight + 20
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
            id: mainCard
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
            clip: true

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
                id: cardContent
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                spacing: 10

                // 0. Retro iOS 6 Navigation Bar
                Item {
                    visible: root.isRetro
                    width: parent.width
                    height: 44

                    Text {
                        anchors.centerIn: parent
                        text: "Arch Linux"
                        color: "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }
                }

                // 0b. Retro iOS 6 Host Summary Card
                Rectangle {
                    visible: root.isRetro
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    height: retroHostCol.implicitHeight + 16
                    radius: 10
                    color: theme.isLight ? "#ffffff" : "#151e2b"
                    border.color: theme.isLight ? "#b9c2ce" : "#243244"
                    border.width: 1

                    Column {
                        id: retroHostCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 2

                        Text {
                            text: root.hwModel + " · " + root.hostName
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                            width: parent.width
                        }

                        Text {
                            text: root.cpuModel + " · " + root.ramInfo
                            color: theme.textSub
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }
                }

                // 0c. Retro iOS 6 Grouped System Info Table
                Rectangle {
                    visible: root.isRetro
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    height: retroInfoCol.implicitHeight + 2
                    radius: 10
                    color: theme.isLight ? "#ffffff" : "#151e2b"
                    border.color: theme.isLight ? "#b9c2ce" : "#243244"
                    border.width: 1
                    clip: true

                    readonly property color divCol: theme.isLight ? "#e2e6ec" : "#233042"

                    Column {
                        id: retroInfoCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 1
                        spacing: 0

                        RowLayout {
                            width: parent.width
                            height: 32
                            Text { Layout.leftMargin: 12; text: "Kernel"; color: theme.textSub; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium }
                            Item { Layout.fillWidth: true }
                            Text { Layout.rightMargin: 12; text: root.kernelVer; color: theme.text; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }
                        }
                        Rectangle { width: parent.width; height: 1; color: parent.parent.divCol }

                        RowLayout {
                            width: parent.width
                            height: 32
                            Text { Layout.leftMargin: 12; text: "Uptime"; color: theme.textSub; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium }
                            Item { Layout.fillWidth: true }
                            Text { Layout.rightMargin: 12; text: root.uptimeStr; color: theme.text; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }
                        }
                        Rectangle { width: parent.width; height: 1; color: parent.parent.divCol }

                        RowLayout {
                            width: parent.width
                            height: 32
                            Text { Layout.leftMargin: 12; text: "Packages"; color: theme.textSub; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium }
                            Item { Layout.fillWidth: true }
                            Text { Layout.rightMargin: 12; text: root.pkgsCount; color: theme.text; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }
                        }
                        Rectangle { width: parent.width; height: 1; color: parent.parent.divCol }

                        RowLayout {
                            width: parent.width
                            height: 32
                            Text { Layout.leftMargin: 12; text: "Compositor"; color: theme.textSub; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium }
                            Item { Layout.fillWidth: true }
                            Text { Layout.rightMargin: 12; text: root.wmName; color: theme.text; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }
                        }
                        Rectangle { width: parent.width; height: 1; color: parent.parent.divCol }

                        Rectangle {
                            width: parent.width
                            height: 34
                            color: retroUpdMa.containsMouse ? (theme.isLight ? "#eef2f8" : "#1d293a") : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 6
                                Text { text: "Updates"; color: theme.textSub; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: root.checkingUpdates ? "Checking..." : (root.pendingUpdates > 0 ? (root.pendingUpdates + " available") : "Up to date")
                                    color: root.pendingUpdates > 0 ? theme.peach : theme.text
                                    font.family: theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                                Text { text: ">"; color: theme.isLight ? "#9aa5b4" : "#64748b"; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Bold }
                            }
                            MouseArea {
                                id: retroUpdMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.togglePopup("");
                                    Quickshell.execDetached(["kitty", "-e", "bash", "-c", "paru -Syu; read -p 'Press Enter to close...'"]);
                                }
                            }
                        }
                    }
                }

                // 0d. Retro iOS 6 Grouped Actions Table
                Rectangle {
                    visible: root.isRetro
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    height: retroActCol.implicitHeight + 2
                    radius: 10
                    color: theme.isLight ? "#ffffff" : "#151e2b"
                    border.color: theme.isLight ? "#b9c2ce" : "#243244"
                    border.width: 1
                    clip: true

                    readonly property color divCol: theme.isLight ? "#e2e6ec" : "#233042"

                    Column {
                        id: retroActCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 1
                        spacing: 0

                        // Night Light toggle row
                        Rectangle {
                            width: parent.width
                            height: 34
                            color: "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 8
                                Text { Layout.fillWidth: true; text: "Night Light"; color: theme.text; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Bold }
                                Text {
                                    visible: root.nightOn
                                    text: root.nightTemp + "K"
                                    color: "#f59e0b"
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                                RetroSwitch {
                                    checked: root.nightOn
                                    busy: nightToggleProc.running
                                    onToggled: nightToggleProc.running = true
                                }
                            }
                        }
                        Rectangle { width: parent.width; height: 1; color: parent.parent.divCol; visible: root.nightOn }

                        // Warmth slider row (visible while Night Light is on)
                        Rectangle {
                            visible: root.nightOn
                            width: parent.width
                            height: visible ? 44 : 0
                            color: "transparent"
                            clip: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                anchors.topMargin: 6
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Warm"; color: "#f59e0b"; font.family: theme.fontFamily; font.pixelSize: 10; font.weight: Font.DemiBold }
                                    Item { Layout.fillWidth: true }
                                    Text { text: "Cool"; color: theme.isLight ? "#9aa5b4" : "#64748b"; font.family: theme.fontFamily; font.pixelSize: 10; font.weight: Font.DemiBold }
                                }

                                Rectangle {
                                    id: retroTempTrack
                                    Layout.fillWidth: true
                                    height: 16
                                    radius: 8
                                    clip: true
                                    border.color: theme.isLight ? "#b9c2ce" : "#243244"
                                    border.width: 1
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "#ea580c" }
                                        GradientStop { position: 0.55; color: "#f59e0b" }
                                        GradientStop { position: 1.0; color: "#cbd5e1" }
                                    }

                                    Rectangle {
                                        id: retroTempThumb
                                        width: 14
                                        height: 14
                                        radius: 7
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: Math.round((root.nightTemp - root.nightTempMin)
                                            / (root.nightTempMax - root.nightTempMin)
                                            * (retroTempTrack.width - width))
                                        color: "#ffffff"
                                        border.color: "#94a3b8"
                                        border.width: 1
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        function applyX(mx) {
                                            let ratio = Math.max(0, Math.min(1, mx / retroTempTrack.width));
                                            let t = root.nightTempMin + ratio * (root.nightTempMax - root.nightTempMin);
                                            root.nightTemp = Math.round(t / 50) * 50;
                                            nightTempDebounce.restart();
                                        }
                                        onPressed: (m) => applyX(m.x)
                                        onPositionChanged: (m) => { if (pressed) applyX(m.x); }
                                    }
                                }
                            }
                        }
                        Rectangle { width: parent.width; height: 1; color: parent.parent.divCol }

                        // Standby Clock quick action
                        Rectangle {
                            width: parent.width
                            height: 34
                            color: retroStbyMa.containsMouse ? (theme.isLight ? "#eef2f8" : "#1d293a") : "transparent"
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 6
                                Text { Layout.fillWidth: true; text: "Standby Clock"; color: theme.text; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Bold }
                                Text {
                                    visible: root.standbyActive
                                    text: "On"
                                    color: "#f59e0b"
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                                Text { text: ">"; color: theme.isLight ? "#9aa5b4" : "#64748b"; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Bold }
                            }
                            MouseArea {
                                id: retroStbyMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { root.togglePopup(""); Quickshell.execDetached(["qs", "ipc", "call", "standby", "activate"]); }
                            }
                        }
                        Rectangle { width: parent.width; height: 1; color: parent.parent.divCol }

                        Rectangle {
                            width: parent.width
                            height: 34
                            color: retroSndMa.containsMouse ? (theme.isLight ? "#eef2f8" : "#1d293a") : "transparent"
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                Text { Layout.fillWidth: true; text: "Settings"; color: theme.text; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Bold }
                                Text { text: ">"; color: theme.isLight ? "#9aa5b4" : "#64748b"; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Bold }
                            }
                            MouseArea {
                                id: retroSndMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { root.togglePopup(""); Quickshell.execDetached(["/home/ferram/.local/bin/settings"]); }
                            }
                        }
                        Rectangle { width: parent.width; height: 1; color: parent.parent.divCol }

                        Rectangle {
                            width: parent.width
                            height: 34
                            color: retroRelMa.containsMouse ? (theme.isLight ? "#eef2f8" : "#1d293a") : "transparent"
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                Text { Layout.fillWidth: true; text: "Full Reload"; color: theme.text; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Bold }
                                Text { text: ">"; color: theme.isLight ? "#9aa5b4" : "#64748b"; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Bold }
                            }
                            MouseArea {
                                id: retroRelMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["bash", "-lc", "hyprctl reload && systemctl --user restart quickshell.service"])
                            }
                        }
                    }
                }

                // 1. Sleek Minimalist Geometric Arc Banner (Glass mode)
                Rectangle {
                    visible: !root.isRetro
                    id: heroBanner
                    width: parent.width
                    height: 125
                    color: Qt.rgba(0, 0, 0, 0.35)
                    clip: true

                    Canvas {
                        id: animCanvas
                        anchors.fill: parent

                        property real angle1: 0
                        property real angle2: 0
                        property real pulse: 0

                        onPaint: {
                            let ctx = getContext("2d");
                            let w = width;
                            let h = height;
                            let cx = w / 2;
                            let cy = h / 2;

                            ctx.clearRect(0, 0, w, h);

                            // Soft radial ambient glow (breathing Arc Reactor core)
                            let pScale = 0.85 + 0.15 * Math.sin(pulse);
                            let grad = ctx.createRadialGradient(cx, cy, 6, cx, cy, 54 * pScale);
                            grad.addColorStop(0, Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.26).toString());
                            grad.addColorStop(0.6, Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.07).toString());
                            grad.addColorStop(1, "transparent");
                            ctx.fillStyle = grad;
                            ctx.beginPath();
                            ctx.arc(cx, cy, 54 * pScale, 0, Math.PI * 2);
                            ctx.fill();

                            // Precision Outer Ring (r = 46, slow rotation)
                            ctx.save();
                            ctx.translate(cx, cy);
                            ctx.rotate(angle1);
                            ctx.strokeStyle = "rgba(255, 255, 255, 0.12)";
                            ctx.lineWidth = 1;
                            // 4 subtle segmented arcs
                            for (let i = 0; i < 4; i++) {
                                let a = i * (Math.PI / 2);
                                ctx.beginPath();
                                ctx.arc(0, 0, 46, a + 0.15, a + (Math.PI / 2) - 0.15);
                                ctx.stroke();
                            }
                            // Single sleek orbit node
                            ctx.fillStyle = theme.blueLight.toString();
                            ctx.beginPath();
                            ctx.arc(46, 0, 2, 0, Math.PI * 2);
                            ctx.fill();
                            ctx.restore();

                            // Precision Inner Ring (r = 34, counter-rotation)
                            ctx.save();
                            ctx.translate(cx, cy);
                            ctx.rotate(angle2);
                            ctx.strokeStyle = Qt.rgba(theme.blueLight.r, theme.blueLight.g, theme.blueLight.b, 0.40).toString();
                            ctx.lineWidth = 1;
                            // 3 subtle arcs
                            for (let j = 0; j < 3; j++) {
                                let a = j * (Math.PI * 2 / 3);
                                ctx.beginPath();
                                ctx.arc(0, 0, 34, a + 0.2, a + (Math.PI * 2 / 3) - 0.4);
                                ctx.stroke();
                            }
                            ctx.restore();

                            // 4 cardinal micro tick marks (r = 52)
                            ctx.strokeStyle = "rgba(255, 255, 255, 0.20)";
                            ctx.lineWidth = 1;
                            let ticks = [0, Math.PI / 2, Math.PI, Math.PI * 1.5];
                            for (let k = 0; k < ticks.length; k++) {
                                let t = ticks[k];
                                ctx.beginPath();
                                ctx.moveTo(cx + Math.cos(t) * 49, cy + Math.sin(t) * 49);
                                ctx.lineTo(cx + Math.cos(t) * 53, cy + Math.sin(t) * 53);
                                ctx.stroke();
                            }
                        }

                        Timer {
                            id: animTimer
                            interval: 33
                            running: popup.visible
                            repeat: true
                            onTriggered: {
                                animCanvas.angle1 += 0.008;
                                animCanvas.angle2 -= 0.014;
                                animCanvas.pulse += 0.05;
                                animCanvas.requestPaint();
                            }
                        }
                    }

                    // Center Medallion: Frosted glass circle holding Arch logo
                    Rectangle {
                        anchors.centerIn: parent
                        width: 44
                        height: 44
                        radius: 22
                        color: Qt.rgba(0, 0, 0, 0.55)
                        border.color: theme.border
                        border.width: 1

                        Image {
                            source: root.archSvgUri
                            anchors.centerIn: parent
                            width: 24
                            height: 24
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true

                            SequentialAnimation on scale {
                                running: popup.visible
                                loops: Animation.Infinite
                                NumberAnimation { from: 1.0; to: 1.06; duration: 1600; easing.type: Easing.InOutSine }
                                NumberAnimation { from: 1.06; to: 1.0; duration: 1600; easing.type: Easing.InOutSine }
                            }
                        }
                    }

                    // Bottom divider line
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: theme.borderSubtle
                    }
                }

                // 2. Clean Host Header (Glass mode)
                Column {
                    visible: !root.isRetro
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 2

                    Text {
                        text: "Arch Linux"
                        color: theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: root.hwModel + " • " + root.hostName
                        color: root.isRetro ? "#cbd5e1" : theme.textMuted
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        width: parent.width
                    }

                    Text {
                        text: root.cpuModel + " • " + root.ramInfo
                        color: root.isRetro ? "#94a3b8" : theme.textDim
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        width: parent.width
                    }
                }

                // 3. Telemetry 2x2 Clean Frosted Glass Cards
                Grid {
                    visible: !root.isRetro
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    columns: 2
                    spacing: 8

                    // Card 3: Kernel
                    RetroWell {
                        width: (parent.width - 8) / 2
                        height: 48
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        flatColor: theme.surface
                        flatBorder: theme.borderSubtle
                        flatRadius: theme.radiusSmall

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 2

                            Text {
                                text: "KERNEL"
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                            Text {
                                text: root.kernelVer
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }
                    }

                    // Card 4: Uptime
                    RetroWell {
                        width: (parent.width - 8) / 2
                        height: 48
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        flatColor: theme.surface
                        flatBorder: theme.borderSubtle
                        flatRadius: theme.radiusSmall

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 2

                            Text {
                                text: "UPTIME"
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                            Text {
                                text: root.uptimeStr
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }
                    }

                    // Card 5: Packages
                    RetroWell {
                        width: (parent.width - 8) / 2
                        height: 48
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        flatColor: theme.surface
                        flatBorder: theme.borderSubtle
                        flatRadius: theme.radiusSmall

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 2

                            Text {
                                text: "PACKAGES"
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                            Text {
                                text: root.pkgsCount
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }
                    }

                    // Card 6: Compositor
                    RetroWell {
                        width: (parent.width - 8) / 2
                        height: 48
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        flatColor: theme.surface
                        flatBorder: theme.borderSubtle
                        flatRadius: theme.radiusSmall

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 2

                            Text {
                                text: "COMPOSITOR"
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                            Text {
                                text: root.wmName
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }
                    }
                }

                // 4. Updates Status & Quick Settings Actions (Glass mode)
                Column {
                    visible: !root.isRetro
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 8

                    RetroMetalButton {
                        width: parent.width
                        height: 32
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: updMa.containsMouse
                        pressed: updMa.pressed
                        flatColor: updMa.containsMouse ? theme.surfaceHover : theme.surface
                        flatBorder: theme.borderSubtle
                        flatRadius: theme.radiusSmall
                        retroRadius: 8

                        Text {
                            anchors.centerIn: parent
                            text: root.checkingUpdates
                                ? "Checking updates..."
                                : (root.pendingUpdates > 0 ? (root.pendingUpdates + " updates available") : "System is up to date")
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: updMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.togglePopup("");
                                Quickshell.execDetached(["kitty", "-e", "bash", "-c", "paru -Syu; read -p 'Press Enter to close...'"]);
                            }
                        }
                    }

                    // Night Light card (toggle + warmth slider)
                    Rectangle {
                        width: parent.width
                        height: nightGlassCol.implicitHeight + 16
                        radius: theme.radiusSmall
                        color: theme.surface
                        border.color: theme.borderSubtle
                        border.width: 1
                        clip: true

                        ColumnLayout {
                            id: nightGlassCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            anchors.topMargin: 8
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Text {
                                    Layout.fillWidth: true
                                    text: "Night Light"
                                    color: theme.text
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    visible: root.nightOn
                                    text: root.nightTemp + "K"
                                    color: "#f59e0b"
                                    font.family: theme.fontFamily
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }
                                RetroSwitch {
                                    checked: root.nightOn
                                    busy: nightToggleProc.running
                                    onToggled: nightToggleProc.running = true
                                }
                            }

                            Rectangle {
                                visible: root.nightOn
                                Layout.fillWidth: true
                                height: visible ? 16 : 0
                                radius: 8
                                clip: true
                                border.color: theme.borderSubtle
                                border.width: 1
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#ea580c" }
                                    GradientStop { position: 0.55; color: "#f59e0b" }
                                    GradientStop { position: 1.0; color: "#cbd5e1" }
                                }

                                Rectangle {
                                    id: glassTempThumb
                                    width: 14
                                    height: 14
                                    radius: 7
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.round((root.nightTemp - root.nightTempMin)
                                        / (root.nightTempMax - root.nightTempMin)
                                        * (parent.width - width))
                                    color: "#ffffff"
                                    border.color: "#94a3b8"
                                    border.width: 1
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    function applyX(mx) {
                                        let ratio = Math.max(0, Math.min(1, mx / parent.width));
                                        let t = root.nightTempMin + ratio * (root.nightTempMax - root.nightTempMin);
                                        root.nightTemp = Math.round(t / 50) * 50;
                                        nightTempDebounce.restart();
                                    }
                                    onPressed: (m) => applyX(m.x)
                                    onPositionChanged: (m) => { if (pressed) applyX(m.x); }
                                }
                            }
                        }
                    }

                    // Standby Clock quick action
                    RetroMetalButton {
                        width: parent.width
                        height: 30
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: stbyMa.containsMouse
                        pressed: stbyMa.pressed
                        flatColor: stbyMa.containsMouse ? theme.surfaceHover : theme.surface
                        flatBorder: theme.borderSubtle
                        flatRadius: theme.radiusSmall
                        retroRadius: 7

                        Text {
                            anchors.centerIn: parent
                            text: root.standbyActive ? "Standby Clock  ·  Active" : "Standby Clock"
                            color: root.standbyActive ? theme.peach : theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            id: stbyMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.togglePopup("");
                                Quickshell.execDetached(["qs", "ipc", "call", "standby", "activate"]);
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        RetroMetalButton {
                            width: parent.width - 6 - (parent.width - 12) / 3
                            height: 30
                            isRetro: root.isRetro
                            isLight: theme.isLight
                            hovered: sndMa.containsMouse
                            pressed: sndMa.pressed
                            flatColor: sndMa.containsMouse ? theme.surfaceHover : theme.surface
                            flatBorder: theme.borderSubtle
                            flatRadius: theme.radiusSmall
                            retroRadius: 7
                            Text {
                                anchors.centerIn: parent
                                text: "Settings"
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                id: sndMa
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.togglePopup("");
                                    Quickshell.execDetached(["/home/ferram/.local/bin/settings"]);
                                }
                            }
                        }

                        RetroMetalButton {
                            width: (parent.width - 12) / 3
                            height: 30
                            isRetro: root.isRetro
                            isLight: theme.isLight
                            hovered: relMa.containsMouse
                            pressed: relMa.pressed
                            flatColor: relMa.containsMouse ? theme.surfaceHover : theme.surface
                            flatBorder: theme.borderSubtle
                            flatRadius: theme.radiusSmall
                            retroRadius: 7
                            Text {
                                anchors.centerIn: parent
                                text: "Reload"
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                id: relMa
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["bash", "-lc", "hyprctl reload && systemctl --user restart quickshell.service"])
                            }
                        }
                    }
                }



                // Clean bottom margin
                Item {
                    width: parent.width
                    height: 8
                }
            }
        }
    }
}
