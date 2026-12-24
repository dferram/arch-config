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
            if (!popupHover.containsMouse && !root.hoverPinned && root.activePopupId === "storage")
                root.togglePopup("storage");
        }
    }

    // Popup outro: keep the surface mapped ~450ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "storage"
    property bool popupOutro: false
    onPopupOpenChanged: if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    // Reactive storage state
    property var partitionsList: []
    readonly property var mountedPartitions: partitionsList.filter(p => p.is_mounted)
    readonly property var unmountedPartitions: partitionsList.filter(p => !p.is_mounted)
    property real totalDiskGb: 0.0
    property real rootUsedGb: 0.0
    property real rootTotalGb: 0.0
    property real rootFreeGb: 0.0
    property int rootPct: 0
    property string driveModel: ""
    property string driveType: "SSD"
    property int driveTempC: 0
    property real swapUsedGb: 0.0
    property real swapTotalGb: 0.0
    property int swapPct: 0
    property string fetchError: ""
    property bool isRefreshing: false
    property bool showUnmounted: false
    property bool showPercentageInBar: false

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
                root.isRefreshing = false;
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.fetchError = d.error || "";
                    if (d.total_disk_gb !== undefined) root.totalDiskGb = d.total_disk_gb;
                    if (d.drive_model !== undefined) root.driveModel = d.drive_model;
                    if (d.drive_type) root.driveType = d.drive_type;
                    if (d.drive_temp_c !== undefined) root.driveTempC = d.drive_temp_c;
                    if (d.swap) {
                        root.swapUsedGb = d.swap.used_gb || 0;
                        root.swapTotalGb = d.swap.total_gb || 0;
                        root.swapPct = d.swap.pct || 0;
                    }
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
            root.isRefreshing = false;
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

    property color tempColor: {
        if (root.driveTempC >= 65) return theme.red;
        if (root.driveTempC >= 52) return theme.peach;
        return theme.blueLight;
    }

    // Lucide Hard Drive SVG Icon
    property string iconDataUri: {
        let col = theme.urlColor(root.activePopupId === "storage" ? "#ffffff" : root.statusColor);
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
        showText: root.showPercentageInBar || root.activePopupId === "storage"
        accentColor: root.statusColor
        active: root.activePopupId === "storage"
        customPadding: 8

        onClicked: {
            if (root.activePopupId === "storage" && !root.hoverPinned) { root.hoverPinned = true; return; }
            root.hoverPinned = root.activePopupId !== "storage";
            root.togglePopup("storage");
        }
        onEntered: { hoverClose.stop(); if (root.activePopupId !== "storage") { root.hoverPinned = false; root.togglePopup("storage"); } }
        onExited: hoverClose.restart()
        onRightClicked: root.showPercentageInBar = !root.showPercentageInBar
    }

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
                        text: "Storage"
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
                        hovered: retroRefMa.containsMouse
                        pressed: retroRefMa.pressed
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
                            id: retroRefMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.isRefreshing = true;
                                root.refreshStorage();
                            }
                        }
                    }
                }

                // 0b. Retro iOS 6 Summary Row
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
                            text: root.driveType !== "" ? root.driveType : "Root Disk"
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: root.rootTotalGb > 0
                                  ? (root.rootFreeGb + " GB free · " + root.rootPct + "%")
                                  : (root.totalDiskGb > 0 ? (root.totalDiskGb + " GB total") : "Reading disks…")
                            color: root.rootPct >= 75 ? root.statusColor : theme.textSub
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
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
                                text: "Storage"
                                color: root.isRetro ? "#ffffff" : theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            // Drive type badge (e.g. NVMe SSD)
                            Rectangle {
                                visible: root.driveType !== ""
                                Layout.preferredWidth: driveTypeTxt.implicitWidth + 8
                                Layout.preferredHeight: 16
                                radius: 4
                                color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.20)
                                border.color: theme.blue
                                border.width: 1

                                Text {
                                    id: driveTypeTxt
                                    anchors.centerIn: parent
                                    text: root.driveType
                                    color: theme.blueLight
                                    font.family: theme.fontFamily
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.rootTotalGb > 0
                                  ? (root.rootFreeGb + " GB free  ·  " + root.rootPct + "% used")
                                  : (root.totalDiskGb > 0 ? (root.totalDiskGb + " GB total") : "Reading disks…")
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
                                root.refreshStorage();
                            }
                        }
                    }
                }

                // 2. Primary Root Usage Bar (matches WifiWidget & BatteryWidget)
                RetroWell {
                    visible: root.rootTotalGb > 0
                    width: parent.width
                    height: 6
                    isRetro: root.isRetro
                    isLight: theme.isLight
                    flatColor: theme.surface
                    flatRadius: 3
                    flatBorderWidth: 0

                    Rectangle {
                        width: Math.max(4, parent.width * (Math.min(100, root.rootPct) / 100.0))
                        height: parent.height
                        radius: 3
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: root.rootPct >= 75 ? root.statusColor : theme.blueDeep }
                            GradientStop { position: 1.0; color: root.statusColor }
                        }
                        Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                    }
                }

                // 3. Error Banner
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

                // 4. Grouped iOS 6 / Glass Summary Card (Capacity & SSD Temp)
                Rectangle {
                    width: parent.width
                    height: summaryCol.implicitHeight + 4
                    radius: root.isRetro ? 10 : theme.radiusSmall
                    color: root.isRetro ? (theme.isLight ? "#ffffff" : "#131c28") : theme.surface
                    border.color: root.isRetro ? (theme.isLight ? "#cbd5e1" : "#2c3b4f") : theme.borderSubtle
                    border.width: 1

                    readonly property color divCol: root.isRetro ? (theme.isLight ? "#e2e8f0" : "#1e293b") : Qt.rgba(1, 1, 1, 0.08)

                    ColumnLayout {
                        id: summaryCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 2
                        spacing: 0

                        RowLayout {
                            visible: root.totalDiskGb > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            Layout.leftMargin: 10; Layout.rightMargin: 10
                            Text {
                                text: "Total Capacity"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.totalDiskGb + " GB (" + root.mountedPartitions.length + " mounted)"
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: summaryCol.parent.divCol; visible: root.totalDiskGb > 0 && root.driveTempC > 0 }

                        RowLayout {
                            visible: root.driveTempC > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            Layout.leftMargin: 10; Layout.rightMargin: 10
                            Text {
                                text: "SSD Temp"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.driveTempC + "°C"
                                color: root.tempColor
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }
                        }
                    }
                }

                // 5. Mounted Partitions Section
                Column {
                    visible: root.mountedPartitions.length > 0
                    width: parent.width
                    spacing: 6

                    RowLayout {
                        width: parent.width
                        Text {
                            Layout.fillWidth: true
                            text: "Mounted Volumes"
                            color: theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: "Click to open"
                            color: theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                        }
                    }

                    Rectangle {
                        width: parent.width
                        implicitHeight: mountedScroll.height + (root.isRetro ? 0 : 0)
                        radius: root.isRetro ? 10 : 8
                        color: root.isRetro ? (theme.isLight ? "#ffffff" : "#151e2b") : "transparent"
                        border.color: root.isRetro ? (theme.isLight ? "#b9c2ce" : "#243244") : "transparent"
                        border.width: root.isRetro ? 1 : 0
                        clip: true

                        ScrollView {
                            id: mountedScroll
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            height: Math.min(mountedList.implicitHeight, 196)
                            contentWidth: availableWidth
                            clip: true
                            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                        Column {
                            id: mountedList
                            width: parent.width
                            spacing: root.isRetro ? 0 : 6

                            Repeater {
                                model: root.mountedPartitions
                                delegate: Rectangle {
                                    id: partCard
                                    required property var modelData
                                    required property int index
                                    readonly property color partColor: modelData.pct >= 88 ? theme.red : (modelData.pct >= 75 ? theme.peach : theme.blue)
                                    width: mountedList.width
                                    height: partCol.implicitHeight + 14
                                    radius: root.isRetro ? 0 : 8
                                    color: partMa.containsMouse
                                           ? (root.isRetro ? (theme.isLight ? "#eef2f8" : "#1d293a") : theme.surfaceHover)
                                           : (root.isRetro ? "transparent" : theme.surface)
                                    border.color: root.isRetro ? "transparent" : (partMa.containsMouse ? theme.blueDeep : theme.borderSubtle)
                                    border.width: root.isRetro ? 0 : 1

                                    Rectangle {
                                        visible: root.isRetro && partCard.index > 0
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 1
                                        color: theme.isLight ? "#e2e6ec" : "#233042"
                                    }

                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    Column {
                                        id: partCol
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: root.isRetro ? 9 : 7
                                        spacing: 5

                                        RowLayout {
                                            width: parent.width
                                            spacing: 6

                                            Text {
                                                text: partCard.modelData.label
                                                color: theme.text
                                                font.family: theme.fontFamily
                                                font.pixelSize: root.isRetro ? 12 : 11
                                                font.weight: Font.Bold
                                                elide: Text.ElideRight
                                                Layout.maximumWidth: 145
                                            }

                                            Rectangle {
                                                visible: partCard.modelData.fstype !== ""
                                                Layout.preferredWidth: fsLbl.implicitWidth + 8
                                                Layout.preferredHeight: 15
                                                radius: 4
                                                color: root.isRetro
                                                       ? (theme.isLight ? "#e5eaf2" : "#1e293b")
                                                       : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.14)
                                                border.color: root.isRetro
                                                              ? (theme.isLight ? "#cbd5e1" : "#334155")
                                                              : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.35)
                                                border.width: 1

                                                Text {
                                                    id: fsLbl
                                                    anchors.centerIn: parent
                                                    text: partCard.modelData.fstype
                                                    color: root.isRetro ? theme.textSub : theme.blueLight
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }

                                            Item { Layout.fillWidth: true }

                                            Text {
                                                text: partCard.modelData.free_gb + " GB free"
                                                color: partCard.modelData.pct >= 75
                                                       ? partCard.partColor
                                                       : (root.isRetro ? theme.textSub : theme.blueLight)
                                                font.family: theme.fontFamily
                                                font.pixelSize: 10
                                                font.weight: Font.DemiBold
                                            }

                                            Text {
                                                visible: root.isRetro
                                                text: ">"
                                                color: theme.isLight ? "#9aa5b4" : "#64748b"
                                                font.family: theme.fontFamily
                                                font.pixelSize: 11
                                                font.weight: Font.Bold
                                            }
                                        }

                                        Rectangle {
                                            width: parent.width
                                            height: 5
                                            radius: 2.5
                                            color: root.isRetro ? (theme.isLight ? "#e2e8f0" : "#0f172a") : Qt.rgba(1, 1, 1, 0.08)

                                            Rectangle {
                                                width: Math.max(3, parent.width * (Math.min(100, partCard.modelData.pct) / 100.0))
                                                height: parent.height
                                                radius: 2.5
                                                color: partCard.partColor
                                                Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                                            }
                                        }

                                        RowLayout {
                                            width: parent.width
                                            spacing: 6
                                            Text {
                                                Layout.fillWidth: true
                                                text: partCard.modelData.mount + "  ·  " + partCard.modelData.name
                                                color: theme.textDim
                                                font.family: theme.fontFamily
                                                font.pixelSize: 9
                                                elide: Text.ElideMiddle
                                            }
                                            Text {
                                                text: partCard.modelData.used_gb + " / " + partCard.modelData.total_gb + " GB (" + partCard.modelData.pct + "%)"
                                                color: theme.textMuted
                                                font.family: theme.fontFamily
                                                font.pixelSize: 9
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: partMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.togglePopup("");
                                            Quickshell.execDetached(["dolphin", partCard.modelData.mount || "/"]);
                                        }
                                    }
                                }
                            }
                        }
                        }
                    }
                }

                // 6. Collapsible Unmounted Partitions
                Column {
                    visible: root.unmountedPartitions.length > 0
                    width: parent.width
                    spacing: 5

                    Rectangle {
                        width: parent.width
                        height: 24
                        radius: 6
                        color: unmToggleMa.containsMouse ? theme.surfaceHover : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 4
                            anchors.rightMargin: 4
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: "Unmounted Partitions (" + root.unmountedPartitions.length + ")"
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: root.showUnmounted ? "󰅃" : "󰅀"
                                font.family: "GeistMono Nerd Font Propo"
                                font.pixelSize: 12
                                color: theme.textMuted
                            }
                        }

                        MouseArea {
                            id: unmToggleMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.showUnmounted = !root.showUnmounted
                        }
                    }

                    RetroWell {
                        visible: root.showUnmounted
                        width: parent.width
                        height: unmCol.implicitHeight + 12
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        flatColor: theme.surface
                        flatBorder: theme.borderSubtle
                        flatRadius: theme.radiusSmall

                        Column {
                            id: unmCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 6
                            spacing: 4

                            Repeater {
                                model: root.unmountedPartitions
                                delegate: RowLayout {
                                    required property var modelData
                                    width: unmCol.width
                                    spacing: 6

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label + (modelData.label !== modelData.name ? (" (" + modelData.name + ")") : "")
                                        color: theme.textMuted
                                        font.family: theme.fontFamily
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: modelData.fstype
                                        color: theme.textDim
                                        font.family: theme.fontFamily
                                        font.pixelSize: 9
                                    }
                                    Text {
                                        text: modelData.total_gb + " GB"
                                        color: theme.textSub
                                        font.family: theme.fontFamily
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                    }
                                }
                            }
                        }
                    }
                }

                // 7. Footer Action Buttons (matches WifiWidget)
                Row {
                    width: parent.width
                    spacing: 8

                    RetroMetalButton {
                        width: (parent.width - 8) / 2
                        height: 28
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: dolphinMa.containsMouse
                        pressed: dolphinMa.pressed
                        flatColor: dolphinMa.containsMouse ? theme.surfaceHover : theme.surface
                        flatBorder: dolphinMa.containsMouse ? theme.blue : theme.blueDeep
                        flatRadius: theme.radiusSmall

                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: "File Manager"
                            color: root.isRetro ? theme.text : theme.blueLight
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: dolphinMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.togglePopup("");
                                Quickshell.execDetached(["dolphin"]);
                            }
                        }
                    }

                    RetroMetalButton {
                        width: (parent.width - 8) / 2
                        height: 28
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: dustMa.containsMouse
                        pressed: dustMa.pressed
                        flatColor: dustMa.containsMouse ? theme.surfaceHover : theme.surface
                        flatBorder: dustMa.containsMouse ? theme.blue : theme.borderSubtle
                        flatRadius: theme.radiusSmall

                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: "Disk Usage"
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: dustMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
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
}
