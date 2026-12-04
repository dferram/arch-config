import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "../theme"
import "ReminderUtils.js" as ReminderUtils

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 216
    implicitHeight: 207
    width: implicitWidth
    height: implicitHeight

    radius: 20
    // Glass | Dynamic (Wallpaper Color) | Retro
    color: widgetTheme === "dynamic"
        ? Qt.rgba(Math.min(1, theme.blue.r * 0.50 + 0.10), Math.min(1, theme.blue.g * 0.50 + 0.10), Math.min(1, theme.blue.b * 0.50 + 0.10), 0.58)
        : (widgetTheme === "retro" ? (isLight ? "#cfd8e4" : "#1a2636") : (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass))
    border.color: widgetTheme === "dynamic"
        ? Qt.rgba(theme.blueLight.r, theme.blueLight.g, theme.blueLight.b, 0.50)
        : (widgetTheme === "retro" ? (isLight ? "#94a3b8" : "#64748b") : (isLight ? Qt.rgba(1, 1, 1, 0.72) : (hoverArea.containsMouse ? theme.border : theme.borderSubtle)))
    border.width: widgetTheme === "retro" ? 1.5 : 1
    clip: true

    Behavior on border.color { ColorAnimation { duration: 180 } }

    function findWrapper() {
        let p = root.parent;
        while (p) {
            if (p.overlay !== undefined && p.startDrag !== undefined) return p;
            if (p.wrapperRef !== undefined) return p.wrapperRef;
            p = p.parent;
        }
        return null;
    }
    readonly property var wrapper: findWrapper()
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true
    property string widgetTheme: "dynamic"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
    property double lastFetchMs: 0

    property var todayEvents: []
    property var nextEvent: null
    property var laterEvents: []
    property var upcomingEvents: []
    property int upcomingCount: 0

    function categoryColor(cat, title) {
        return ReminderUtils.categoryColor(cat, title);
    }

    function timeToMinutes(tStr) {
        if (!tStr) return 0;
        let parts = tStr.split(":");
        if (parts.length < 2) return 0;
        return (parseInt(parts[0], 10) || 0) * 60 + (parseInt(parts[1], 10) || 0);
    }

    function relativeLabel(ev) {
        if (!ev) return "";
        if (ev.all_day) return "All day";
        let now = new Date();
        let nowMin = now.getHours() * 60 + now.getMinutes();
        let evMin = timeToMinutes(ev.time);
        let dur = ev.duration_min || 60;
        let diff = evMin - nowMin;
        if (diff <= 0 && diff >= -dur) return "Now";
        if (diff > 0 && diff < 60) return "in " + diff + "m";
        if (diff >= 60) {
            let h = Math.floor(diff / 60);
            let m = diff % 60;
            return m > 0 ? ("in " + h + "h " + m + "m") : ("in " + h + "h");
        }
        return ev.time || "";
    }

    function rebuildSchedule(list) {
        let now = new Date();
        let nowMin = now.getHours() * 60 + now.getMinutes();
        let sorted = (list || []).slice().filter(r => !r.done);
        sorted.sort((a, b) => {
            if (!!a.all_day !== !!b.all_day) return a.all_day ? 1 : -1;
            return timeToMinutes(a.time) - timeToMinutes(b.time);
        });

        let upcoming = [];
        for (let i = 0; i < sorted.length; i++) {
            let r = sorted[i];
            if (r.all_day) {
                upcoming.push(r);
                continue;
            }
            let evMin = timeToMinutes(r.time);
            let dur = r.duration_min || 60;
            // Include ongoing or upcoming today
            if (evMin + Math.min(dur, 45) >= nowMin) {
                upcoming.push(r);
            }
        }

        root.todayEvents = sorted;
        root.upcomingCount = upcoming.length;
        root.upcomingEvents = upcoming.slice(0, 5);
        root.nextEvent = upcoming.length > 0 ? upcoming[0] : null;
        root.laterEvents = upcoming.length > 1 ? upcoming.slice(1, 4) : [];
    }

    Process {
        id: agendaProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.lastFetchMs = Date.now();
                let txt = text.trim();
                if (!txt || !txt.startsWith("[")) return;
                try {
                    let list = JSON.parse(txt);
                    if (Array.isArray(list)) root.rebuildSchedule(list);
                } catch(e) {}
            }
        }
    }

    function fetchToday() {
        if (agendaProc.running) return;
        let dStr = Qt.formatDate(new Date(), "yyyy-MM-dd");
        agendaProc.command = ["/home/ferram/.local/bin/hypr-reminders", "list", "--date", dStr];
        agendaProc.running = true;
    }

    Component.onCompleted: fetchToday()

    Timer {
        interval: 60000
        repeat: true
        running: root.isLive
        onTriggered: {
            if (root.isLive) root.fetchToday();
        }
    }

    onIsLiveChanged: {
        if (isLive && (Date.now() - root.lastFetchMs > 30000)) {
            fetchToday();
        } else if (isLive && root.todayEvents.length > 0) {
            rebuildSchedule(root.todayEvents);
        }
    }

    // Drag & right-click menu MouseArea
    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: isDragging ? Qt.ClosedHandCursor : (containsMouse ? Qt.PointingHandCursor : Qt.ArrowCursor)
        acceptedButtons: Qt.LeftButton

        property real startScreenX: 0
        property real startScreenY: 0
        property bool isDragging: false

        onPressed: (mouse) => {
            if (mouse.button !== Qt.LeftButton) return;
            let canvasPt = mapToItem(root.wrapper ? root.wrapper.parent : root.parent, mouse.x, mouse.y);
            startScreenX = canvasPt.x;
            startScreenY = canvasPt.y;
            isDragging = false;
        }

        onPositionChanged: (mouse) => {
            if (!hoverArea.pressed || (mouse.buttons & Qt.LeftButton) === 0) {
                if (isDragging) {
                    isDragging = false;
                    if (root.wrapper) root.wrapper.endDrag();
                }
                return;
            }
            let canvasPt = mapToItem(root.wrapper ? root.wrapper.parent : root.parent, mouse.x, mouse.y);
            let dx = canvasPt.x - startScreenX;
            let dy = canvasPt.y - startScreenY;
            if (!isDragging && Math.hypot(dx, dy) > 4) {
                isDragging = true;
                if (root.wrapper) root.wrapper.startDrag(mouse.x, mouse.y);
            }
            if (isDragging && root.wrapper) root.wrapper.updateDrag(dx, dy);
        }

        onReleased: {
            if (isDragging) {
                isDragging = false;
                if (root.wrapper) root.wrapper.endDrag();
            }
        }

        onCanceled: {
            if (isDragging) {
                isDragging = false;
                if (root.wrapper) root.wrapper.endDrag();
            }
        }

        onClicked: (mouse) => {
            if (mouse.button !== Qt.LeftButton || isDragging) return;
            if (root.wrapper && root.wrapper.overlay && root.wrapper.overlay.showGridGuide) return;
            root.fetchToday();
        }
    }

    readonly property color accentCol: theme.blueLight != "" ? theme.blueLight : theme.blue

    // =========================================================================
    // DYNAMIC MODE: Aesthetic macOS Frosted List (with Category Icons)
    // =========================================================================
    Item {
        visible: root.widgetTheme !== "retro"
        anchors.fill: parent

        // Dynamic Wallpaper Color Wash when widgetTheme === "dynamic"
        Rectangle {
            visible: root.widgetTheme === "dynamic"
            anchors.fill: parent
            radius: 20
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.28) }
                GradientStop { position: 1.0; color: Qt.rgba(theme.blueDeep.r, theme.blueDeep.g, theme.blueDeep.b, 0.12) }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 13
            spacing: 7

            // Clean Header: "Today" + Count Pill + Date Pill
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "Today"
                    color: root.isLight ? "#0f172a" : "#ffffff"
                    font.family: theme.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.Bold
                }

                Rectangle {
                    visible: root.upcomingCount > 0
                    Layout.preferredHeight: 16
                    Layout.preferredWidth: cntPillTxt.implicitWidth + 10
                    radius: 8
                    color: root.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.10)

                    Text {
                        id: cntPillTxt
                        anchors.centerIn: parent
                        text: String(root.upcomingCount)
                        color: root.accentCol
                        font.family: theme.fontFamily
                        font.pixelSize: 9
                        font.bold: true
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: dateBadgeTxt.implicitWidth + 12
                    radius: 9.5
                    color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.18)
                    border.color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.42)
                    border.width: 1

                    Text {
                        id: dateBadgeTxt
                        anchors.centerIn: parent
                        text: Qt.formatDate(new Date(), "ddd d")
                        color: root.accentCol
                        font.family: theme.fontFamily
                        font.pixelSize: 9
                        font.bold: true
                    }
                }
            }

            // Empty State when all done for today
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.upcomingEvents.length === 0

                Column {
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "󰄬"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 22
                        color: "#30d158"
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "All clear today"
                        color: theme.textSub
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }
            }

            // Next Up Spotlight Card (Larger, high-contrast aesthetic highlight)
            Rectangle {
                id: nextSpotlight
                Layout.fillWidth: true
                Layout.preferredHeight: 58
                radius: 11
                visible: !!root.nextEvent
                readonly property color evCol: root.nextEvent ? root.categoryColor(root.nextEvent.category, root.nextEvent.title) : theme.blue
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(nextSpotlight.evCol.r, nextSpotlight.evCol.g, nextSpotlight.evCol.b, 0.28) }
                    GradientStop { position: 1.0; color: Qt.rgba(nextSpotlight.evCol.r, nextSpotlight.evCol.g, nextSpotlight.evCol.b, 0.13) }
                }
                border.color: Qt.rgba(evCol.r, evCol.g, evCol.b, 0.62)
                border.width: 1
                clip: true

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 4
                    color: nextSpotlight.evCol
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 11
                    anchors.rightMargin: 10
                    anchors.topMargin: 7
                    anchors.bottomMargin: 7
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: root.nextEvent ? (root.nextEvent.all_day ? "ALL DAY" : (root.nextEvent.time || "")) : ""
                            color: Qt.lighter(nextSpotlight.evCol, 1.35)
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            Layout.preferredHeight: 17
                            Layout.preferredWidth: relSpotlightTxt.implicitWidth + 12
                            radius: 8.5
                            color: Qt.rgba(nextSpotlight.evCol.r, nextSpotlight.evCol.g, nextSpotlight.evCol.b, 0.38)
                            border.width: 1
                            border.color: Qt.rgba(nextSpotlight.evCol.r, nextSpotlight.evCol.g, nextSpotlight.evCol.b, 0.72)

                            Text {
                                id: relSpotlightTxt
                                anchors.centerIn: parent
                                text: root.relativeLabel(root.nextEvent)
                                color: "#ffffff"
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.bold: true
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        ReminderCategoryIcon {
                            Layout.alignment: Qt.AlignVCenter
                            boxSize: 15
                            category: root.nextEvent ? (root.nextEvent.category || "") : ""
                            title: root.nextEvent ? (root.nextEvent.title || "") : ""
                            notes: root.nextEvent ? (root.nextEvent.notes || "") : ""
                            logo: root.nextEvent ? (root.nextEvent.logo || "") : ""
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.nextEvent ? (root.nextEvent.title || "") : ""
                            color: root.isLight ? "#0f172a" : "#ffffff"
                            font.family: theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            // Remaining Events Today (Clean Checklist with Category Rings & Hairline Dividers)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.laterEvents.length > 0
                spacing: 0

                Repeater {
                    model: root.laterEvents
                    delegate: Item {
                        id: agRow
                        required property var modelData
                        required property int index
                        readonly property color evCol: root.categoryColor(modelData.category, modelData.title)

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.maximumHeight: 28

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 2
                            anchors.rightMargin: 2
                            spacing: 8

                            // Category Logo / Icon inside subtle ring
                            Rectangle {
                                Layout.preferredWidth: 18
                                Layout.preferredHeight: 18
                                radius: 9
                                color: Qt.rgba(agRow.evCol.r, agRow.evCol.g, agRow.evCol.b, 0.12)
                                border.width: 1
                                border.color: Qt.rgba(agRow.evCol.r, agRow.evCol.g, agRow.evCol.b, 0.30)

                                ReminderCategoryIcon {
                                    anchors.centerIn: parent
                                    boxSize: 10
                                    category: agRow.modelData.category || ""
                                    title: agRow.modelData.title || ""
                                    notes: agRow.modelData.notes || ""
                                    logo: agRow.modelData.logo || ""
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: agRow.modelData.title || ""
                                color: root.isLight ? "#0f172a" : theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            Text {
                                text: agRow.modelData.all_day ? "Day" : (agRow.modelData.time || "")
                                color: root.isLight ? "#475569" : theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Medium
                            }
                        }

                        // Clean hairline divider
                        Rectangle {
                            visible: agRow.index < root.laterEvents.length - 1
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 26
                            height: 1
                            color: root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(255, 255, 255, 0.08)
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }

            Item {
                Layout.fillHeight: true
                visible: !!root.nextEvent && root.laterEvents.length === 0
            }
        }
    }

    // =========================================================================
    // RETRO MODE: Classic Mac OS X Tiger iCal Dashboard Card (Masked Corners)
    // =========================================================================
    Item {
        id: retroAgendaRoot
        visible: root.widgetTheme === "retro"
        anchors.fill: parent
        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: retroAgendaRoot.width
                height: retroAgendaRoot.height
                radius: 20
            }
        }

        // Glossy Crimson iCal Header Bar
        Rectangle {
            id: retroAgendaHdr
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 30
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.isLight ? "#fee2e2" : "#ef4444" }
                GradientStop { position: 0.48; color: root.isLight ? "#fecaca" : "#dc2626" }
                GradientStop { position: 0.50; color: root.isLight ? "#fca5a5" : "#b91c1c" }
                GradientStop { position: 1.0; color: root.isLight ? "#fecaca" : "#991b1b" }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12

                Text {
                    text: "Today · " + Qt.formatDate(new Date(), "ddd, MMM d")
                    color: root.isLight ? "#991b1b" : "#ffffff"
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }

                Text {
                    text: String(root.upcomingCount)
                    color: root.isLight ? "#b91c1c" : "#fee2e2"
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }
            }
        }

        // Classic Ivory Paper Sheet (Light) or Dark Slate (Dark)
        Rectangle {
            anchors.top: retroAgendaHdr.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.isLight ? "#e2e8f0" : "#1a2636" }
                GradientStop { position: 1.0; color: root.isLight ? "#c6d0de" : "#0e151f" }
            }

            Text {
                anchors.centerIn: parent
                visible: root.upcomingEvents.length === 0
                text: "No events remaining today"
                color: root.isLight ? "#64748b" : "#94a3b8"
                font.family: theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 4
                visible: root.upcomingEvents.length > 0

                // Retro Spotlight for Next Up Event
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    radius: 6
                    visible: !!root.nextEvent
                    color: root.isLight ? "#fef2f2" : Qt.rgba(220/255, 38/255, 38/255, 0.16)
                    border.width: 1
                    border.color: root.isLight ? "#fecaca" : Qt.rgba(248/255, 113/255, 113/255, 0.45)
                    clip: true

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 3.5
                        color: "#dc2626"
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 9
                        anchors.rightMargin: 8
                        anchors.topMargin: 5
                        anchors.bottomMargin: 5
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: root.nextEvent ? (root.nextEvent.all_day ? "ALL DAY" : (root.nextEvent.time || "")) : ""
                                color: root.isLight ? "#b91c1c" : "#fca5a5"
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.relativeLabel(root.nextEvent)
                                color: root.isLight ? "#dc2626" : "#f87171"
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                Layout.preferredWidth: 18
                                Layout.preferredHeight: 18
                                Layout.alignment: Qt.AlignVCenter
                                radius: 9
                                color: root.isLight ? "#e2e8f0" : "#1e293b"

                                ReminderCategoryIcon {
                                    anchors.centerIn: parent
                                    boxSize: 11
                                    category: root.nextEvent ? (root.nextEvent.category || "") : ""
                                    title: root.nextEvent ? (root.nextEvent.title || "") : ""
                                    notes: root.nextEvent ? (root.nextEvent.notes || "") : ""
                                    logo: root.nextEvent ? (root.nextEvent.logo || "") : ""
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: root.nextEvent ? (root.nextEvent.title || "") : ""
                                color: root.isLight ? "#0f172a" : "#f8fafc"
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                Repeater {
                    model: root.laterEvents
                    delegate: Item {
                        id: retroRow
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.maximumHeight: 27

                        RowLayout {
                            anchors.fill: parent
                            spacing: 7

                            Rectangle {
                                Layout.preferredWidth: 17
                                Layout.preferredHeight: 17
                                Layout.alignment: Qt.AlignVCenter
                                radius: 8.5
                                color: root.isLight ? "#e2e8f0" : "#1e293b"

                                ReminderCategoryIcon {
                                    anchors.centerIn: parent
                                    boxSize: 10
                                    category: retroRow.modelData.category || ""
                                    title: retroRow.modelData.title || ""
                                    notes: retroRow.modelData.notes || ""
                                    logo: retroRow.modelData.logo || ""
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: retroRow.modelData.title || ""
                                color: root.isLight ? "#0f172a" : "#f8fafc"
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            Text {
                                text: retroRow.modelData.all_day ? "Day" : (retroRow.modelData.time || "")
                                color: root.isLight ? "#475569" : "#94a3b8"
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                        }

                        Rectangle {
                            visible: retroRow.index < root.laterEvents.length - 1
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: root.isLight ? "#cbd5e1" : Qt.rgba(1, 1, 1, 0.10)
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }
    }
}
