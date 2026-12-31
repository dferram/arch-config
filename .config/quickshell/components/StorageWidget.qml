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
            if (!popupHover.hovered && !root.hoverPinned && root.activePopupId === "storage")
                root.togglePopup("storage");
        }
    }

    // Popup outro: keep the surface mapped ~450ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "storage"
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

    // Reactive storage state
    property var partitionsList: []
    readonly property var mountedPartitions: partitionsList.filter(p => p.is_mounted)
    readonly property var unmountedPartitions: partitionsList.filter(p => !p.is_mounted)
    property real rootUsedGb: 0.0
    property real rootTotalGb: 0.0
    property real rootFreeGb: 0.0
    property int rootPct: 0
    readonly property bool alert: root.rootPct >= 88
    property int driveTempC: 0
    property string fetchError: ""
    property bool showUnmounted: false

    function refreshStorage() {
        if (!diskProc.running) {
            diskProc.running = true;
        }
    }

    onActivePopupIdChanged: {
        if (activePopupId === "storage") {
            refreshStorage();
        } else {
            root.hoverPinned = false;
        }
    }

    // Fetch disk storage details
    Process {
        id: diskProc
        command: ["python3", Quickshell.shellPath("scripts/disk-partitions.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.fetchError = d.error || "";
                    if (d.drive_temp_c !== undefined) root.driveTempC = d.drive_temp_c;
                    if (d.root) {
                        root.rootUsedGb = d.root.used_gb || 0;
                        root.rootTotalGb = d.root.total_gb || 0;
                        root.rootFreeGb = d.root.free_gb || 0;
                        root.rootPct = d.root.pct || 0;
                    }
                    if (Array.isArray(d.partitions)) {
                        root.partitionsList = d.partitions;
                    }
                } catch (e) {
                    root.fetchError = "Could not read disk telemetry.";
                }
            }
        }
        onExited: (exitCode) => {
            if (exitCode !== 0 && root.fetchError === "") {
                root.fetchError = "Storage monitor failed to run.";
            }
        }
    }

    // Refresh every 15 seconds
    Timer {
        interval: root.activePopupId === "storage" ? 10000 : 60000
        running: true
        repeat: true
        onTriggered: root.refreshStorage()
    }

    property color statusColor: {
        if (root.rootPct >= 88) return theme.red;
        if (root.rootPct >= 75) return theme.peach;
        return theme.blueLight;
    }

    // Lucide Hard Drive SVG Icon
    property string iconDataUri: root.iconUri(root.activePopupId === "storage" ? "#ffffff" : root.statusColor)

    function iconUri(color) {
        let col = theme.urlColor(color);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.0' stroke-linecap='round' stroke-linejoin='round'>" +
               "<line x1='22' y1='12' x2='2' y2='12'/>" +
               "<path d='M5.45 5.11 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z'/>" +
               "<line x1='6' y1='16' x2='6.01' y2='16'/>" +
               "<line x1='10' y1='16' x2='10.01' y2='16'/>" +
               "</svg>";
    }

    BarPill {
        id: pill
        iconSource: root.iconDataUri
        text: root.rootPct > 0 ? (root.rootPct + "%") : ""
        showText: root.alert || root.activePopupId === "storage"
        accentColor: root.statusColor
        active: root.activePopupId === "storage"
        customPadding: pill.showText && pill.text !== "" ? 10 : 8

        onClicked: {
            if (root.activePopupId === "storage" && !root.hoverPinned) { root.hoverPinned = true; return; }
            root.hoverPinned = root.activePopupId !== "storage";
            root.togglePopup("storage");
        }
        onEntered: { hoverClose.stop(); if (root.activePopupId !== "storage") { root.hoverPinned = false; root.togglePopup("storage"); } }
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
                        text: "Storage"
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
                    tint: "#bf5af2"
                    title: "Storage"
                    navTitle: "Storage"
                    subtitle: root.rootTotalGb > 0 ? Math.round(root.rootFreeGb) + " GB free of " + Math.round(root.rootTotalGb) + " GB" : "Reading disks…"
                }

                Item {
                    id: usage
                    readonly property color tint: root.rootPct >= 88 ? skin.danger : "#bf5af2"
                    width: parent.width
                    height: usageColumn.implicitHeight

                    Column {
                        id: usageColumn
                        width: parent.width
                        spacing: 6

                        Rectangle {
                            visible: !root.isRetro
                            width: parent.width
                            height: 14
                            radius: 7
                            color: skin.track

                            Rectangle {
                                width: Math.max(14, parent.width * Math.min(100, root.rootPct) / 100)
                                height: parent.height
                                radius: 7
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Qt.darker(usage.tint, 1.25) }
                                    GradientStop { position: 1.0; color: Qt.lighter(usage.tint, 1.15) }
                                }
                                Behavior on width { enabled: root.popupOpen; NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                            }
                        }

                        RetroProgressBar {
                            visible: root.isRetro
                            width: parent.width
                            height: 14
                            isRetro: true
                            isLight: theme.isLight
                            value: root.rootPct
                            tint: usage.tint
                        }

                        Item {
                            width: parent.width
                            height: usedText.implicitHeight

                            Text {
                                id: usedText
                                text: Math.round(root.rootUsedGb) + " GB used"
                                color: skin.inkMuted
                                font.family: skin.fontFamily
                                font.pixelSize: 11
                            }
                            Text {
                                anchors.right: parent.right
                                text: root.rootPct + "%"
                                color: skin.inkMuted
                                font.family: skin.fontFamily
                                font.pixelSize: 11
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.togglePopup("");
                            Quickshell.execDetached(["dolphin", "/"]);
                        }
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
                    id: volumes
                    readonly property var others: root.mountedPartitions.filter(p => p.mount !== "/")
                    visible: root.fetchError === "" && (others.length > 0 || root.driveTempC > 0 || root.unmountedPartitions.length > 0)
                    width: parent.width
                    card: skin

                    Flickable {
                        visible: volumes.others.length > 0
                        width: parent.width
                        height: Math.min(contentHeight, 5 * 30)
                        contentHeight: mountedList.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: mountedList
                            width: parent.width

                            Repeater {
                                model: volumes.others.length

                                delegate: PopupRow {
                                    required property int index
                                    readonly property var volume: volumes.others[index] ?? ({ label: "", free_gb: 0, pct: 0, mount: "" })
                                    width: mountedList.width
                                    card: skin
                                    glyph: "󰋊"
                                    label: volume.label
                                    value: volume.free_gb + " GB free"
                                    danger: volume.pct >= 88
                                    clickable: true
                                    onClicked: {
                                        root.togglePopup("");
                                        Quickshell.execDetached(["dolphin", volume.mount]);
                                    }
                                }
                            }
                        }
                    }

                    PopupRow {
                        visible: root.driveTempC > 0
                        width: parent.width
                        card: skin
                        glyph: "󰔏"
                        label: "Temperature"
                        value: root.driveTempC + "°"
                        danger: root.driveTempC >= 65
                    }

                    PopupRow {
                        visible: root.unmountedPartitions.length > 0
                        width: parent.width
                        card: skin
                        glyph: "󰇪"
                        label: "Not mounted"
                        value: root.unmountedPartitions.length
                        clickable: true
                        onClicked: root.showUnmounted = !root.showUnmounted
                    }

                    Repeater {
                        model: root.showUnmounted ? root.unmountedPartitions.length : 0

                        delegate: PopupRow {
                            required property int index
                            readonly property var partition: root.unmountedPartitions[index] ?? ({ label: "", total_gb: 0 })
                            width: parent.width
                            card: skin
                            glyph: " "
                            label: partition.label
                            value: partition.total_gb + " GB"
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8

                    PopupButton {
                        card: skin
                        label: "Files"
                        onClicked: {
                            root.togglePopup("");
                            Quickshell.execDetached(["dolphin"]);
                        }
                    }
                    PopupButton {
                        card: skin
                        label: "Disk usage"
                        onClicked: {
                            root.togglePopup("");
                            Quickshell.execDetached([
                                "kitty", "--class", "btop-popup", "--title", "Disk Usage",
                                "-e", "bash", "-lc", "dust -d 2 ~; echo ''; read -n 1 -s -r -p 'Press any key to close...'"
                            ]);
                        }
                    }
                }
            }
        }
    }
}
