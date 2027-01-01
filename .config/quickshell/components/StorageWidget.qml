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
            if (!popupHover.hovered && !root.hoverPinned && root.activePopupId === "storage")
                root.togglePopup("storage");
        }
    }

    // Popup outro: keep the surface mapped ~450ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "storage"
    property bool popupOutro: false
    property bool _reportedPopupOpen: false
    onPopupOpenChanged: {
        if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
        if (root.telemetryService && root.popupOpen !== root._reportedPopupOpen) {
            root._reportedPopupOpen = root.popupOpen;
            root.telemetryService.setPopupOpen("storage", root.popupOpen);
        }
    }
    Component.onDestruction: {
        if (root.telemetryService && root._reportedPopupOpen) {
            root._reportedPopupOpen = false;
            root.telemetryService.setPopupOpen("storage", false);
        }
    }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false
    readonly property bool barActive: (root.parentWindow && root.parentWindow.barActive !== undefined) ? root.parentWindow.barActive : true
    onBarActiveChanged: if (barActive && !root.telemetryService) root.refreshStorage()

    PopupPalette {
        id: skin
        isRetro: root.isRetro
        isLight: theme.isLight
    }

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    // Reactive storage state (delegated to shared telemetryService when wired)
    property var _localPartitionsList: []
    property real _localRootUsedGb: 0.0
    property real _localRootTotalGb: 0.0
    property real _localRootFreeGb: 0.0
    property int _localRootPct: 0
    property int _localDriveTempC: 0
    property string _localDriveType: ""
    property real _localTotalDiskGb: 0.0
    property string _localFetchError: ""

    readonly property var partitionsList: root.telemetryService ? root.telemetryService.partitionsList : root._localPartitionsList
    readonly property var mountedPartitions: partitionsList.filter(p => p.is_mounted)
    readonly property var unmountedPartitions: partitionsList.filter(p => !p.is_mounted)
    readonly property real rootUsedGb: root.telemetryService ? root.telemetryService.rootUsedGb : root._localRootUsedGb
    readonly property real rootTotalGb: root.telemetryService ? root.telemetryService.rootTotalGb : root._localRootTotalGb
    readonly property real rootFreeGb: root.telemetryService ? root.telemetryService.rootFreeGb : root._localRootFreeGb
    readonly property int rootPct: root.telemetryService ? root.telemetryService.rootPct : root._localRootPct
    readonly property bool alert: root.rootPct >= 88
    readonly property int driveTempC: root.telemetryService ? root.telemetryService.driveTempC : root._localDriveTempC
    readonly property string driveType: root.telemetryService ? root.telemetryService.driveType : root._localDriveType
    readonly property real totalDiskGb: root.telemetryService ? root.telemetryService.totalDiskGb : root._localTotalDiskGb
    readonly property string fetchError: root.telemetryService ? root.telemetryService.storageError : root._localFetchError
    property bool showUnmounted: false

    function refreshStorage() {
        if (root.telemetryService) {
            root.telemetryService.refreshStorage();
            return;
        }
        if (!diskProc.running) {
            diskProc.running = true;
        }
    }

    onActivePopupIdChanged: {
        if (activePopupId === "storage") {
            refreshStorage();
        } else {
            root.hoverPinned = false;
            root.showUnmounted = false;
        }
    }

    // Fetch disk storage details (fallback when telemetryService is not wired)
    Process {
        id: diskProc
        command: ["python3", Quickshell.shellPath("scripts/disk-partitions.py")]
        running: !root.telemetryService
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root._localFetchError = d.error || "";
                    if (d.drive_temp_c !== undefined) root._localDriveTempC = d.drive_temp_c;
                    if (d.drive_type) root._localDriveType = d.drive_type;
                    if (d.total_disk_gb !== undefined) root._localTotalDiskGb = d.total_disk_gb;
                    if (d.root) {
                        root._localRootUsedGb = d.root.used_gb || 0;
                        root._localRootTotalGb = d.root.total_gb || 0;
                        root._localRootFreeGb = d.root.free_gb || 0;
                        root._localRootPct = d.root.pct || 0;
                    }
                    if (Array.isArray(d.partitions)) {
                        root._localPartitionsList = d.partitions;
                    }
                } catch (e) {
                    root._localFetchError = "Could not read disk telemetry.";
                }
            }
        }
        onExited: (exitCode) => {
            if (exitCode !== 0 && root._localFetchError === "") {
                root._localFetchError = "Storage monitor failed to run.";
            }
        }
    }

    // Refresh every 15 seconds
    Timer {
        interval: root.activePopupId === "storage" ? 10000 : 60000
        running: !root.telemetryService && root.barActive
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
                    icon: root.isRetro ? root.iconUri("#ffffff") : root.iconUri(skin.accentLight)
                    tint: "#bf5af2"
                    title: "Storage"
                    navTitle: "Storage"
                    subtitle: root.isRetro
                        ? (root.rootTotalGb > 0 ? Math.round(root.rootFreeGb) + " GB free of " + Math.round(root.rootTotalGb) + " GB" : "Reading disks…")
                        : (root.driveType !== ""
                            ? root.driveType + (root.totalDiskGb > 0 ? " · " + Math.round(root.totalDiskGb) + " GB" : "")
                            : (root.rootTotalGb > 0 ? Math.round(root.rootFreeGb) + " GB free of " + Math.round(root.rootTotalGb) + " GB" : "Reading disks…"))

                    Text {
                        visible: !root.isRetro && root.rootTotalGb > 0
                        text: root.rootPct + "%"
                        color: root.rootPct >= 88 ? skin.danger : skin.ink
                        font.family: skin.fontFamily
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        font.features: { "tnum": 1 }
                    }
                }

                Item {
                    id: usage
                    readonly property color tint: root.rootPct >= 88 ? skin.danger : skin.accentLight
                    width: parent.width
                    height: usageColumn.implicitHeight

                    Column {
                        id: usageColumn
                        width: parent.width
                        spacing: 6

                        Item {
                            width: parent.width
                            height: rootLabel.implicitHeight

                            Text {
                                id: rootLabel
                                text: "Root (/)"
                                color: skin.inkMuted
                                font.family: skin.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                            Text {
                                visible: root.rootTotalGb > 0
                                anchors.right: parent.right
                                text: Math.round(root.rootUsedGb) + " / " + Math.round(root.rootTotalGb) + " GB"
                                color: skin.ink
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
                                width: Math.max(6, parent.width * Math.min(100, root.rootPct) / 100)
                                height: parent.height
                                radius: 3
                                color: usage.tint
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

                Row {
                    visible: root.fetchError === "" && root.rootTotalGb > 0
                    width: parent.width
                    spacing: 8

                    PopupStat {
                        card: skin
                        value: Math.round(root.rootFreeGb) + " GB"
                        label: "Free"
                    }
                    PopupStat {
                        card: skin
                        value: Math.round(root.rootUsedGb) + " GB"
                        label: "Used"
                    }
                    PopupStat {
                        visible: root.driveTempC > 0
                        card: skin
                        value: root.driveTempC + "°"
                        label: "Temp"
                        danger: root.driveTempC >= 65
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
                    visible: root.fetchError === "" && others.length > 0
                    width: parent.width
                    card: skin
                    title: "Volumes"

                    Flickable {
                        x: root.isRetro ? 0 : -7
                        width: parent.width + (root.isRetro ? 0 : 14)
                        height: Math.min(contentHeight, 5 * 30)
                        contentHeight: mountedList.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: mountedList
                            x: root.isRetro ? 0 : 7
                            width: parent.width - (root.isRetro ? 0 : 14)

                            Repeater {
                                model: volumes.others.length

                                delegate: PopupRow {
                                    required property int index
                                    readonly property var volume: volumes.others[index] ?? ({ label: "", free_gb: 0, pct: 0, mount: "" })
                                    width: mountedList.width
                                    card: skin
                                    glyph: "󰋊"
                                    label: volume.label
                                    value: volume.pct + "% · " + Math.round(volume.free_gb) + " GB free"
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
                }

                PopupGroup {
                    visible: root.fetchError === "" && root.unmountedPartitions.length > 0
                    width: parent.width
                    card: skin

                    PopupRow {
                        width: parent.width
                        card: skin
                        divided: false
                        glyph: "󰇪"
                        label: "Unmounted"
                        value: String(root.unmountedPartitions.length)
                        muted: true
                        clickable: true
                        trailing: unmountedChevronComp
                        onClicked: root.showUnmounted = !root.showUnmounted

                        Component {
                            id: unmountedChevronComp

                            Item {
                                width: 16
                                height: 16

                                Image {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 10
                                    height: 10
                                    sourceSize.width: 20
                                    sourceSize.height: 20
                                    smooth: true
                                    rotation: root.showUnmounted ? 180 : 0
                                    Behavior on rotation { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    source: "data:image/svg+xml;utf8," +
                                            "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='" +
                                            theme.urlColor(skin.inkMuted) +
                                            "' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'>" +
                                            "<polyline points='6 9 12 15 18 9'/></svg>"
                                }
                            }
                        }
                    }

                    Repeater {
                        model: root.showUnmounted ? root.unmountedPartitions.length : 0

                        delegate: PopupRow {
                            required property int index
                            readonly property var partition: root.unmountedPartitions[index] ?? ({ label: "", total_gb: 0 })
                            width: parent.width
                            card: skin
                            divided: true
                            label: partition.label
                            value: partition.total_gb + " GB"
                            muted: true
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
