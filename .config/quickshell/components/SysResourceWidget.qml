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
            if (!popupHover.hovered && !root.hoverPinned && root.activePopupId === "resources")
                root.togglePopup("resources");
        }
    }

    // Popup outro: keep the surface mapped ~450ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "resources"
    property bool popupOutro: false
    onPopupOpenChanged: if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false

    PopupPalette {
        id: skin
        isRetro: root.isRetro
        isLight: theme.isLight
    }

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    // Telemetry state
    property int cpuPct: 0
    property int ramPct: 0
    property real ramUsed: 0.0
    property real ramTotal: 0.0
    property int tempC: 0
    property var topProcs: []
    property string fetchError: ""

    readonly property string alertText: {
        if (root.cpuPct >= 85) return root.cpuPct + "%";
        if (root.ramPct >= 88) return "RAM " + root.ramPct + "%";
        if (root.tempC >= 100) return root.tempC + "°";
        return "";
    }
    // One busy moment must not make the icon blink, and heat has to last longer than load
    property bool alert: false
    property int hotPolls: 0
    property int heatPolls: 0
    property int calmPolls: 0
    // CPU of the last 4 minutes, one sample every 6 s at most
    property var history: []
    property double lastSample: 0
    // Keeps the last reading on screen through the calm polls before the alert clears
    property string alertLabel: ""

    function countPoll(load, heat) {
        root.hotPolls = load ? root.hotPolls + 1 : 0;
        root.heatPolls = heat ? root.heatPolls + 1 : 0;
        root.calmPolls = load || heat ? 0 : root.calmPolls + 1;
        if (root.hotPolls >= 2 || root.heatPolls >= 5) root.alert = true;
        else if (root.calmPolls >= 5) root.alert = false;

        if (!root.alert) root.alertLabel = "";
        else if (root.alertText !== "") root.alertLabel = root.alertText;
    }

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
            root.expandedProcPid = -1;
        }
    }

    // Fetch resources
    Process {
        id: resProc
        command: [Quickshell.env("HOME") + "/.local/bin/hypr-resources"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) {
                    root.countPoll(false, false);
                    return;
                }
                try {
                    let d = JSON.parse(txt);
                    root.fetchError = "";
                    root.cpuPct = d.cpu || 0;
                    root.ramPct = d.ram_pct || 0;
                    root.ramUsed = d.ram_used || 0;
                    root.ramTotal = d.ram_total || 0;
                    root.tempC = d.temp || 0;
                    if (Array.isArray(d.top_procs)) root.topProcs = d.top_procs;
                    if (Date.now() - root.lastSample >= 5900) {
                        root.lastSample = Date.now();
                        root.history = root.history.concat(root.cpuPct).slice(-40);
                    }
                    root.countPoll(root.cpuPct >= 85 || root.ramPct >= 88, root.tempC >= 100);
                } catch (e) {
                    root.fetchError = "Could not parse system telemetry.";
                    root.countPoll(false, false);
                }
            }
        }
        onExited: (exitCode) => {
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
        if (root.cpuPct >= 85 || root.ramPct >= 88) return theme.red;
        if (root.cpuPct >= 60 || root.ramPct >= 75 || root.tempC >= 82) return theme.peach;
        return root.normalAccent;
    }

    // Lucide CPU icon
    property string iconDataUri: root.iconUri(root.activePopupId === "resources" ? "#ffffff" : (root.alert ? theme.red : root.statusColor))

    function iconUri(color) {
        let col = theme.urlColor(color);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'>" +
               "<rect x='4' y='4' width='16' height='16' rx='2.5'/>" +
               "<rect x='9' y='9' width='6' height='6' rx='1' fill='" + col + "' stroke='none'/>" +
               "<path d='M9 1v3 M15 1v3 M9 20v3 M15 20v3 M20 9h3 M20 15h3 M1 9h3 M1 15h3'/>" +
               "</svg>";
    }

    BarPill {
        id: pill
        iconSource: root.iconDataUri
        text: root.activePopupId === "resources" ? "CPU " + root.cpuPct + "% · RAM " + root.ramPct + "%" : root.alertLabel
        subText: ""
        showText: root.activePopupId === "resources" || (root.alert && root.alertLabel !== "")
        accentColor: root.alert && root.activePopupId !== "resources" ? theme.red : root.statusColor
        active: root.activePopupId === "resources"
        customPadding: pill.showText ? 10 : 8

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
                        text: "System"
                        color: "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }
                }

                PopupHeader {
                    readonly property var busiest: root.topProcs[0]
                    width: parent.width
                    card: skin
                    icon: root.iconUri("#ffffff")
                    tint: "#5e5ce6"
                    title: "System"
                    navTitle: "System"
                    subtitle: busiest && busiest.cpu >= 10 ? busiest.name + " is using " + Math.round(busiest.cpu) + "%" : "All quiet"
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 18

                    PopupGauge {
                        card: skin
                        animate: root.popupOpen
                        value: root.cpuPct / 100
                        text: root.cpuPct + "%"
                        label: "CPU"
                        tint: root.cpuPct >= 85 ? skin.danger : "#7d7aff"
                    }
                    PopupGauge {
                        card: skin
                        animate: root.popupOpen
                        value: root.ramPct / 100
                        text: root.ramUsed.toFixed(1) + " GB"
                        label: "Memory"
                        tint: root.ramPct >= 88 ? skin.danger : "#7d7aff"
                    }
                    PopupGauge {
                        card: skin
                        animate: root.popupOpen
                        value: root.tempC / 110
                        text: root.tempC + "°"
                        label: "Temp"
                        tint: root.tempC >= 100 ? skin.danger : "#7d7aff"
                    }
                }

                PopupGroup {
                    visible: root.history.length >= 3
                    width: parent.width
                    card: skin

                    PopupSpark {
                        width: parent.width
                        card: skin
                        samples: root.history
                        tint: "#7d7aff"
                        caption: "CPU, last 4 minutes"
                    }
                }

                Text {
                    visible: root.fetchError !== ""
                    width: parent.width
                    text: root.fetchError
                    color: skin.danger
                    elide: Text.ElideRight
                    font.family: skin.fontFamily
                    font.pixelSize: 12
                }

                PopupGroup {
                    visible: root.fetchError === "" && root.topProcs.length > 0
                    width: parent.width
                    card: skin
                    title: "Processes"

                    Repeater {
                        // A count, so a poll updates the rows instead of rebuilding them
                        model: Math.min(3, root.topProcs.length)

                        delegate: Column {
                            id: proc
                            required property int index
                            readonly property var info: root.topProcs[index] ?? ({ name: "", cpu: 0 })
                            readonly property bool expanded: info.pid !== undefined && info.pid === root.expandedProcPid
                            readonly property bool isCore: root.isCoreSystemProc(info.name)
                            width: parent.width

                            PopupRow {
                                width: parent.width
                                card: skin
                                divided: proc.index > 0
                                label: proc.info.name
                                value: proc.info.cpu.toFixed(1) + "%"
                                clickable: proc.info.pid !== undefined
                                onClicked: root.expandedProcPid = proc.expanded ? -1 : proc.info.pid
                            }

                            Item {
                                visible: proc.expanded
                                width: parent.width
                                height: 24

                                Text {
                                    anchors.left: parent.left
                                    anchors.right: closeLink.visible ? closeLink.left : parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: proc.isCore ? "System process" : "PID " + proc.info.pid + " · " + (proc.info.cmd || proc.info.name)
                                    elide: Text.ElideRight
                                    color: skin.inkMuted
                                    font.family: skin.fontFamily
                                    font.pixelSize: 12
                                }
                                PopupLink {
                                    id: closeLink
                                    visible: !proc.isCore && proc.info.pid > 0
                                    anchors.right: parent.right
                                    card: skin
                                    danger: true
                                    text: "Close process"
                                    onClicked: {
                                        Quickshell.execDetached(["kill", String(proc.info.pid)]);
                                        root.expandedProcPid = -1;
                                        root.refreshTelemetry();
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
                        card: skin
                        label: "Open btop"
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
