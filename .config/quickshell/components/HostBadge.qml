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

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false

    PopupPalette {
        id: skin
        isRetro: root.isRetro
        isLight: theme.isLight
    }

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    // Official Arch Linux accurate SVG scaled to match standard icon size
    function archUri(color, tx) {
        let col = theme.urlColor(color);
        let shiftX = tx !== undefined ? tx : 13.1;
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'><g transform='translate(" + shiftX + ", 12) scale(0.78) translate(-10.15, -12.1)'><path d='M11.39.605C10.376 3.092 9.764 4.72 8.635 7.132c.693.734 1.543 1.589 2.923 2.554-1.484-.61-2.496-1.224-3.252-1.86C6.86 10.842 4.596 15.138 0 23.395c3.612-2.085 6.412-3.37 9.021-3.862a6.61 6.61 0 01-.171-1.547l.003-.115c.058-2.315 1.261-4.095 2.687-3.973 1.426.12 2.534 2.096 2.478 4.409a6.52 6.52 0 01-.146 1.243c2.58.505 5.352 1.787 8.914 3.844-.702-1.293-1.33-2.459-1.929-3.57-.943-.73-1.926-1.682-3.933-2.713 1.38.359 2.367.772 3.137 1.234-6.09-11.334-6.582-12.84-8.67-17.74z' fill='" + col + "'/></g></svg>";
    }

    property string archSvgUri: archUri("#ffffff")
    property string archHeaderSvgUri: archUri(skin.accentLight)
    property string archPillSvgUri: archUri(root.activePopupId === "host" ? "#ffffff" : theme.blue, 14.0)

    // Telemetry state
    property string kernelVer: "Linux"
    property string uptimeStr: ""
    property string pkgsCount: "pacman"
    property string cpuModel: "Intel Ultra"
    property string ramInfo: "RAM"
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
            if (!popupHover.hovered && !root.hoverPinned && root.activePopupId === "host")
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
        command: ["bash", "-c", Paths.bin + "hypr-night-mode status; " + Paths.bin + "hypr-night-mode temp"]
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
        command: [Paths.bin + "hypr-night-mode", "toggle"]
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
            nightTempProc.command = [Paths.bin + "hypr-night-mode", "temp", String(root.nightTemp)];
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
        command: [Paths.bin + "hypr-telemetry"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    if (d.kernel) root.kernelVer = d.kernel;
                    if (d.uptime) root.uptimeStr = d.uptime;
                    if (d.pkgs) root.pkgsCount = d.pkgs;
                    if (d.cpu) root.cpuModel = d.cpu;
                    if (d.ram) root.ramInfo = d.ram;
                } catch(e) {}
            }
        }
    }

    BarPill {
        id: pill
        iconSource: root.archPillSvgUri
        text: "Arch"
        showText: pill.hovered || root.activePopupId === "host"
        customPadding: pill.showText ? 10 : 8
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
            // Hover bridge: keeps the popup alive while the pointer is inside it
            HoverHandler {
                id: popupHover
                margin: 3
                onHoveredChanged: hovered ? hoverClose.stop() : hoverClose.restart()
            }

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

            readonly property RevealMotion motion: RevealMotion { open: root.popupOpen }
            opacity: motion.fade
            scale: 0.97 + 0.03 * motion.progress
            transformOrigin: Item.Top
            transform: Translate { y: -6 * (1 - mainCard.motion.progress) }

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
                        text: "Arch Linux"
                        color: "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }
                }

                PopupHeader {
                    width: parent.width
                    card: skin
                    icon: root.isRetro ? root.archSvgUri : root.archHeaderSvgUri
                    tint: "#1793d1"
                    title: "Arch Linux"
                    navTitle: "Arch Linux"
                    subtitle: root.isRetro
                        ? (root.uptimeStr !== "" ? "Up " + root.uptimeStr : root.cpuModel)
                        : (root.cpuModel + (root.uptimeStr !== "" ? " · Up " + root.uptimeStr : ""))
                }

                PopupGroup {
                    width: parent.width
                    card: skin

                    PopupRow {
                        width: parent.width
                        card: skin
                        divided: false
                        glyph: "󰖔"
                        label: "Night light"
                        value: root.nightOn ? root.nightTemp + "K" : ""
                        muted: true
                        clickable: true
                        trailing: nightSwitchComp
                        onClicked: nightToggleProc.running = true

                        Component {
                            id: nightSwitchComp

                            Item {
                                width: (root.isRetro ? 68 : 34) + 8
                                height: root.isRetro ? 26 : 20

                                RetroSwitch {
                                    visible: root.isRetro
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    checked: root.nightOn
                                    onToggled: nightToggleProc.running = true
                                }
                                PopupSwitch {
                                    visible: !root.isRetro
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    card: skin
                                    tint: skin.accent
                                    checked: root.nightOn
                                    onToggled: nightToggleProc.running = true
                                }
                            }
                        }
                    }

                    // Night light warmth
                    Item {
                        visible: root.nightOn
                        width: parent.width
                        height: 28

                        Rectangle {
                            id: warmth
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: 14
                            radius: 7
                            border.width: 1
                            border.color: root.isRetro ? skin.line : skin.hairline
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "#ea580c" }
                                GradientStop { position: 0.55; color: "#f59e0b" }
                                GradientStop { position: 1.0; color: "#cbd5e1" }
                            }

                            Rectangle {
                                width: 14
                                height: 14
                                radius: 7
                                y: 0
                                x: Math.round((root.nightTemp - root.nightTempMin)
                                    / (root.nightTempMax - root.nightTempMin)
                                    * (warmth.width - width))
                                color: "#ffffff"
                                border.color: Qt.rgba(0, 0, 0, 0.25)
                                border.width: 1
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                function applyX(mx) {
                                    let ratio = Math.max(0, Math.min(1, mx / warmth.width));
                                    let t = root.nightTempMin + ratio * (root.nightTempMax - root.nightTempMin);
                                    root.nightTemp = Math.round(t / 50) * 50;
                                    nightTempDebounce.restart();
                                }
                                onPressed: (m) => applyX(m.x)
                                onPositionChanged: (m) => { if (pressed) applyX(m.x); }
                            }
                        }
                    }

                    PopupRow {
                        width: parent.width
                        card: skin
                        divided: true
                        glyph: "󰅐"
                        label: "Standby clock"
                        value: root.standbyActive ? "On" : "Off"
                        muted: !root.standbyActive
                        clickable: true
                        onClicked: {
                            root.togglePopup("");
                            Quickshell.execDetached(["qs", "ipc", "call", "standby", "activate"]);
                        }
                    }

                    PopupRow {
                        width: parent.width
                        card: skin
                        divided: true
                        glyph: "󰚰"
                        label: "Updates"
                        value: root.checkingUpdates ? "Checking…" : (root.pendingUpdates > 0 ? root.pendingUpdates + " available" : "Up to date")
                        muted: root.pendingUpdates === 0
                        clickable: true
                        onClicked: {
                            root.togglePopup("");
                            Quickshell.execDetached(["kitty", "-e", "bash", "-c", "paru -Syu; read -p 'Press Enter to close...'"]);
                        }
                    }
                }

                PopupGroup {
                    width: parent.width
                    card: skin
                    title: "System"

                    PopupRow {
                        width: parent.width
                        card: skin
                        glyph: "󰍛"
                        label: "Memory"
                        value: root.ramInfo
                    }
                    PopupRow {
                        width: parent.width
                        card: skin
                        glyph: "󰌽"
                        label: "Kernel"
                        value: root.kernelVer
                    }
                    PopupRow {
                        width: parent.width
                        card: skin
                        glyph: "󰏖"
                        label: "Packages"
                        value: root.pkgsCount
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8

                    PopupButton {
                        card: skin
                        label: "Settings"
                        onClicked: {
                            root.togglePopup("");
                            Quickshell.execDetached([Paths.bin + "settings"]);
                        }
                    }
                    PopupButton {
                        card: skin
                        label: "Reload shell"
                        onClicked: Quickshell.execDetached(["bash", "-lc", "hyprctl reload && systemctl --user restart quickshell.service"])
                    }
                }
            }
        }
    }
}
