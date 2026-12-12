import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 216
    implicitHeight: 207

    radius: 20
    // Glass | Dynamic (Wallpaper Color) | Retro
    color: widgetTheme === "dynamic"
        ? Qt.rgba(Math.min(1, theme.blue.r * 0.50 + 0.10), Math.min(1, theme.blue.g * 0.50 + 0.10), Math.min(1, theme.blue.b * 0.50 + 0.10), 0.58)
        : (widgetTheme === "retro" ? (isLight ? "#cfd8e4" : "#1a2636") : (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass))
    border.color: widgetTheme === "dynamic"
        ? Qt.rgba(theme.blueLight.r, theme.blueLight.g, theme.blueLight.b, 0.50)
        : (widgetTheme === "retro" ? (isLight ? "#94a3b8" : "#64748b") : (isLight ? Qt.rgba(1, 1, 1, 0.72) : theme.borderSubtle))
    border.width: widgetTheme === "retro" ? 1.5 : 1
    clip: true

    readonly property var wrapper: (root.parent && root.parent.parent && root.parent.parent.startDrag) ? root.parent.parent : null
    property var monthReminders: []
    property int currentMonthCount: 0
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
        return names[new Date().getMonth()];
    }

    readonly property string currentMonthPrefix: {
        let now = new Date();
        let y = now.getFullYear();
        let m = String(now.getMonth() + 1).padStart(2, '0');
        return y + "-" + m; // e.g. "2026-10"
    }

    readonly property string currentMonthName: {
        let names = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        return names[new Date().getMonth()];
    }

    // Read reminders from backend hypr-reminders
    Process {
        id: readRemindersProc
        command: ["/home/ferram/Personal/dotfiles/.local/bin/hypr-reminders", "list"]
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
                        let curY = now.getFullYear();
                        let curM = now.getMonth() + 1;
                        let curD = now.getDate();
                        let daysInCurM = new Date(curY, curM, 0).getDate();

                        let dayCodes = ["SU", "MO", "TU", "WE", "TH", "FR", "SA"];
                        let expanded = [];
                        for (let i = 0; i < list.length; i++) {
                            let r = list[i];
                            if (!r.date) continue;
                            let exdates = Array.isArray(r.exdates) ? r.exdates : [];
                            let rep = (r.repeat || "none").toLowerCase();
                            if (rep === "" || rep === "none") {
                                let y = curY;
                                let m = String(curM).padStart(2, '0');
                                let d = String(curD).padStart(2, '0');
                                let todayStr = y + "-" + m + "-" + d;
                                if (r.date.startsWith(root.currentMonthPrefix) && r.date >= todayStr) {
                                    expanded.push(r);
                                }
                            } else {
                                let sp = r.date.split("-");
                                if (sp.length !== 3) continue;
                                let startUtc = Date.UTC(parseInt(sp[0], 10), parseInt(sp[1], 10) - 1, parseInt(sp[2], 10));
                                let startM = parseInt(sp[1], 10);
                                let startD = parseInt(sp[2], 10);
                                let untilUtc = null;
                                if (r.repeat_until) {
                                    let up = r.repeat_until.split("-");
                                    if (up.length === 3) {
                                        untilUtc = Date.UTC(parseInt(up[0], 10), parseInt(up[1], 10) - 1, parseInt(up[2], 10));
                                    }
                                }
                                let repDays = Array.isArray(r.repeat_days) ? r.repeat_days : [];
                                for (let day = curD; day <= daysInCurM; day++) {
                                    let candStr = root.currentMonthPrefix + "-" + String(day).padStart(2, '0');
                                    if (exdates.indexOf(candStr) !== -1) continue;
                                    let tUtc = Date.UTC(curY, curM - 1, day);
                                    if (tUtc < startUtc) continue;
                                    if (untilUtc !== null && tUtc > untilUtc) continue;
                                    let diffDays = Math.round((tUtc - startUtc) / 86400000);
                                    let dow = new Date(tUtc).getUTCDay();
                                    let match = false;
                                    if (rep === "daily") match = true;
                                    else if (rep === "weekdays") match = (dow >= 1 && dow <= 5);
                                    else if (rep === "weekly") match = (repDays.length > 0) ? (repDays.indexOf(dayCodes[dow]) !== -1) : (diffDays % 7 === 0);
                                    else if (rep === "biweekly") match = (diffDays % 14 === 0);
                                    else if (rep === "monthly") match = (day === Math.min(startD, daysInCurM));
                                    else if (rep === "yearly") match = (curM === startM && day === Math.min(startD, daysInCurM));
                                    if (match) {
                                        let occ = Object.assign({}, r);
                                        occ.date = candStr;
                                        expanded.push(occ);
                                        break; // show next upcoming occurrence in this month
                                    }
                                }
                            }
                        }

                        // Sort by date and time
                        expanded.sort((a, b) => {
                            let da = (a.date || "") + " " + (a.time || "");
                            let db = (b.date || "") + " " + (b.time || "");
                            return da.localeCompare(db);
                        });
                        root.monthReminders = expanded;
                        root.currentMonthCount = expanded.length;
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

    readonly property color accentCol: theme.blueLight != "" ? theme.blueLight : theme.blue
    readonly property bool isRetro: root.widgetTheme === "retro"

    // Retro Paper Background when Retro Mode is active (Masked cleanly to card corners)
    Item {
        id: retroRemBg
        visible: root.isRetro
        anchors.fill: parent
        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: retroRemBg.width
                height: retroRemBg.height
                radius: 20
            }
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.isLight ? "#e2e8f0" : "#1a2636" }
                GradientStop { position: 1.0; color: root.isLight ? "#c6d0de" : "#0e151f" }
            }
        }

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

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property real startScreenX: 0
                property real startScreenY: 0
                property bool isDragging: false

                onPressed: (mouse) => {
                    if (mouse.button !== Qt.LeftButton) return;
                    let targetParent = (root.wrapper && root.wrapper.parent) ? root.wrapper.parent : root.parent;
                    let pt = mapToItem(targetParent, mouse.x, mouse.y);
                    startScreenX = pt.x;
                    startScreenY = pt.y;
                    isDragging = false;
                }
                onPositionChanged: (mouse) => {
                    if (!pressed || (mouse.buttons & Qt.LeftButton) === 0) {
                        if (isDragging) {
                            isDragging = false;
                            if (root.wrapper) root.wrapper.endDrag();
                        }
                        return;
                    }
                    let targetParent = (root.wrapper && root.wrapper.parent) ? root.wrapper.parent : root.parent;
                    let pt = mapToItem(targetParent, mouse.x, mouse.y);
                    let dx = pt.x - startScreenX;
                    let dy = pt.y - startScreenY;
                    if (!isDragging && Math.hypot(dx, dy) > 4) {
                        isDragging = true;
                        if (root.wrapper) root.wrapper.startDrag(mouse.x, mouse.y);
                    }
                    if (isDragging && root.wrapper) {
                        root.wrapper.updateDrag(dx, dy);
                    }
                }
                onReleased: {
                    if (isDragging && root.wrapper) {
                        isDragging = false;
                        root.wrapper.endDrag();
                    }
                }
                onCanceled: {
                    if (isDragging && root.wrapper) {
                        isDragging = false;
                        root.wrapper.endDrag();
                    }
                }
                onClicked: (mouse) => {
                    if (mouse.button !== Qt.LeftButton || isDragging) return;
                    root.cycleViewMode();
                    if (!readRemindersProc.running) readRemindersProc.running = true;
                }
            }

            // Bottom: Count + "Reminders" + Month Name (never mistaken for a date)
            Column {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 0

                Text {
                    text: String(root.currentMonthCount)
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
                    text: "Reminders"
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
            Layout.topMargin: 2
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
                                readonly property string titleLow: (modelData.title || "").toLowerCase()
                                readonly property string notesLow: (modelData.notes || "").toLowerCase()
                                readonly property string logoLow: (modelData.logo || "").toLowerCase()
                                readonly property bool isSara: catLow === "sara" || titleLow.indexOf("sara") !== -1
                                readonly property bool isMarvel: catLow === "marvel" || titleLow.indexOf("doomsday") !== -1 || titleLow.indexOf("marvel") !== -1
                                readonly property bool isF1: catLow === "f1" || titleLow.indexOf("formula 1") !== -1 || titleLow.indexOf("grand prix") !== -1
                                readonly property bool isCP: catLow === "colgate-palmolive" || catLow === "colgate"
                                readonly property bool isSchool: catLow === "school" || catLow === "troyanos"
                                readonly property bool isCode: catLow === "projects" || catLow === "free lance" || catLow === "free-lance" || catLow === "freelance"
                                readonly property bool isCommunity: catLow === "community"
                                readonly property bool isPersonal: catLow === "personal"
                                readonly property bool isWorkshops: catLow === "workshops" || catLow === "workshop"
                                readonly property bool isBean: catLow === "bean"
                                readonly property bool isSport: catLow === "sport" || catLow === "sports" || catLow === "health" || catLow === "gym" || catLow === "fitness" || catLow === "workout" || titleLow.indexOf("gym") !== -1 || titleLow.indexOf("workout") !== -1 || titleLow.indexOf("run") !== -1

                                readonly property string iconSource: {
                                    if (isSara) return "file:///home/ferram/Personal/dotfiles/.config/quickshell/icons/holiday-heart.svg";
                                    if (isMarvel) return "file:///home/ferram/Personal/dotfiles/.config/quickshell/icons/marvel.svg";
                                    if (isF1) return "file:///home/ferram/.local/share/icons/f1.svg";
                                    if (isCP) return "file:///home/ferram/.local/share/icons/cp.svg";
                                    if (isSchool) return "file:///home/ferram/.local/share/icons/troyanos.svg";
                                    if (isBean) return "file:///home/ferram/Personal/dotfiles/.config/quickshell/icons/bean.svg";
                                    if (catLow === "nba" || catLow === "basketball" || titleLow.indexOf("nba") !== -1) {
                                        let hay = titleLow + " " + (remNotes || "").toLowerCase();
                                        if (hay.indexOf("nba finals") !== -1 || hay.indexOf("finales") !== -1 || (hay.indexOf("finals") !== -1 && hay.indexOf("conference") === -1))
                                            return "file:///home/ferram/.local/share/icons/nba-finals.svg";
                                        if (hay.indexOf("play-in") !== -1 || hay.indexOf("playin") !== -1 || hay.indexOf("play in") !== -1)
                                            return "file:///home/ferram/.local/share/icons/nba-playin.svg";
                                        if (hay.indexOf("playoff") !== -1 || hay.indexOf("conference finals") !== -1 || hay.indexOf("semifinal") !== -1)
                                            return "file:///home/ferram/.local/share/icons/nba-playoffs.svg";
                                        return "file:///home/ferram/.local/share/icons/nba.svg";
                                    }
                                    if (isPersonal) return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%23f97316' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2'/><circle cx='12' cy='7' r='4'/></svg>";
                                    if (isWorkshops) return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%238b5cf6' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M2 3h20'/><path d='M21 3v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V3'/><path d='m7 21 5-5 5 5'/></svg>";
                                    if (isCode) {
                                        let hex = catLow === "projects" ? "%2314b8a6" : "%2306b6d4";
                                        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + hex + "' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'><path d='m18 16 4-4-4-4'/><path d='m6 8-4 4 4 4'/><path d='m14.5 4-5 16'/></svg>";
                                    }
                                    if (isSport) return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%2384cc16' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M4 9v6'/><path d='M6.5 6.5v11'/><path d='M6.5 12h11'/><path d='M17.5 6.5v11'/><path d='M20 9v6'/></svg>";
                                    if (isCommunity) {
                                        if (logoLow === "fof-qro") return "file://" + Quickshell.shellPath("icons/community-fof-qro.svg");
                                        if (logoLow === "claude") return "file://" + Quickshell.shellPath("icons/claude.svg");
                                        if (logoLow === "devin") return "file:///home/ferram/.local/share/icons/devin-desktop.png";
                                        if (logoLow === "gdg") return "file://" + Quickshell.shellPath("icons/community-gdg.svg");
                                        if (logoLow === "default") return "file://" + Quickshell.shellPath("icons/community-default.svg");
                                        let full = titleLow + " " + notesLow;
                                        if (full.indexOf("figma") !== -1 || full.indexOf("fof") !== -1) return "file://" + Quickshell.shellPath("icons/community-fof-qro.svg");
                                        if (full.indexOf("claude") !== -1 || full.indexOf("anthropic") !== -1) return "file://" + Quickshell.shellPath("icons/claude.svg");
                                        if (full.indexOf("devin") !== -1 || full.indexOf("cognition") !== -1) return "file:///home/ferram/.local/share/icons/devin-desktop.png";
                                        if (full.indexOf("gdg") !== -1 || full.indexOf("google developer") !== -1 || full.indexOf("devfest") !== -1 || full.indexOf("google") !== -1) return "file://" + Quickshell.shellPath("icons/community-gdg.svg");
                                        return "file://" + Quickshell.shellPath("icons/community-default.svg");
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
                                text: {
                                    let d = modelData.date ? modelData.date.split("-") : [];
                                    return d.length === 3 ? String(parseInt(d[2], 10)) : "";
                                }
                                color: root.isLight ? "#64748b" : (root.isRetro ? "#94a3b8" : theme.textDim)
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Medium
                            }
                        }

                        // Hairline divider between rows
                        Rectangle {
                            visible: index < Math.min(6, root.monthReminders.length - 1)
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 21
                            height: 1
                            color: root.isRetro ? "#cbd5e1" : Qt.rgba(255, 255, 255, 0.08)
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
        anchors.fill: parent
        anchors.margins: 14

        readonly property var firstItem: root.monthReminders.length > 0 ? root.monthReminders[0] : null
        readonly property string firstCat: firstItem ? (firstItem.category || "").toLowerCase().trim() : ""
        readonly property bool isFirstCP: firstCat === "colgate-palmolive" || firstCat === "colgate"

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.cycleViewMode()
        }

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 8

            // Large Category Logo Badge (iOS 6 Glossy Squircle in Retro)
            Item {
                width: 46
                height: 46

                Rectangle {
                    anchors.fill: parent
                    radius: root.isRetro ? 12 : 23
                    visible: !(spotlightView.isFirstCP && !root.isLight)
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
                        radius: 10
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.isLight ? 0.65 : 0.38) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                        }
                    }
                }

                ReminderCategoryIcon {
                    anchors.centerIn: parent
                    boxSize: (spotlightView.isFirstCP && !root.isLight) ? 38 : 30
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
                font.pixelSize: 9
                font.weight: Font.Bold
                font.letterSpacing: 1.0
            }

            Text {
                width: parent.width
                text: spotlightView.firstItem ? (spotlightView.firstItem.title || "Reminder") : "All Caught Up"
                color: root.isLight ? "#0f172a" : "#ffffff"
                font.family: theme.fontFamily
                font.pixelSize: 14
                font.weight: Font.Bold
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: {
                    if (!spotlightView.firstItem) return "No reminders remaining in " + root.shortMonthName;
                    let d = spotlightView.firstItem.date ? spotlightView.firstItem.date.split("-") : [];
                    let dateStr = d.length === 3 ? (root.shortMonthName + " " + parseInt(d[2], 10)) : root.shortMonthName;
                    let more = Math.max(0, root.currentMonthCount - 1);
                    return dateStr + (more > 0 ? (" · +" + more + " more") : "");
                }
                color: root.isLight ? "#475569" : "#94a3b8"
                font.family: theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.Medium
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
}
