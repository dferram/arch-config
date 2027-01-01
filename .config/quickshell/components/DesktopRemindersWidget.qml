import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"
import "ReminderUtils.js" as ReminderUtils
import "HeroIcons.js" as HeroIcons

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 216
    implicitHeight: 207

    radius: 20
    // Glass | Dynamic (Wallpaper Color) | Retro
    color: widgetTheme === "dynamic"
        ? Qt.rgba(Math.min(1, theme.blue.r * 0.50 + 0.10), Math.min(1, theme.blue.g * 0.50 + 0.10), Math.min(1, theme.blue.b * 0.50 + 0.10), 0.58)
        : (widgetTheme === "retro" ? "transparent" : (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass))
    border.color: widgetTheme === "dynamic"
        ? Qt.rgba(theme.blueLight.r, theme.blueLight.g, theme.blueLight.b, 0.50)
        : (widgetTheme === "retro" ? (isLight ? "#94a3b8" : "#64748b") : (isLight ? Qt.rgba(1, 1, 1, 0.72) : theme.borderSubtle))
    border.width: widgetTheme === "retro" ? 0 : 1
    clip: true

    property var monthReminders: []
    property int currentMonthCount: 0
    property var nextReminder: null
    property var weekLoad: []
    property bool loaded: false
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true
    property string widgetTheme: "dynamic"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
    property double lastFetchMs: 0

    // 0 = Split, 1 = Spotlight
    property int remViewMode: 0
    readonly property var viewNames: ["Split", "Spotlight"]
    readonly property string viewCachePath: Quickshell.env("HOME") + "/.cache/quickshell-reminders-view"

    Process {
        id: loadRemViewProc
        command: ["cat", root.viewCachePath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let v = parseInt(text.trim(), 10);
                if (!isNaN(v) && (v === 0 || v === 1)) root.remViewMode = v;
            }
        }
    }

    function cycleViewMode() {
        root.remViewMode = (root.remViewMode + 1) % 2;
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + root.remViewMode + "' > '" + root.viewCachePath + "'"]);
        styleBadgeTimer.restart();
        styleBadge.opacity = 1.0;
    }

    readonly property string shortMonthName: {
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return names[sysClock.date.getMonth()];
    }

    readonly property string currentMonthName: {
        let names = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        return names[sysClock.date.getMonth()];
    }

    SystemClock {
        id: sysClock
        precision: SystemClock.Minutes
    }

    function whenLabel(r) {
        if (!r) return "";
        const now = sysClock.date;
        const dayAhead = off => ReminderUtils.dateString(new Date(now.getFullYear(), now.getMonth(), now.getDate() + off));
        if (r.date === dayAhead(0)) return r.time && !r.all_day ? r.time : "Today";
        if (r.date === dayAhead(1)) return "Tmw";
        return Qt.formatDate(ReminderUtils.toDate(r), r.date <= dayAhead(6) ? "ddd" : "MMM d");
    }

    function whenColor(r) {
        if (r && r.date === ReminderUtils.dateString(sysClock.date))
            return root.isLight ? "#334155" : (root.isRetro ? "#cbd5e1" : theme.textMuted);
        return root.isLight ? "#64748b" : (root.isRetro ? "#94a3b8" : theme.textDim);
    }

    // Named only when the next reminder is not today
    function spotlightDay(r) {
        if (!r) return "";
        const now = sysClock.date;
        if (r.date === ReminderUtils.dateString(now)) return "";
        const tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
        return r.date === ReminderUtils.dateString(tomorrow) ? "Tomorrow" : Qt.formatDate(ReminderUtils.toDate(r), "MMM d");
    }

    // Read reminders from backend hypr-reminders
    Process {
        id: readRemindersProc
        onRunningChanged: if (!running) root.loaded = true
        command: [Paths.bin + "hypr-reminders", "list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.lastFetchMs = Date.now();
                let txt = text.trim();
                if (!txt) return;
                try {
                    let list = JSON.parse(txt);
                    if (Array.isArray(list)) {
                        let now = new Date();
                        let daysLeft = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate() - now.getDate();
                        root.monthReminders = ReminderUtils.upcoming(list, now, daysLeft);
                        root.currentMonthCount = root.monthReminders.length;
                        root.nextReminder = ReminderUtils.upcoming(list, now, 14)[0] || null;
                        let week = [];
                        for (let off = 0; off < 7; off++) {
                            let day = new Date(now.getFullYear(), now.getMonth(), now.getDate() + off);
                            week.push(list.filter(item => !item.done && ReminderUtils.occursOnDate(item, day)).length);
                        }
                        root.weekLoad = week;
                    }
                } catch(e) {}
            }
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.isLive
        onTriggered: {
            if (root.isLive && !readRemindersProc.running) readRemindersProc.running = true;
        }
    }

    onIsLiveChanged: {
        if (isLive && !readRemindersProc.running && (Date.now() - root.lastFetchMs > 25000)) {
            readRemindersProc.running = true;
        }
    }

    readonly property color accentCol: theme.blueLight !== "" ? theme.blueLight : theme.blue
    readonly property bool isRetro: root.widgetTheme === "retro"

    // Retro card: shared chrome with the stitched leather strip on top
    RetroWidgetChrome {
        id: retroRemBg
        visible: root.isRetro
        isLight: root.isLight
        topSheen: false

        // Glossy Retro iOS 5/6 Stitched Orange-Leather Header Bar
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 22
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.isLight ? "#fdba74" : "#fb923c" }
                GradientStop { position: 0.48; color: root.isLight ? "#fb923c" : "#ea580c" }
                GradientStop { position: 0.50; color: root.isLight ? "#f97316" : "#c2410c" }
                GradientStop { position: 1.0; color: root.isLight ? "#ea580c" : "#9a3412" }
            }

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 10
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.48) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.06) }
                }
            }

            // Classic stitched thread line near bottom of header
            Row {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 3
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 4
                clip: true

                Repeater {
                    model: 36
                    delegate: Rectangle {
                        width: 5
                        height: 1.2
                        radius: 0.6
                        color: Qt.rgba(1, 1, 1, 0.45)
                    }
                }
            }
        }

        // Drop shadow under stitched header
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 22
            anchors.left: parent.left
            anchors.right: parent.right
            height: 5
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, root.isLight ? 0.14 : 0.36) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // Subtle Dynamic Wallpaper Wash
    Rectangle {
        visible: root.widgetTheme === "dynamic"
        anchors.fill: parent
        radius: 20
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.28) }
            GradientStop { position: 1.0; color: Qt.rgba(theme.blueDeep.r, theme.blueDeep.g, theme.blueDeep.b, 0.12) }
        }
    }

    RowLayout {
        visible: root.remViewMode === 0
        enabled: root.loaded
        opacity: root.loaded ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // =====================================================================
        // LEFT SUMMARY COLUMN (macOS Reminders List Style)
        // =====================================================================
        Item {
            id: leftSummary
            Layout.preferredWidth: Math.max(52, Math.min(82, Math.round(root.width * 0.24)))
            Layout.fillHeight: true

            WidgetDragArea {
                onTapped: (mouse) => {
                    root.cycleViewMode();
                    if (!readRemindersProc.running) readRemindersProc.running = true;
                }
            }

            // Top: load of the next 7 days
            Item {
                id: weekChart
                anchors.top: parent.top
                anchors.topMargin: root.isRetro ? 18 : 2
                anchors.left: parent.left
                anchors.right: parent.right
                height: 34 + 4 + 10

                readonly property int peak: Math.max.apply(null, [1].concat(root.weekLoad))
                readonly property color todayColor: root.isRetro ? (root.isLight ? "#ea580c" : "#fb923c") : root.accentCol

                Repeater {
                    model: 7
                    delegate: Item {
                        id: weekDay
                        required property int index
                        readonly property int load: root.weekLoad[index] || 0
                        readonly property date day: new Date(sysClock.date.getFullYear(), sysClock.date.getMonth(), sysClock.date.getDate() + index)
                        x: index * width
                        width: weekChart.width / 7
                        height: weekChart.height

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 34 - height
                            width: 4
                            height: weekDay.load === 0 ? 2 : Math.max(5, Math.round(34 * weekDay.load / weekChart.peak))
                            radius: 2
                            color: weekDay.index === 0 ? weekChart.todayColor
                                : (root.isLight ? Qt.rgba(15 / 255, 23 / 255, 42 / 255, 0.28) : Qt.rgba(1, 1, 1, 0.30))
                            opacity: weekDay.load === 0 ? 0.5 : 1
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 34 + 4
                            text: ["S", "M", "T", "W", "T", "F", "S"][weekDay.day.getDay()]
                            color: weekDay.index === 0 ? weekChart.todayColor
                                : (root.isLight ? "#64748b" : (root.isRetro ? "#94a3b8" : theme.textDim))
                            font.family: theme.fontFamily
                            font.pixelSize: 8
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }

            // Bottom: today's date
            Column {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.isRetro ? 8 : 0
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 0

                Text {
                    text: String(sysClock.date.getDate())
                    color: root.isLight ? "#0f172a" : "#ffffff"
                    font.family: theme.fontFamily
                    font.pixelSize: Math.max(22, Math.min(30, Math.round(root.height * 0.14)))
                    font.weight: Font.Bold
                    lineHeight: 0.95
                }

                Text {
                    text: root.width >= 280 ? root.currentMonthName : root.shortMonthName
                    color: root.isRetro ? (root.isLight ? "#ea580c" : "#fb923c") : root.accentCol
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }

                Text {
                    text: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][sysClock.date.getDay()]
                    color: root.isLight ? "#64748b" : (root.isRetro ? "#94a3b8" : theme.textDim)
                    font.family: theme.fontFamily
                    font.pixelSize: 8
                    font.weight: Font.Medium
                }
            }
        }

        // Subtle vertical divider
        Rectangle {
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            Layout.topMargin: root.isRetro ? 18 : 2
            Layout.bottomMargin: 2
            color: root.isLight ? "#cbd5e1" : Qt.rgba(255, 255, 255, 0.08)
        }

        // =====================================================================
        // RIGHT CHECKLIST COLUMN (Category Icons + Hairline Dividers)
        // =====================================================================
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: root.isRetro ? 18 : 0
            contentWidth: width
            contentHeight: remColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: remColumn
                width: parent.width
                spacing: 0

                Repeater {
                    model: root.monthReminders.slice(0, root.isRetro ? 5 : 6)
                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: remColumn.width
                        height: 30

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 2
                            anchors.rightMargin: 2
                            spacing: 7

                            // Category Logo / Icon (Preserved!)
                            Item {
                                readonly property string catLow: (modelData.category || "").toLowerCase()
                                readonly property bool isCP: catLow === "colgate-palmolive" || catLow === "colgate"
                                readonly property string remKey: ReminderUtils.categoryKey(modelData.category, modelData.title, modelData.notes, modelData.logo)

                                readonly property string iconSource: {
                                    const dc = HeroIcons.dcIcon(modelData.title);
                                    if (dc !== "") return dc;
                                    switch (remKey) {
                                    case "sara": return Paths.shellIcons + "holiday-heart.svg";
                                    case "marvel": return Paths.shellIcons + "marvel.svg";
                                    case "aws": return "file://" + Quickshell.shellPath("icons/aws.svg");
                                    case "leetcode": return "file://" + Quickshell.shellPath("icons/leetcode.svg");
                                    case "plants": return "file://" + Quickshell.shellPath("icons/plant.svg");
                                    case "f1": return Paths.icons + "f1.svg";
                                    case "colgate": return Paths.icons + "cp.svg";
                                    case "school": return Paths.icons + "troyanos.svg";
                                    case "bean": return Paths.shellIcons + "bean.svg";
                                    case "nba-finals": return Paths.icons + "nba-finals.svg";
                                    case "nba-playin": return Paths.icons + "nba-playin.svg";
                                    case "nba-playoffs": return Paths.icons + "nba-playoffs.svg";
                                    case "nba": return Paths.icons + "nba.svg";
                                    case "personal": return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%23f97316' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2'/><circle cx='12' cy='7' r='4'/></svg>";
                                    case "workshops": return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%238b5cf6' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M2 3h20'/><path d='M21 3v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V3'/><path d='m7 21 5-5 5 5'/></svg>";
                                    case "projects": return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%2314b8a6' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'><path d='m18 16 4-4-4-4'/><path d='m6 8-4 4 4 4'/><path d='m14.5 4-5 16'/></svg>";
                                    case "freelance": return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%2306b6d4' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'><path d='m18 16 4-4-4-4'/><path d='m6 8-4 4 4 4'/><path d='m14.5 4-5 16'/></svg>";
                                    case "sport": return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%2384cc16' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M4 9v6'/><path d='M6.5 6.5v11'/><path d='M6.5 12h11'/><path d='M17.5 6.5v11'/><path d='M20 9v6'/></svg>";
                                    case "community-fof-qro": return "file://" + Quickshell.shellPath("icons/community-fof-qro.svg");
                                    case "community-claude": return "file://" + Quickshell.shellPath("icons/" + Season.claudeIcon);
                                    case "community-devin": return Paths.icons + "devin-desktop.png";
                                    case "community-gdg": return "file://" + Quickshell.shellPath("icons/community-gdg.svg");
                                    case "community": return "file://" + Quickshell.shellPath("icons/community-default.svg");
                                    }
                                    return "";
                                }

                                Layout.preferredWidth: root.isRetro ? 18 : 14
                                Layout.preferredHeight: root.isRetro ? 18 : 14
                                Layout.alignment: Qt.AlignVCenter

                                Rectangle {
                                    visible: root.isRetro && parent.iconSource !== "" && !(parent.isCP && !root.isLight)
                                    anchors.fill: parent
                                    radius: 9
                                    color: parent.isCP ? "#dc2626" : "#1e293b"
                                }

                                Rectangle {
                                    visible: parent.iconSource === ""
                                    anchors.centerIn: parent
                                    width: 8
                                    height: 8
                                    radius: 4
                                    color: root.isRetro ? "#ea580c" : root.accentCol
                                }

                                Image {
                                    visible: parent.iconSource !== ""
                                    anchors.centerIn: parent
                                    width: (root.isRetro && !(parent.isCP && !root.isLight)) ? 11 : 14
                                    height: (root.isRetro && !(parent.isCP && !root.isLight)) ? 11 : 14
                                    source: parent.iconSource
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }
                            }

                            // Reminder Title
                            Text {
                                Layout.fillWidth: true
                                text: modelData.title || "Reminder"
                                color: root.isLight ? "#0f172a" : (root.isRetro ? "#f8fafc" : theme.text)
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            // Compact Date
                            Text {
                                text: root.whenLabel(modelData)
                                color: root.whenColor(modelData)
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Medium
                                font.features: { "tnum": 1 }
                            }
                        }

                        // Hairline divider between rows
                        Rectangle {
                            visible: index < Math.min(root.isRetro ? 5 : 6, root.monthReminders.length) - 1
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 21
                            height: 1
                            color: root.isRetro ? (root.isLight ? "#cbd5e1" : "#233042") : Qt.rgba(255, 255, 255, 0.08)
                        }
                    }
                }

                // Empty state for current month
                Item {
                    width: parent.width
                    height: 110
                    visible: root.currentMonthCount === 0

                    Column {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "󰄟"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 22
                            color: root.isRetro ? "#94a3b8" : theme.textDim
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "No Reminders This Month"
                            color: root.isRetro ? "#475569" : theme.textSub
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Medium
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // VIEW MODE 1: Next Reminder Spotlight (with Large Category Logo)
    // =========================================================================
    Item {
        id: spotlightView
        visible: root.remViewMode === 1
        enabled: root.loaded
        opacity: root.loaded ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        anchors.fill: parent
        anchors.margins: 14

        readonly property var firstItem: root.nextReminder
        readonly property string firstCat: firstItem ? (firstItem.category || "").toLowerCase().trim() : ""
        readonly property bool isFirstCP: firstCat === "colgate-palmolive" || firstCat === "colgate"

        // A title that needs more than one line gets smaller type, a third line and a smaller badge
        readonly property bool longTitle: titleMetrics.advanceWidth > width
        readonly property int badgeSize: longTitle ? 46 : 60

        TextMetrics {
            id: titleMetrics
            text: spotlightTitle.text
            font.family: theme.fontFamily
            font.pixelSize: 18
            font.weight: Font.Bold
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.cycleViewMode()
        }

        Column {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 8

            // Large Category Logo Badge (iOS 6 Glossy Squircle in Retro)
            Item {
                id: logoContainer
                readonly property bool showLogoBadge: root.isRetro
                readonly property int iconDrawSize: showLogoBadge ? Math.round(spotlightView.badgeSize * 0.66) : (spotlightView.longTitle ? 38 : 48)
                width: showLogoBadge ? spotlightView.badgeSize : (spotlightIcon.isMarvel ? Math.round(iconDrawSize * 1.15) : iconDrawSize)
                height: showLogoBadge ? spotlightView.badgeSize : ((spotlightIcon.isMarvel || spotlightIcon.isF1 || spotlightIcon.isCP) ? Math.round(iconDrawSize * 0.72) : iconDrawSize)

                Rectangle {
                    anchors.fill: parent
                    radius: Math.round(width / 4)
                    visible: logoContainer.showLogoBadge
                    color: spotlightView.isFirstCP
                        ? "#dc2626"
                        : (root.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.07))
                    border.width: 1
                    border.color: spotlightView.isFirstCP
                        ? Qt.rgba(0, 0, 0, 0.35)
                        : (root.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.16))

                    Rectangle {
                        visible: root.isRetro
                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                        anchors.margins: 1.5
                        height: parent.height * 0.45
                        radius: Math.round(spotlightView.badgeSize / 4) - 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.isLight ? 0.65 : 0.38) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                        }
                    }
                }

                ReminderCategoryIcon {
                    id: spotlightIcon
                    anchors.centerIn: parent
                    boxSize: logoContainer.iconDrawSize
                    category: spotlightView.firstItem ? (spotlightView.firstItem.category || "") : ""
                    title: spotlightView.firstItem ? (spotlightView.firstItem.title || "") : ""
                    notes: spotlightView.firstItem ? (spotlightView.firstItem.notes || "") : ""
                    logo: spotlightView.firstItem ? (spotlightView.firstItem.logo || "") : ""
                }
            }

            Text {
                text: "NEXT REMINDER"
                color: root.isRetro ? (root.isLight ? "#ea580c" : "#fb923c") : root.accentCol
                font.family: theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 1.0
            }

            Text {
                id: spotlightTitle
                width: parent.width
                text: spotlightView.firstItem ? (spotlightView.firstItem.title || "Reminder") : "All Caught Up"
                color: root.isLight ? "#0f172a" : "#ffffff"
                font.family: theme.fontFamily
                font.pixelSize: spotlightView.longTitle ? 15 : 18
                font.weight: Font.Bold
                lineHeight: spotlightView.longTitle ? 1.08 : 1.0
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }

            Text {
                readonly property var item: spotlightView.firstItem
                width: parent.width
                text: {
                    if (!item) return "No reminders in the next two weeks";
                    const day = root.spotlightDay(item);
                    return (day !== "" ? day + " · " : "") + (item.time && !item.all_day ? item.time : "All day");
                }
                color: root.isLight ? "#475569" : (root.isRetro ? "#94a3b8" : theme.textMuted)
                font.family: theme.fontFamily
                font.pixelSize: item ? 13 : 11
                font.weight: Font.Medium
                font.features: { "tnum": 1 }
            }
        }
    }

    // Brief Style Indicator Pill when cycling modes
    Rectangle {
        id: styleBadge
        z: 20
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        width: styleBadgeTxt.implicitWidth + 14
        height: 18
        radius: 9
        color: Qt.rgba(0, 0, 0, 0.75)
        border.color: Qt.rgba(1, 1, 1, 0.18)
        border.width: 1
        opacity: 0.0
        visible: opacity > 0.01

        Behavior on opacity { NumberAnimation { duration: 180 } }

        Text {
            id: styleBadgeTxt
            anchors.centerIn: parent
            text: root.viewNames[root.remViewMode]
            color: "#ffffff"
            font.family: theme.fontFamily
            font.pixelSize: 9
            font.weight: Font.Bold
        }

        Timer {
            id: styleBadgeTimer
            interval: 1100
            onTriggered: styleBadge.opacity = 0.0
        }
    }

    WidgetSkeleton {
        active: !root.loaded
        isLight: root.isLight
        isRetro: root.isRetro
        isLive: root.isLive
        visible: root.remViewMode === 0 && opacity > 0
        variant: "rows"
        rowHeight: 30
        leading: root.isRetro ? 18 : 14
        singleLine: true
        x: 12 + leftSummary.width + 21
        y: root.isRetro ? 30 : 12
        width: root.width - x - 12
        height: root.height - y - 12
    }

    WidgetSkeleton {
        active: !root.loaded
        isLight: root.isLight
        isRetro: root.isRetro
        isLive: root.isLive
        id: remLeftSkeleton
        visible: root.remViewMode === 0 && opacity > 0
        x: 12
        y: 12
        width: leftSummary.width
        height: root.height - 24

        SkeletonBlock {
            skeleton: remLeftSkeleton
            y: root.isRetro ? 18 : 2
            width: parent.width
            height: 34
        }

        SkeletonBlock {
            skeleton: remLeftSkeleton
            y: parent.height - 52
            width: 26
            height: 24
        }

        SkeletonBlock {
            skeleton: remLeftSkeleton
            y: parent.height - 21
            width: 34
            height: 9
        }

        SkeletonBlock {
            skeleton: remLeftSkeleton
            y: parent.height - 7
            width: 44
            height: 7
        }
    }

    WidgetSkeleton {
        active: !root.loaded
        isLight: root.isLight
        isRetro: root.isRetro
        isLive: root.isLive
        id: remSpotSkeleton
        visible: root.remViewMode === 1 && opacity > 0
        anchors.fill: parent
        anchors.margins: 14

        SkeletonBlock {
            skeleton: remSpotSkeleton
            y: root.isRetro ? parent.height - 135 : parent.height - 123
            width: root.isRetro ? 60 : 48
            height: root.isRetro ? 60 : 48
            radius: root.isRetro ? 15 : 10
        }

        SkeletonBlock {
            skeleton: remSpotSkeleton
            y: parent.height - 65
            width: 98
            height: 9
        }

        SkeletonBlock {
            skeleton: remSpotSkeleton
            y: parent.height - 42
            width: parent.width * 0.9
            height: 15
        }

        SkeletonBlock {
            skeleton: remSpotSkeleton
            y: parent.height - 13
            width: 36
            height: 10
        }
    }
}
