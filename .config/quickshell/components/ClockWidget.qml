import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme"
import "ReminderUtils.js" as ReminderUtils

Item {
    id: root

    Theme {
        id: theme
        isLight: (root.parentWindow && root.parentWindow.isLight) ? true : false
    }

    required property var parentWindow
    property string activePopupId: ""
    property var timerService: null
    property var weatherService: null
    signal togglePopup(string id)

    // Hover-open: hovering reveals the popup unpinned; a click pins it open
    // so it survives mouse-leave (e.g. while typing in a field).
    property bool hoverPinned: false

    Timer {
        id: hoverClose
        interval: 400
        onTriggered: {
            if (!popupHover.hovered && !root.hoverPinned && root.activePopupId === "clock")
                root.togglePopup("clock");
        }
    }

    // Popup outro: keep the surface mapped ~500ms so the close anim plays
    readonly property bool popupOpen: root.activePopupId === "clock"
    property bool popupOutro: false
    property bool contentRevealed: false
    onPopupOpenChanged: {
        if (!popupOpen) { popupOutro = true; outroTimer.restart(); contentRevealed = false; }
        else {
            revealDelay.restart();
            if (!ghProc.running) ghProc.running = true;
            if (!agentsProc.running) agentsProc.running = true;
        }
    }
    Timer { id: outroTimer; interval: 500; onTriggered: root.popupOutro = false }
    // Two-phase island open: window morphs first, content crossfades in
    Timer { id: revealDelay; interval: 170; onTriggered: root.contentRevealed = true }

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    property string uptimeStr: "Up"
    Process {
        id: uptimeProc
        command: ["uptime", "-p"]
        running: true
        stdout: StdioCollector {
            onTextChanged: {
                let txt = text.trim();
                if (txt.startsWith("up ")) txt = txt.substring(3);
                root.uptimeStr = txt;
            }
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: uptimeProc.running = true
    }

    // Time & Date strings
    property string timeStr: Qt.formatDateTime(clock.date, "hh:mm")
    property string secondsStr: Qt.formatDateTime(clock.date, "ss")
    property string dateShortStr: Qt.formatDateTime(clock.date, "ddd, MMM d")
    property string dateFullStr: Qt.formatDateTime(clock.date, "dddd, MMMM d, yyyy")

    property string timerIconUri: {
        let col = theme.urlColor((root.timerService && root.timerService.finishedCount > 0) ? theme.red : theme.blueLight);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'>" +
               "<line x1='10' x2='14' y1='2' y2='2'/><line x1='12' x2='15' y1='14' y2='11'/><circle cx='12' cy='14' r='8'/>" +
               "</svg>";
    }

    property string calendarIconUri: {
        let col = theme.urlColor(theme.blueLight);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'>" +
               "<rect x='3' y='4' width='18' height='18' rx='2'/><line x1='16' x2='16' y1='2' y2='6'/><line x1='8' x2='8' y1='2' y2='6'/><line x1='3' x2='21' y1='10' y2='10'/>" +
               "</svg>";
    }


    // Dynamic Island — live feeds for the option tiles
    property int homeIdx: 0
    // For the page components, which cannot see ids in this file
    readonly property date now: clock.date
    readonly property bool popupVisible: popup.visible
    property alias photoPicker: photoPickerProc
    property int homeDir: 1

    // Dynamic Island data feeds — GitHub contributions + running AI agents
    property int ghTodayCount: 0
    property int ghStreak: 0
    property int ghTotal: 0
    property int ghPrsCount: 0
    property var ghPrs: []
    property string ghName: ""
    property string ghUser: "dferram"
    property string ghAvatar: ""
    property int ghLongest: 0
    property var ghHeat: []
    property string ghMonthName: ""
    property int ghMonthCount: 0
    property var ghWeek: []
    property var agentsList: []

    Process {
        id: ghProc
        command: ["python3", Quickshell.shellPath("scripts/github-contributions.py"), "get", "dferram", String(clock.date.getFullYear())]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt || !txt.startsWith("{")) return;
                try {
                    let d = JSON.parse(txt);
                    root.ghStreak = d.currentStreak || 0;
                    root.ghTotal = d.total || 0;
                    root.ghPrsCount = d.openPrsCount || 0;
                    root.ghPrs = Array.isArray(d.openPrs) ? d.openPrs : [];
                    let c = 0;
                    if (Array.isArray(d.days)) {
                        for (let i = 0; i < d.days.length; i++) {
                            if (d.days[i].isToday) { c = d.days[i].count || 0; break; }
                        }
                    }
                    root.ghTodayCount = c;
                    root.ghName = d.name || "";
                    root.ghUser = d.username || "dferram";
                    root.ghAvatar = d.avatar || "";
                    root.ghLongest = d.longestStreak || 0;
                    let days = Array.isArray(d.days) ? d.days : [];
                    let ti = days.findIndex(x => x.isToday);
                    // Current month as a calendar: one row per week, one column per weekday
                    let mon = ti >= 0 ? days[ti].month : (days.length ? days[days.length - 1].month : 0);
                    let mdays = days.filter(x => x.month === mon);
                    let first = mdays.length ? mdays[0].col : 0;
                    root.ghHeat = mdays.map(x => ({ c: x.row, r: x.col - first, level: x.level, future: !!x.isFuture, today: !!x.isToday }));
                    root.ghMonthCount = mdays.reduce((n, x) => n + (x.isFuture ? 0 : (x.count || 0)), 0);
                    root.ghMonthName = mon ? ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"][mon - 1] : "";
                    root.ghWeek = ti >= 0 ? days.slice(Math.max(0, ti - 6), ti + 1).map(x => x.level) : [];
                } catch(e) {}
            }
        }
    }

    Process {
        id: agentsProc
        command: ["python3", Quickshell.shellPath("scripts/agent-status.py")]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt || !txt.startsWith("{")) return;
                try {
                    let d = JSON.parse(txt);
                    root.agentsList = Array.isArray(d.agents) ? d.agents : [];
                } catch(e) {}
            }
        }
    }

    Timer {
        interval: 10000
        repeat: true
        running: root.popupOpen
        onTriggered: if (!agentsProc.running) agentsProc.running = true
    }

    function ghLevelColor(level, future) {
        if (future) return theme.isLight ? Qt.rgba(0, 0, 0, 0.03) : Qt.rgba(1, 1, 1, 0.025);
        if (level <= 0) return theme.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.07);
        let palette = theme.isLight ? ["#9be9a8", "#40c463", "#30a14e", "#216e39"] : ["#0e4429", "#006d32", "#26a641", "#39d353"];
        return palette[Math.min(level, 4) - 1];
    }

    function agentStateColor(stateStr) {
        let st = (stateStr || "").toLowerCase();
        if (st.indexOf("wait") !== -1 || st.indexOf("approv") !== -1 || st.indexOf("input") !== -1) return "#ff9f0a";
        if (st.indexOf("work") !== -1 || st.indexOf("run") !== -1 || st.indexOf("exec") !== -1 || st.indexOf("think") !== -1) return "#30d158";
        if (st.indexOf("done") !== -1 || st.indexOf("finish") !== -1 || st.indexOf("complete") !== -1) return "#bf5af2";
        return theme.textDim;
    }

    function agentIconUri(a) {
        if (a && a.name === "Devin") return Paths.icons + "devin-desktop.png";
        if (a && a.icon) return "file://" + Quickshell.env("HOME") + "/.local/share/icons/" + (a.icon === "claude.png" ? Season.claudeIcon : a.icon);
        return Paths.icons + "devin-desktop.png";
    }

    function agentTileIconUri() {
        for (let k = 0; k < root.agentsList.length; k++) {
            let a = root.agentsList[k];
            let st = (a.state || "").toLowerCase();
            if (st.indexOf("work") === -1 && st.indexOf("run") === -1) continue;
            return root.agentIconUri(a);
        }
        if (root.agentsList.length > 0) return root.agentIconUri(root.agentsList[0]);
        return Paths.icons + "devin-desktop.png";
    }

    readonly property var nextEvent: {
        let _dep = clock.date;   // re-evaluate on each clock tick
        if (!allReminders) return null;
        let now = new Date();
        let nowMin = now.getHours() * 60 + now.getMinutes();
        const toMin = (t) => {
            if (!t) return -1;
            let p = String(t).split(":");
            return p.length === 2 ? (parseInt(p[0],10)||0) * 60 + (parseInt(p[1],10)||0) : -1;
        };
        for (let off = 0; off <= 14; off++) {
            let d = new Date(now.getTime() + off * 86400000);
            let ds = Qt.formatDate(d, "yyyy-MM-dd");
            let list = [];
            if (root.f1Calendar && root.f1Calendar[ds]) {
                let fe = root.f1Calendar[ds];
                list.push({ title: fe.raceName || "Grand Prix", time: fe.time || "", all_day: false, category: "F1" });
            }
            for (let i = 0; i < allReminders.length; i++) {
                let r = allReminders[i];
                if (!matchesReminderOnDate(r, ds)) continue;
                let rm = toMin(r.time);
                if (off === 0 && !r.all_day && rm >= 0 && rm < nowMin) continue;
                list.push(r);
            }
            if (!list.length) continue;
            list.sort((a, b) => {
                let ta = a.all_day ? -1 : toMin(a.time);
                let tb = b.all_day ? -1 : toMin(b.time);
                if (ta < 0) ta = 9999;
                if (tb < 0) tb = 9999;
                return (ta - tb) || (a.title || "").localeCompare(b.title || "");
            });
            let top = list[0];
            let day = off === 0 ? "Today" : (off === 1 ? "Tomorrow" : Qt.formatDate(d, "MMM d"));
            return { title: top.title || "Event", when: day + (top.all_day ? "" : (top.time ? " \u00b7 " + top.time : "")), category: top.category || "", notes: top.notes || "", logo: top.logo || "" };
        }
        return null;
    }

    function homeTileTitle(i) { return ["Calendar", "Weather", "Timers", "GitHub", "AI Agents"][i]; }
    function homeTileIcon(i) {
        if (i === 0) return root.calendarIconUri;
        if (i === 1) return root.weatherService ? root.weatherService.weatherIconUri : "";
        if (i === 2) return root.timerIconUri;
        if (i === 3) return Paths.icons + "github.svg";
        return root.agentTileIconUri();
    }
    function homeTilePrimary(i) {
        if (i === 0) return root.nextEvent ? root.nextEvent.title : "No upcoming events";
        if (i === 1) return (root.weatherService && root.weatherService.currentTemp !== "--")
            ? (root.weatherService.shortDesc || "Weather")
            : "Loading weather\u2026";
        if (i === 2) {
            if (root.timerService) {
                for (let k = 0; k < root.timerService.timers.length; k++) {
                    let t = root.timerService.timers[k];
                    if (t.running) return t.label;
                }
            }
            return "Quick timer";
        }
        if (i === 3) {
            if (root.ghPrs.length > 0)
                return root.ghPrsCount + " open PR" + (root.ghPrsCount === 1 ? "" : "s");
            if (root.ghTodayCount > 0)
                return root.ghTodayCount + " contribution" + (root.ghTodayCount === 1 ? "" : "s") + " today";
            return "All repos clean";
        }
        if (root.agentsList.length === 0) return "No agents running";
        let names = [];
        for (let k = 0; k < root.agentsList.length; k++) {
            let n = root.agentsList[k].name || "Agent";
            if (names.indexOf(n) === -1) names.push(n);
        }
        return names.join(" + ") + " running";
    }

    function homeTileSecondary(i) {
        if (i === 1) {
            let ws = root.weatherService;
            return (ws && ws.currentTemp !== "--" && ws.currentCity) ? "Weather \u00b7 " + ws.currentCity : "Weather";
        }
        if (i === 3 && root.ghPrs.length > 0)
            return "GitHub \u00b7 " + root.ghPrs[0].repo + " #" + root.ghPrs[0].number + " \u00b7 " + root.ghPrs[0].ago;
        return root.homeTileTitle(i);
    }

    function homeTileFigure(i) {
        if (i === 0) {
            if (!root.nextEvent) return "";
            let parts = root.nextEvent.when.split(" \u00b7 ");
            return parts.length > 1 ? parts[1] : parts[0];
        }
        if (i === 1) return (root.weatherService && root.weatherService.currentTemp !== "--")
            ? root.weatherService.currentTemp + "\u00b0"
            : "";
        if (i === 2) {
            if (root.timerService) {
                for (let k = 0; k < root.timerService.timers.length; k++) {
                    let t = root.timerService.timers[k];
                    if (t.running) return root.timerService.formatDuration(root.timerService.getRemainingSec(t));
                }
            }
            return "20:00";
        }
        if (i === 4) return root.agentsList.length > 0 ? String(root.agentsList.length) : "";
        return "";
    }

    function homeTileCaption(i) {
        if (i === 0) {
            if (!root.nextEvent) return "";
            let parts = root.nextEvent.when.split(" \u00b7 ");
            return parts.length > 1 ? parts[0] : "All day";
        }
        if (i === 1) {
            let ws = root.weatherService;
            return (ws && ws.lowTemp !== "--" && ws.highTemp !== "--")
                ? "↓" + ws.lowTemp + "°  ↑" + ws.highTemp + "°"
                : "";
        }
        if (i === 2) return root.homeTilePrimary(i) !== "Quick timer" ? "left" : "";
        if (i === 3) return root.ghStreak > 0 ? root.ghStreak + "-day streak" : (root.ghWeek.length > 0 ? "this week" : "");
        return root.agentsList.length > 0 ? (root.agentsList.length === 1 ? "session" : "sessions") : "";
    }

    function homeTileAccent(i) {
        if (i === 0) return root.nextEvent ? root.getCategoryColor(root.nextEvent.category, root.nextEvent.title) : theme.blueLight;
        if (i === 1) return theme.blueLight;
        if (i === 2) return theme.blue;
        if (i === 3) return "#8b949e";
        if (root.agentsList.length > 0) return root.agentStateColor(root.agentsList[0].state);
        return theme.textDim;
    }

    // Pill in the top bar (Pure clean time & date text, plus live timer SVG + countdown if running)
    BarPill {
        id: pill
        flat: true
        iconSource: (root.timerService && root.timerService.barBadgeText !== "") ? root.timerIconUri : ""
        badgeText: (root.timerService && root.timerService.barBadgeText) ? root.timerService.barBadgeText : ""
        badgeColor: (root.timerService && root.timerService.finishedCount > 0) ? theme.red : theme.blueLight
        text: root.timeStr
        subText: ""
        accentColor: (root.timerService && root.timerService.finishedCount > 0) ? theme.red : theme.blue
        active: root.activePopupId === "clock"
        customPadding: 12

        onClicked: {
            if (root.activePopupId === "clock" && !root.hoverPinned) { root.hoverPinned = true; return; }
            root.hoverPinned = root.activePopupId !== "clock";
            root.togglePopup("clock");
        }
        onEntered: { hoverClose.stop(); if (root.activePopupId !== "clock") { root.hoverPinned = false; root.togglePopup("clock"); } }
        onExited: hoverClose.restart()
    }

    // Calendar Navigation State
    property int navYear: clock.date.getFullYear()
    property int navMonth: clock.date.getMonth() // 0 to 11
    property string selectedDateStr: Qt.formatDate(clock.date, "yyyy-MM-dd")

    function prevMonth() {
        if (navMonth === 0) {
            navMonth = 11;
            navYear -= 1;
        } else {
            navMonth -= 1;
        }
    }

    function nextMonth() {
        if (navMonth === 11) {
            navMonth = 0;
            navYear += 1;
        } else {
            navMonth += 1;
        }
    }

    function goToToday() {
        let d = new Date();
        navYear = d.getFullYear();
        navMonth = d.getMonth();
        selectedDateStr = Qt.formatDate(d, "yyyy-MM-dd");
    }

    // Month Names Array
    readonly property var monthNames: [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]

    function getCategoryColor(cat, title) {
        if (cat === "All") return theme.frost;
        return ReminderUtils.categoryColor(cat, title);
    }

    readonly property var repeatOptions: [
        { id: "none", label: "Once" },
        { id: "daily", label: "Daily" },
        { id: "weekdays", label: "Weekdays" },
        { id: "weekly", label: "Weekly" },
        { id: "biweekly", label: "Biweekly" },
        { id: "monthly", label: "Monthly" },
        { id: "yearly", label: "Yearly" }
    ]

    function getRepeatLabel(repId, repDays) {
        let r = (repId || "none").toLowerCase();
        if (r === "weekly" && Array.isArray(repDays) && repDays.length > 0) {
            let map = { "MO": "Mo", "TU": "Tu", "WE": "We", "TH": "Th", "FR": "Fr", "SA": "Sa", "SU": "Su" };
            return repDays.map(d => map[d] || d).join(",");
        }
        for (let i = 0; i < repeatOptions.length; i++) {
            if (repeatOptions[i].id === r) return repeatOptions[i].label;
        }
        return "Once";
    }

    readonly property var communityLogos: [
        { id: "auto", label: "Auto", icon: "" },
        { id: "fof-qro", label: "FoF Qro", icon: "file://" + Quickshell.shellPath("icons/community-fof-qro.svg") },
        { id: "claude", label: "Claude", icon: "file://" + Quickshell.shellPath("icons/" + Season.claudeIcon) },
        { id: "devin", label: "Devin", icon: Paths.icons + "devin-desktop.png" },
        { id: "gdg", label: "GDG", icon: "file://" + Quickshell.shellPath("icons/community-gdg.svg") },
        { id: "default", label: "Generic", icon: "file://" + Quickshell.shellPath("icons/community-default.svg") }
    ]

    function codeIconUri(hexCol) {
        let col = theme.urlColor(hexCol);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'>" +
               "<path d='m18 16 4-4-4-4'/><path d='m6 8-4 4 4 4'/><path d='m14.5 4-5 16'/>" +
               "</svg>";
    }

    function personalIconUri() {
        let col = theme.urlColor("#f97316");
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'>" +
               "<path d='M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2'/><circle cx='12' cy='7' r='4'/>" +
               "</svg>";
    }

    function workshopsIconUri() {
        let col = theme.urlColor("#8b5cf6");
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'>" +
               "<path d='M2 3h20'/><path d='M21 3v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V3'/><path d='m7 21 5-5 5 5'/>" +
               "</svg>";
    }

    function birthdayIconUri() {
        let col = theme.urlColor("#ec4899");
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'>" +
               "<path d='M20 21v-8a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v8'/><path d='M4 16s.5-1 2-1 2.5 2 4 2 2.5-2 4-2 2.5 2 4 2 2-1 2-1'/><path d='M2 21h20'/><path d='M7 8v3'/><path d='M12 8v3'/><path d='M17 8v3'/><path d='M7 4h.01'/><path d='M12 4h.01'/><path d='M17 4h.01'/>" +
               "</svg>";
    }

    function friendsIconUri() {
        let col = theme.urlColor("#22c55e");
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'>" +
               "<path d='M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2'/><circle cx='9' cy='7' r='4'/><path d='M22 21v-2a4 4 0 0 0-3-3.87'/><path d='M16 3.13a4 4 0 0 1 0 7.75'/>" +
               "</svg>";
    }

    function sportIconUri() {
        let col = theme.urlColor("#10b981");
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
               "<path d='M6 9H4.5a2.5 2.5 0 0 1 0-5H6'/><path d='M18 9h1.5a2.5 2.5 0 0 0 0-5H18'/><path d='M4 22h16'/>" +
               "<path d='M10 14.66V17c0 .55-.47.98-.97 1.21C7.85 18.75 7 20.24 7 22'/>" +
               "<path d='M14 14.66V17c0 .55.47.98.97 1.21C16.15 18.75 17 20.24 17 22'/>" +
               "<path d='M18 2H6v7a6 6 0 0 0 12 0V2Z'/>" +
               "</svg>";
    }

    function resolveCommunityLogo(logoKey, title, notes) {
        let k = (logoKey || "").toLowerCase().trim();
        for (let i = 0; i < communityLogos.length; i++) {
            if (communityLogos[i].id !== "auto" && communityLogos[i].id === k) {
                return communityLogos[i].icon;
            }
        }
        let txt = ((title || "") + " " + (notes || "")).toLowerCase();
        if (txt.indexOf("figma") !== -1 || txt.indexOf("fof") !== -1) {
            return "file://" + Quickshell.shellPath("icons/community-fof-qro.svg");
        }
        if (txt.indexOf("claude") !== -1 || txt.indexOf("anthropic") !== -1) {
            return "file://" + Quickshell.shellPath("icons/" + Season.claudeIcon);
        }
        if (txt.indexOf("devin") !== -1 || txt.indexOf("cognition") !== -1) {
            return Paths.icons + "devin-desktop.png";
        }
        if (txt.indexOf("gdg") !== -1 || txt.indexOf("google developer") !== -1 || txt.indexOf("devfest") !== -1 || txt.indexOf("google") !== -1) {
            return "file://" + Quickshell.shellPath("icons/community-gdg.svg");
        }
        return "file://" + Quickshell.shellPath("icons/community-default.svg");
    }

    function getCategoryIconMeta(cat, title, notes, logoKey) {
        let c = (cat || "").trim();
        let cLow = c.toLowerCase();
        let tLow = (title || "").toLowerCase();
        if (c === "All") return { source: "", width: 8, height: 8 };
        if (c === "F1") return { source: Paths.icons + "f1.svg", width: 14, height: 10 };
        if (c === "NBA") {
            let nLow = (notes || "").toLowerCase();
            let hay = tLow + " " + nLow;
            if (hay.indexOf("nba finals") !== -1 || hay.indexOf("finales") !== -1 || (hay.indexOf("finals") !== -1 && hay.indexOf("conference") === -1))
                return { source: Paths.icons + "nba-finals.svg", width: 13, height: 13 };
            if (hay.indexOf("play-in") !== -1 || hay.indexOf("playin") !== -1 || hay.indexOf("play in") !== -1)
                return { source: Paths.icons + "nba-playin.svg", width: 13, height: 13 };
            if (hay.indexOf("playoff") !== -1 || hay.indexOf("conference finals") !== -1 || hay.indexOf("semifinal") !== -1)
                return { source: Paths.icons + "nba-playoffs.svg", width: 13, height: 13 };
            return { source: Paths.icons + "nba.svg", width: 10, height: 13 };
        }
        if (c === "Colgate-Palmolive") return { source: Paths.icons + "cp.svg", width: 13, height: 9 };
        if (c === "School") return { source: Paths.icons + "troyanos.svg", width: 12, height: 12 };
        if (cLow === "sara" || tLow.indexOf("sara") !== -1) return { source: Paths.shellIcons + "holiday-heart.svg", width: 12, height: 12 };
        if (cLow === "marvel" || tLow.indexOf("doomsday") !== -1 || tLow.indexOf("secret wars") !== -1 || tLow.indexOf("marvel") !== -1) return { source: Paths.shellIcons + "marvel.svg", width: 18, height: 9 };
        if (cLow === "projects") return { source: codeIconUri("#14b8a6"), width: 13, height: 13 };
        if (cLow === "free lance" || cLow === "free-lance" || cLow === "freelance") return { source: codeIconUri("#84cc16"), width: 13, height: 13 };
        if (cLow === "cumpleaños" || cLow === "cumpleanos" || cLow === "birthday" || cLow === "birthdays" || tLow.indexOf("cumpleaños") !== -1 || tLow.indexOf("cumpleanos") !== -1 || tLow.indexOf("birthday") !== -1) return { source: birthdayIconUri(), width: 13, height: 13 };
        if (cLow === "friends" || cLow === "amigos" || tLow.indexOf("friends") !== -1 || tLow.indexOf("amigos") !== -1) return { source: friendsIconUri(), width: 13, height: 13 };
        if (cLow === "personal") return { source: personalIconUri(), width: 13, height: 13 };
        if (cLow === "workshops" || cLow === "workshop") return { source: workshopsIconUri(), width: 13, height: 13 };
        if (cLow === "community") return { source: resolveCommunityLogo(logoKey, title, notes), width: 13, height: 13 };
        if (cLow === "bean") return { source: Paths.shellIcons + "bean.svg", width: 13, height: 13 };
        if (cLow === "sport" || cLow === "sports" || cLow === "deporte" || cLow === "deportes") return { source: sportIconUri(), width: 13, height: 13 };
        return { source: "", width: 8, height: 8 };
    }

    property var baseCategories: ["F1", "NBA", "Colgate-Palmolive", "Projects", "Free Lance", "Workshops", "Community", "School", "Personal", "Sara", "Marvel", "Bean", "Sport"]
    property var customCategories: []
    property var availableCategories: {
        let list = baseCategories.concat(customCategories);
        if (allReminders && Array.isArray(allReminders)) {
            for (let i = 0; i < allReminders.length; i++) {
                let c = allReminders[i].category;
                if (c && list.indexOf(c) === -1) {
                    list.push(c);
                }
            }
        }
        return list;
    }

    Process {
        id: loadCategoriesProc
        command: [Paths.bin + "hypr-reminders", "categories"]
        running: true
        stdout: StdioCollector {
            onTextChanged: {
                let txt = text.trim();
                if (!txt || !txt.startsWith("[")) return;
                try {
                    let parsed = JSON.parse(txt);
                    if (Array.isArray(parsed)) {
                        for (let i = 0; i < parsed.length; i++) {
                            let item = parsed[i];
                            if (root.baseCategories.indexOf(item) === -1 && root.customCategories.indexOf(item) === -1) {
                                root.customCategories.push(item);
                            }
                        }
                    }
                } catch(e) {}
            }
        }
    }

    Process {
        id: addCategoryProc
        property string catToAdd: ""
        command: [Paths.bin + "hypr-reminders", "add-category", catToAdd]
        onExited: {
            if (!loadCategoriesProc.running) loadCategoriesProc.running = true;
        }
    }

    function addNewCategory(catName) {
        let c = catName.trim();
        if (!c) return;
        if (root.availableCategories.indexOf(c) === -1) {
            let nextCustom = root.customCategories.slice();
            nextCustom.push(c);
            root.customCategories = nextCustom;
        }
        addCategoryProc.catToAdd = c;
        addCategoryProc.running = false;
        addCategoryProc.running = true;
    }

    // F1 Sound Preview Process
    Process {
        id: f1SoundProc
        command: ["pw-play", Paths.sounds + "f1.oga"]
    }

    Process {
        id: nbaSoundProc
        command: ["pw-play", Paths.sounds + "nba.oga"]
    }

    function playNbaSound() {
        nbaSoundProc.running = false;
        nbaSoundProc.running = true;
    }

    function playF1Sound() {
        f1SoundProc.running = false;
        f1SoundProc.running = true;
    }

    // F1 Season Race Schedule
    property var f1Calendar: ({})
    readonly property var selectedF1Event: (root.f1Calendar && root.selectedDateStr) ? root.f1Calendar[root.selectedDateStr] : null

    // NBA reminders for the selected day (real reminders imported by `hypr-reminders sync-nba`)
    readonly property var selectedNbaReminders: {
        if (!root.allReminders || !root.selectedDateStr) return [];
        if (root.selectedCategory !== "All" && root.selectedCategory !== "NBA") return [];
        let list = [];
        for (let i = 0; i < root.allReminders.length; i++) {
            let r = root.allReminders[i];
            if ((r.category || "") === "NBA" && root.matchesReminderOnDate(r, root.selectedDateStr)) list.push(r);
        }
        list.sort((a, b) => (a.time || "").localeCompare(b.time || ""));
        return list;
    }

    Process {
        id: loadF1CalendarProc
        command: ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "f1-calendar"]
        running: true
        stdout: StdioCollector {
            onTextChanged: {
                let txt = text.trim();
                if (!txt || !txt.startsWith("{")) return;
                try {
                    root.f1Calendar = JSON.parse(txt);
                } catch(e) {
                    console.log("Error parsing F1 calendar:", e);
                }
            }
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            if (!loadF1CalendarProc.running) loadF1CalendarProc.running = true;
        }
    }

    property string selectedCategory: "All"
    property bool filterDropdownOpen: false
    property bool showAddForm: false
    property string editingReminderId: ""

    // Zenity File Picker Process for attaching photos to reminders
    Process {
        id: photoPickerProc
        command: ["zenity", "--file-selection", "--title=Select Reminder Photo", "--file-filter=Images (*.png *.jpg *.jpeg *.webp *.svg) | *.png *.jpg *.jpeg *.webp *.svg"]
        stdout: StdioCollector {
            onTextChanged: {
                let p = text.trim();
                if (p) calendarTabCol.form.formPhoto = p;
            }
        }
    }

    // Reminders Data
    property var allReminders: []

    Process {
        id: loadRemindersProc
        command: [Paths.bin + "hypr-reminders", "list"]
        running: true
        stdout: StdioCollector {
            onTextChanged: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    root.allReminders = JSON.parse(txt);
                } catch(e) {
                    console.log("Error parsing reminders:", e);
                }
            }
        }
    }

    Timer {
        interval: root.activePopupId === "clock" ? 10000 : 60000
        running: true
        repeat: true
        onTriggered: {
            if (!loadRemindersProc.running) loadRemindersProc.running = true;
        }
    }
    onActivePopupIdChanged: {
        if (activePopupId === "clock" && !loadRemindersProc.running) {
            loadRemindersProc.running = true;
        }
        if (activePopupId !== "clock") root.hoverPinned = false;
    }

    function reloadReminders() {
        loadRemindersProc.running = false;
        loadRemindersProc.running = true;
    }

    Process {
        id: actionProc
        onExited: {
            root.reloadReminders();
        }
    }

    function addReminder(title, dateStr, timeStr, category, notes, photo, repeatVal, logoVal) {
        if (!title.trim()) return;
        actionProc.running = false;
        let cmd = [
            Paths.bin + "hypr-reminders", "add",
            title.trim(),
            "--date", dateStr,
            "--time", timeStr,
            "--category", category,
            "--notes", notes || "",
            "--repeat", repeatVal || "none",
            "--logo", logoVal || ""
        ];
        if (photo && photo.trim()) {
            cmd.push("--photo");
            cmd.push(photo.trim());
        }
        actionProc.command = cmd;
        actionProc.running = true;
        resetForm();
    }

    function editReminder(remId, title, dateStr, timeStr, category, notes, photo, repeatVal, logoVal) {
        if (!remId || !title.trim()) return;
        actionProc.running = false;
        let cmd = [
            Paths.bin + "hypr-reminders", "edit", remId,
            "--title", title.trim(),
            "--date", dateStr,
            "--time", timeStr,
            "--category", category,
            "--notes", notes || "",
            "--photo", photo || "",
            "--repeat", repeatVal || "none",
            "--logo", logoVal || ""
        ];
        actionProc.command = cmd;
        actionProc.running = true;
        resetForm();
    }

    function startEdit(item) {
        if (!item) return;
        editingReminderId = item.id;
        showAddForm = true;
        calendarTabCol.titleField.text = item.title || "";
        calendarTabCol.timeField.text = item.time || "12:00";
        calendarTabCol.form.formCat = item.category || "Colgate-Palmolive";
        calendarTabCol.form.formNotes = item.notes || "";
        calendarTabCol.form.formPhoto = item.photo || "";
        calendarTabCol.form.formRepeat = item.repeat || "none";
        calendarTabCol.form.formLogo = item.logo || "auto";
        calendarTabCol.form.titleError = false;
        calendarTabCol.form.showTimePicker = false;
        calendarTabCol.form.formCatDropdownOpen = false;
        Qt.callLater(() => calendarTabCol.titleField.forceActiveFocus());
    }

    function resetForm() {
        editingReminderId = "";
        showAddForm = false;
        if (calendarTabCol.titleField) calendarTabCol.titleField.text = "";
        calendarTabCol.form.formNotes = "";
        calendarTabCol.form.formPhoto = "";
        calendarTabCol.form.formRepeat = "none";
        calendarTabCol.form.formLogo = "auto";
        calendarTabCol.form.titleError = false;
        calendarTabCol.form.showTimePicker = false;
        calendarTabCol.form.formCatDropdownOpen = false;
    }

    function toggleReminder(remId) {
        actionProc.running = false;
        actionProc.command = [Paths.bin + "hypr-reminders", "toggle", remId];
        actionProc.running = true;
    }

    function deleteReminder(remId) {
        actionProc.running = false;
        actionProc.command = [Paths.bin + "hypr-reminders", "delete", remId];
        actionProc.running = true;
    }

    function adjustTime(deltaMinutes) {
        let cur = (calendarTabCol.timeField && calendarTabCol.timeField.text) ? calendarTabCol.timeField.text : "12:00";
        let parts = cur.split(":");
        let h = 12, m = 0;
        if (parts.length === 2) {
            h = parseInt(parts[0], 10) || 0;
            m = parseInt(parts[1], 10) || 0;
        }
        let total = h * 60 + m + deltaMinutes;
        while (total < 0) total += 24 * 60;
        total = total % (24 * 60);
        let newH = String(Math.floor(total / 60)).padStart(2, '0');
        let newM = String(total % 60).padStart(2, '0');
        if (calendarTabCol.timeField) calendarTabCol.timeField.text = newH + ":" + newM;
    }

    function parseDateParts(dStr) {
        if (!dStr) return null;
        let parts = dStr.split("-");
        if (parts.length !== 3) return null;
        let y = parseInt(parts[0], 10);
        let m = parseInt(parts[1], 10);
        let d = parseInt(parts[2], 10);
        if (isNaN(y) || isNaN(m) || isNaN(d)) return null;
        return { y: y, m: m, d: d, utcMs: Date.UTC(y, m - 1, d) };
    }

    function matchesReminderOnDate(rem, dStr) {
        if (!rem || !rem.date || !dStr) return false;
        if (Array.isArray(rem.exdates) && rem.exdates.indexOf(dStr) !== -1) return false;

        let rep = (rem.repeat || "none").toLowerCase();
        if (rep === "" || rep === "none") return rem.date === dStr;

        let s = parseDateParts(rem.date);
        let t = parseDateParts(dStr);
        if (!s || !t) return rem.date === dStr;
        if (t.utcMs < s.utcMs) return false;

        if (rem.repeat_until) {
            let u = parseDateParts(rem.repeat_until);
            if (u && t.utcMs > u.utcMs) return false;
        }

        let diffDays = Math.round((t.utcMs - s.utcMs) / 86400000);
        if (rep === "daily") return true;
        if (rep === "weekdays") {
            let dow = new Date(t.utcMs).getUTCDay();
            return dow >= 1 && dow <= 5;
        }
        if (rep === "weekly") {
            if (Array.isArray(rem.repeat_days) && rem.repeat_days.length > 0) {
                let dayCodes = ["SU", "MO", "TU", "WE", "TH", "FR", "SA"];
                let dow = new Date(t.utcMs).getUTCDay();
                return rem.repeat_days.indexOf(dayCodes[dow]) !== -1;
            }
            return diffDays % 7 === 0;
        }
        if (rep === "biweekly") return diffDays % 14 === 0;
        if (rep === "monthly") {
            let maxDay = new Date(Date.UTC(t.y, t.m, 0)).getUTCDate();
            return t.d === Math.min(s.d, maxDay);
        }
        if (rep === "yearly") {
            if (t.m !== s.m) return false;
            let maxDay = new Date(Date.UTC(t.y, t.m, 0)).getUTCDate();
            return t.d === Math.min(s.d, maxDay);
        }
        return rem.date === dStr;
    }

    function hasReminders(dStr) {
        if (root.f1Calendar && root.f1Calendar[dStr]) return true;
        if (!allReminders) return false;
        for (let i = 0; i < allReminders.length; i++) {
            if (matchesReminderOnDate(allReminders[i], dStr)) return true;
        }
        return false;
    }

    function getDayCategories(dStr) {
        let cats = [];
        if (root.f1Calendar && root.f1Calendar[dStr]) {
            cats.push("F1");
        }
        if (allReminders) {
            for (let i = 0; i < allReminders.length; i++) {
                let r = allReminders[i];
                if (matchesReminderOnDate(r, dStr)) {
                    let cat = r.category || "Colgate-Palmolive";
                    if (cats.indexOf(cat) === -1) {
                        cats.push(cat);
                        if (cats.length >= 3) break;
                    }
                }
            }
        }
        return cats;
    }

    function getDayReminderCount(dStr) {
        if (!allReminders) return 0;
        let count = 0;
        for (let i = 0; i < allReminders.length; i++) {
            let r = allReminders[i];
            if (matchesReminderOnDate(r, dStr)) count++;
        }
        return count;
    }

    function remindersForSelectedDate() {
        if (!allReminders) return [];
        let list = [];
        for (let i = 0; i < allReminders.length; i++) {
            let r = allReminders[i];
            if (matchesReminderOnDate(r, selectedDateStr)) {
                if (selectedCategory === "All" || r.category === selectedCategory) {
                    list.push(r);
                }
            }
        }
        list.sort((a, b) => {
            if (!!a.all_day !== !!b.all_day) return a.all_day ? 1 : -1;
            const toMin = (t) => {
                if (!t) return 9999;
                const p = String(t).split(":");
                if (p.length < 2) return 9999;
                return (parseInt(p[0], 10) || 0) * 60 + (parseInt(p[1], 10) || 0);
            };
            const diff = toMin(a.time) - toMin(b.time);
            if (diff !== 0) return diff;
            return (a.title || "").localeCompare(b.title || "");
        });
        return list;
    }

    function formatSelectedDateHeading(dateStr) {
        if (!dateStr) return "";
        let parts = dateStr.split("-");
        if (parts.length !== 3) return dateStr;
        let y = parseInt(parts[0], 10);
        let m = parseInt(parts[1], 10) - 1;
        let d = parseInt(parts[2], 10);
        let dt = new Date(y, m, d);

        let today = new Date();
        let todayStr = Qt.formatDate(today, "yyyy-MM-dd");

        let tomorrow = new Date();
        tomorrow.setDate(today.getDate() + 1);
        let tomorrowStr = Qt.formatDate(tomorrow, "yyyy-MM-dd");

        let yesterday = new Date();
        yesterday.setDate(today.getDate() - 1);
        let yesterdayStr = Qt.formatDate(yesterday, "yyyy-MM-dd");

        let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
        let monthNamesShort = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

        let dayName = dayNames[dt.getDay()];
        let monthName = monthNamesShort[m];

        if (dateStr === todayStr) {
            return "Today • " + dayName + ", " + monthName + " " + d;
        } else if (dateStr === tomorrowStr) {
            return "Tomorrow • " + dayName + ", " + monthName + " " + d;
        } else if (dateStr === yesterdayStr) {
            return "Yesterday • " + dayName + ", " + monthName + " " + d;
        } else {
            return dayName + ", " + monthName + " " + d;
        }
    }

    // Mexican Holidays Calculation (Official LFT & Traditional Mexican Dates)
    readonly property var selectedHoliday: root.getMexicanHoliday(root.selectedDateStr)

    function getHolidayIcon(hol) {
        if (!hol) return "../icons/google-calendar.svg";
        let k = hol.iconKey || "";
        if (k === "halloween") return "../icons/holiday-halloween.svg";
        if (k === "muertos") return "../icons/holiday-muertos.svg";
        if (k === "christmas") return "../icons/holiday-christmas.svg";
        if (k === "newyear") return "../icons/holiday-newyear.svg";
        if (k === "flag") return "../icons/holiday-flag.svg";
        if (k === "love") return "../icons/holiday-heart.svg";
        return "../icons/google-calendar.svg";
    }

    function getMexicanHoliday(dateStr) {
        if (!dateStr) return null;
        let parts = dateStr.split("-");
        if (parts.length !== 3) return null;
        let y = parseInt(parts[0], 10);
        let m = parseInt(parts[1], 10);
        let d = parseInt(parts[2], 10);

        // Fixed Mexican Holidays & Observances (in English matching Google Calendar)
        let fixed = {
            "1-1": { name: "New Year's Day", isOfficial: true, desc: "National Public Holiday (Federal Labor Law)", iconKey: "newyear" },
            "1-6": { name: "Three Kings' Day (Día de Reyes)", isOfficial: false, desc: "Traditional Mexican celebration of the Magi and Rosca de Reyes", iconKey: "calendar" },
            "2-2": { name: "Candlemas (Día de la Candelaria)", isOfficial: false, desc: "Traditional Tamales Feast & Blessing of the Christ Child", iconKey: "calendar" },
            "2-5": { name: "Constitution Day", isOfficial: false, desc: "Anniversary of Mexico's 1917 Political Constitution", iconKey: "flag" },
            "2-14": { name: "Valentine's Day", isOfficial: false, desc: "Celebration of Love & Friendship", iconKey: "love" },
            "2-24": { name: "Flag Day", isOfficial: false, desc: "National celebration honoring the Mexican Flag", iconKey: "flag" },
            "3-8": { name: "International Women's Day", isOfficial: false, desc: "Global celebration of women's rights and achievements", iconKey: "love" },
            "3-18": { name: "Oil Expropriation Day", isOfficial: false, desc: "Commemoration of the 1938 Petroleum Nationalization", iconKey: "flag" },
            "3-21": { name: "Benito Juárez's Birthday", isOfficial: false, desc: "Anniversary of the Great Reformer of Mexico", iconKey: "flag" },
            "4-30": { name: "Children's Day (Día del Niño)", isOfficial: false, desc: "Festivities honoring children across Mexico", iconKey: "newyear" },
            "5-1": { name: "Labor Day", isOfficial: true, desc: "National Public Holiday (Federal Labor Law)", iconKey: "calendar" },
            "5-5": { name: "Cinco de Mayo / Battle of Puebla", isOfficial: false, desc: "Historic Mexican victory in Puebla (1862)", iconKey: "flag" },
            "5-10": { name: "Mother's Day", isOfficial: false, desc: "National celebration honoring mothers across Mexico", iconKey: "love" },
            "5-15": { name: "Teacher's Day", isOfficial: false, desc: "National tribute recognizing teachers and educators", iconKey: "calendar" },
            "9-13": { name: "Heroic Cadets Day (Niños Héroes)", isOfficial: false, desc: "Defense of Chapultepec Castle (1847)", iconKey: "flag" },
            "9-15": { name: "Cry of Dolores (El Grito)", isOfficial: false, desc: "Independence Eve & traditional Cry of Freedom", iconKey: "flag" },
            "9-16": { name: "Independence Day", isOfficial: true, desc: "National Public Holiday (Federal Labor Law) · Fiesta Patria", iconKey: "flag" },
            "10-12": { name: "Columbus Day (Día de la Raza)", isOfficial: false, desc: "Meeting of Two Worlds and Cultural Diversity", iconKey: "flag" },
            "10-31": { name: "Halloween", isOfficial: false, desc: "All Hallows' Eve celebration", iconKey: "halloween" },
            "11-1": { name: "All Saints' Day", isOfficial: false, desc: "Día de los Angelitos · Day of the Dead celebration", iconKey: "muertos" },
            "11-2": { name: "Day of the Dead (Día de Muertos)", isOfficial: false, desc: "UNESCO Intangible Cultural Heritage of Humanity", iconKey: "muertos" },
            "11-20": { name: "Revolution Day", isOfficial: false, desc: "Anniversary of the 1910 Mexican Revolution", iconKey: "flag" },
            "12-12": { name: "Day of the Virgin of Guadalupe", isOfficial: false, desc: "Patron Saint of Mexico and beloved cultural tradition", iconKey: "love" },
            "12-24": { name: "Christmas Eve (Nochebuena)", isOfficial: false, desc: "Holiday family gathering and celebration", iconKey: "christmas" },
            "12-25": { name: "Christmas Day", isOfficial: true, desc: "National Public Holiday (Federal Labor Law)", iconKey: "christmas" },
            "12-28": { name: "Holy Innocents' Day", isOfficial: false, desc: "Traditional day of good-humored jokes and pranks", iconKey: "newyear" },
            "12-31": { name: "New Year's Eve", isOfficial: false, desc: "Celebration welcoming the New Year", iconKey: "newyear" }
        };

        // Cambio de Poder Ejecutivo Federal cada 6 años (1 de octubre a partir de 2024: 2024, 2030, etc.)
        if (m === 10 && d === 1 && (y % 6 === 2024 % 6)) {
            return {
                name: "Inauguration Day",
                isOfficial: true,
                desc: "National Public Holiday (Federal Labor Law - every 6 years)",
                typeLabel: "Official Holiday",
                badgeColor: "#10b981",
                iconKey: "flag"
            };
        }

        // Puentes oficiales de la Ley Federal del Trabajo (LFT Art. 74):
        // 1er lunes de febrero (en conmemoración del 5 de febrero)
        let febFirstDay = new Date(y, 1, 1).getDay();
        let febMonday = (febFirstDay === 1) ? 1 : ((8 - febFirstDay) % 7 + 1);
        if (m === 2 && d === febMonday) {
            return {
                name: "Constitution Day (Observed)",
                isOfficial: true,
                desc: "National Public Holiday (1st Monday of February)",
                typeLabel: "Official Holiday",
                badgeColor: "#10b981",
                iconKey: "flag"
            };
        }

        // 3er lunes de marzo (en conmemoración del 21 de marzo)
        let marFirstDay = new Date(y, 2, 1).getDay();
        let marMonday1 = (marFirstDay === 1) ? 1 : ((8 - marFirstDay) % 7 + 1);
        let marMonday3 = marMonday1 + 14;
        if (m === 3 && d === marMonday3) {
            return {
                name: "Benito Juárez Day (Observed)",
                isOfficial: true,
                desc: "National Public Holiday (3rd Monday of March)",
                typeLabel: "Official Holiday",
                badgeColor: "#10b981",
                iconKey: "flag"
            };
        }

        // 3er lunes de noviembre (en conmemoración del 20 de noviembre)
        let novFirstDay = new Date(y, 10, 1).getDay();
        let novMonday1 = (novFirstDay === 1) ? 1 : ((8 - novFirstDay) % 7 + 1);
        let novMonday3 = novMonday1 + 14;
        if (m === 11 && d === novMonday3) {
            return {
                name: "Revolution Day (Observed)",
                isOfficial: true,
                desc: "National Public Holiday (3rd Monday of November)",
                typeLabel: "Official Holiday",
                badgeColor: "#10b981",
                iconKey: "flag"
            };
        }

        // Semana Santa (Jueves y Viernes Santo con algoritmo Meeus/Jones)
        let a = y % 19;
        let b = Math.floor(y / 100);
        let c = y % 100;
        let dVal = Math.floor(b / 4);
        let e = b % 4;
        let f = Math.floor((b + 8) / 25);
        let g = Math.floor((b - f + 1) / 3);
        let h = (19 * a + b - dVal - g + 15) % 30;
        let i = Math.floor(c / 4);
        let k = c % 4;
        let l = (32 + 2 * e + 2 * i - h - k) % 7;
        let mVal = Math.floor((a + 11 * h + 22 * l) / 451);
        let easterMonth = Math.floor((h + l - 7 * mVal + 114) / 31);
        let easterDay = ((h + l - 7 * mVal + 114) % 31) + 1;
        let easterDate = new Date(y, easterMonth - 1, easterDay);

        let juevesSanto = new Date(easterDate);
        juevesSanto.setDate(easterDate.getDate() - 3);
        if (m === (juevesSanto.getMonth() + 1) && d === juevesSanto.getDate()) {
            return {
                name: "Maundy Thursday (Jueves Santo)",
                isOfficial: false,
                desc: "Holy Week Observance in Mexico",
                typeLabel: "Observance",
                badgeColor: "#f59e0b",
                iconKey: "calendar"
            };
        }

        let viernesSanto = new Date(easterDate);
        viernesSanto.setDate(easterDate.getDate() - 2);
        if (m === (viernesSanto.getMonth() + 1) && d === viernesSanto.getDate()) {
            return {
                name: "Good Friday (Viernes Santo)",
                isOfficial: false,
                desc: "Holy Week Observance in Mexico",
                typeLabel: "Observance",
                badgeColor: "#f59e0b",
                iconKey: "calendar"
            };
        }

        // Check fixed date
        let key = m + "-" + d;
        if (fixed[key]) {
            let item = fixed[key];
            return {
                name: item.name,
                isOfficial: item.isOfficial,
                desc: item.desc,
                typeLabel: item.isOfficial ? "Official Holiday" : "Observance",
                badgeColor: item.isOfficial ? "#10b981" : "#f59e0b",
                iconKey: item.iconKey || "calendar"
            };
        }

        return null;
    }

    function daySummaryText() {
        let hol = root.getMexicanHoliday(root.selectedDateStr);
        let prefix = hol ? (hol.name + " • ") : "";

        if (!allReminders) return prefix ? (prefix + "No scheduled events") : "No events scheduled";
        let count = 0;
        let doneCount = 0;
        for (let i = 0; i < allReminders.length; i++) {
            let r = allReminders[i];
            if (matchesReminderOnDate(r, selectedDateStr)) {
                if (selectedCategory === "All" || r.category === selectedCategory) {
                    count++;
                    if (r.done) doneCount++;
                }
            }
        }
        if (count === 0) {
            return prefix ? (prefix + (selectedCategory === "All" ? "No scheduled events" : "No " + selectedCategory + " events"))
                          : (selectedCategory === "All" ? "No scheduled events" : "No " + selectedCategory + " events");
        }
        let pending = count - doneCount;
        if (pending === 0) {
            return prefix + (count === 1 ? "1 task completed" : count + " tasks completed");
        }
        return prefix + count + (count === 1 ? " event" : " events") + " • " + pending + " pending";
    }

    // Detailed Popover Card with Full Calendar & Reminders
    PopupWindow {
        id: popup
        anchor.window: root.parentWindow
        anchor.item: pill
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 0

        visible: root.popupOpen || root.popupOutro
        // Dynamic Island: fixed surface bounds; the card morphs inside it
        // (animating the surface itself reallocates the layer-shell every frame -> janky)
        implicitWidth: 390
        implicitHeight: 700
        color: "transparent"

        Rectangle {
            id: islandCard
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            width: root.popupOpen ? parent.width : Math.max(96, pill.implicitWidth + 14)
            height: root.popupOpen ? Math.min(parent.height - anchors.topMargin, cardLayout.implicitHeight + mainScroll.anchors.topMargin + 24) : 30
            Behavior on width { NumberAnimation { duration: 520; easing.type: Easing.OutExpo } }
            Behavior on height { NumberAnimation { duration: 520; easing.type: Easing.OutExpo } }
            anchors.topMargin: 3
            clip: true
            color: (root.parentWindow && root.parentWindow.isRetro) ? "transparent" : theme.popupBg
            border.color: theme.border
            border.width: (root.parentWindow && root.parentWindow.isRetro) ? 0 : 1
            radius: theme.radiusLarge

            // Hover bridge: keeps the popup alive while the pointer is inside it
            HoverHandler {
                id: popupHover
                onHoveredChanged: hovered ? hoverClose.stop() : hoverClose.restart()
            }

            PopupThemeBackdrop {
                isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false
                isLight: theme.isLight
                cardRadius: parent.radius
                retroHeaderHeight: 44
            }

            opacity: 1.0

            // Compact-state label: the pill's clock text rides the morph
            Text {
                visible: !root.contentRevealed
                anchors.centerIn: parent
                text: root.timeStr
                color: theme.text
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.DemiBold
                z: 10
            }

            // 0. Fixed Retro iOS 6 Navigation Bar (stays pinned above scroll area)
            Item {
                visible: (root.parentWindow && root.parentWindow.isRetro) ? true : false
                opacity: root.contentRevealed ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 240 } }
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 44
                z: 5

                Text {
                    anchors.centerIn: parent
                    text: ["Today", "Calendar", "Timers", "Weather", "GitHub", "AI Agents"][pageSwipe.currentIndex]
                    color: "#ffffff"
                    font.family: theme.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.Bold
                }
            }

            Flickable {
                id: mainScroll
                opacity: root.contentRevealed ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 240 } }
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: (root.parentWindow && root.parentWindow.isRetro) ? 54 : 14
                anchors.bottomMargin: 14
                contentWidth: width
                contentHeight: cardLayout.implicitHeight
                flickableDirection: Flickable.VerticalFlick
                clip: true

                Column {
                    id: cardLayout
                    width: parent.width
                    spacing: 10

                    // Page Container (Calendar <-> Timers, no drag or transition animations)
                    Item {
                        width: parent.width
                        implicitHeight: pageSwipe.implicitHeight

                        Timer {
                            id: swipeCooldown
                            interval: 280
                            repeat: false
                        }

                        WheelHandler {
                            orientation: Qt.Horizontal
                            blocking: false
                            acceptedDevices: PointerDevice.AllDevices
                            onWheel: (event) => {
                                let dx = Math.abs(event.pixelDelta.x) > 0 ? event.pixelDelta.x : event.angleDelta.x;
                                let dy = Math.abs(event.pixelDelta.y) > 0 ? event.pixelDelta.y : event.angleDelta.y;
                                if (Math.abs(dx) > Math.abs(dy) && Math.abs(dx) > 10 && !swipeCooldown.running) {
                                    if (dx < 0 && pageSwipe.currentIndex < 5) {
                                        pageSwipe.currentIndex += 1;
                                        swipeCooldown.start();
                                    } else if (dx > 0 && pageSwipe.currentIndex > 0) {
                                        pageSwipe.currentIndex -= 1;
                                        swipeCooldown.start();
                                    }
                                    event.accepted = true;
                                } else {
                                    event.accepted = false;
                                }
                            }
                        }

                        Item {
                            id: pageSwipe
                            width: parent.width
                            property int currentIndex: 0
                            property int lastIndex: 0
                            property int swipeDir: 1
                            implicitHeight: currentIndex === 0 ? homeCol.implicitHeight : (currentIndex === 1 ? calendarTabCol.implicitHeight : (currentIndex === 2 ? timersTabCol.implicitHeight : (currentIndex === 3 ? wxTabCol.implicitHeight : (currentIndex === 4 ? ghTabCol.implicitHeight : agentsTabCol.implicitHeight))))

                            onCurrentIndexChanged: {
                                swipeDir = currentIndex >= lastIndex ? 1 : -1;
                                lastIndex = currentIndex;
                                mainScroll.returnToBounds();
                            }

                            // PAGE 0: DYNAMIC ISLAND HOME — flat option capsule (drag laterally to cycle, click to open)
                            Item {
                                id: homePageItem
                                width: pageSwipe.width
                                implicitHeight: homeCol.implicitHeight
                                visible: pageSwipe.currentIndex === 0

                            // Lateral slide-in when this page becomes current
                            onVisibleChanged: if (visible) { x = 46 * pageSwipe.swipeDir; opacity = 0; enterHome.restart(); }
                            ParallelAnimation {
                                id: enterHome
                                NumberAnimation { target: homePageItem; property: "x"; to: 0; duration: 300; easing.type: Easing.OutCubic }
                                NumberAnimation { target: homePageItem; property: "opacity"; to: 1; duration: 300; easing.type: Easing.OutCubic }
                            }
                                Column {
                                    id: homeCol
                                    width: parent.width
                                    spacing: 4

                                    // Active option content — accent-tinted plate (plain grouped card in Retro)
                                    Item {
                                        width: homeCol.width
                                        implicitHeight: 76

                                        Rectangle {
                                            id: homePlate
                                            anchors.fill: parent
                                            radius: 12
                                            property color acc: root.homeTileAccent(root.homeIdx)
                                            readonly property bool retro: (root.parentWindow && root.parentWindow.isRetro) ? true : false
                                            // The gradient child draws the border when visible; its stops are translucent, so drawing it twice would show
                                            border.width: retro ? 1 : 0
                                            border.color: retro ? theme.borderSubtle : Qt.rgba(acc.r, acc.g, acc.b, homeTileMa.containsMouse ? 0.42 : 0.22)
                                            Behavior on border.color { ColorAnimation { duration: 160 } }
                                            color: retro ? (homeTileMa.containsMouse ? theme.surfaceHover : theme.surface) : "transparent"
                                            Gradient {
                                                id: homePlateGrad
                                                orientation: Gradient.Horizontal
                                                GradientStop { position: 0.0; color: Qt.rgba(homePlate.acc.r, homePlate.acc.g, homePlate.acc.b, homeTileMa.containsMouse ? 0.24 : 0.17) }
                                                GradientStop { position: 0.55; color: Qt.rgba(homePlate.acc.r, homePlate.acc.g, homePlate.acc.b, 0.05) }
                                                GradientStop { position: 1.0; color: Qt.rgba(homePlate.acc.r, homePlate.acc.g, homePlate.acc.b, 0.02) }
                                            }

                                            // Gradient in its own item: clearing a gradient on a translucent Rectangle leaves a hole after a live theme switch
                                            Rectangle {
                                                visible: !homePlate.retro
                                                anchors.fill: parent
                                                radius: parent.radius
                                                gradient: homePlateGrad
                                                border.width: 1
                                                border.color: parent.border.color
                                            }
                                        }

                                        RowLayout {
                                            id: homeContentRow
                                            anchors.fill: parent
                                            anchors.leftMargin: 14
                                            anchors.rightMargin: 12
                                            spacing: 12

                                            Rectangle {
                                                id: homeIconBox
                                                Layout.preferredWidth: 46
                                                Layout.preferredHeight: 46
                                                Layout.alignment: Qt.AlignVCenter
                                                radius: 12
                                                property color acc: root.homeTileAccent(root.homeIdx)
                                                color: "transparent"
                                                gradient: Gradient {
                                                    GradientStop { position: 0.0; color: Qt.rgba(homeIconBox.acc.r, homeIconBox.acc.g, homeIconBox.acc.b, 0.34) }
                                                    GradientStop { position: 1.0; color: Qt.rgba(homeIconBox.acc.r, homeIconBox.acc.g, homeIconBox.acc.b, 0.10) }
                                                }
                                                border.color: Qt.rgba(acc.r, acc.g, acc.b, 0.55)
                                                border.width: 1
                                                clip: true

                                                ReminderCategoryIcon {
                                                    visible: root.homeIdx === 0 && !!root.nextEvent
                                                    anchors.centerIn: parent
                                                    boxSize: 26
                                                    category: root.nextEvent ? (root.nextEvent.category || "") : ""
                                                    title: root.nextEvent ? (root.nextEvent.title || "") : ""
                                                    notes: root.nextEvent ? (root.nextEvent.notes || "") : ""
                                                    logo: root.nextEvent ? (root.nextEvent.logo || "") : ""
                                                }

                                                Image {
                                                    visible: !(root.homeIdx === 0 && !!root.nextEvent)
                                                    anchors.centerIn: parent
                                                    width: 24
                                                    height: 24
                                                    source: root.homeTileIcon(root.homeIdx)
                                                    fillMode: Image.PreserveAspectFit
                                                    smooth: true
                                                    mipmap: true
                                                }
                                            }

                                            Column {
                                                Layout.fillWidth: true
                                                Layout.preferredWidth: 0
                                                Layout.alignment: Qt.AlignVCenter
                                                spacing: 3

                                                Text {
                                                    width: parent.width
                                                    text: root.homeTilePrimary(root.homeIdx)
                                                    color: theme.text
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: 15
                                                    font.weight: Font.DemiBold
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    width: parent.width
                                                    text: root.homeTileSecondary(root.homeIdx)
                                                    color: theme.textMuted
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: 12
                                                    font.weight: Font.Medium
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            Column {
                                                id: homeGlance
                                                Layout.alignment: Qt.AlignVCenter
                                                spacing: 3
                                                visible: root.homeTileFigure(root.homeIdx) !== "" || root.homeTileCaption(root.homeIdx) !== ""

                                                Text {
                                                    anchors.right: parent.right
                                                    visible: text !== ""
                                                    text: root.homeTileFigure(root.homeIdx)
                                                    color: theme.text
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: 20
                                                    font.weight: Font.DemiBold
                                                    font.features: { "tnum": 1 }
                                                }
                                                Row {
                                                    anchors.right: parent.right
                                                    spacing: 3
                                                    visible: root.homeIdx === 3 && root.ghWeek.length > 0

                                                    Repeater {
                                                        model: root.ghWeek
                                                        Rectangle {
                                                            width: 10
                                                            height: 10
                                                            radius: 3
                                                            color: root.ghLevelColor(modelData, false)
                                                            border.width: index === root.ghWeek.length - 1 ? 1 : 0
                                                            border.color: Qt.rgba(theme.text.r, theme.text.g, theme.text.b, 0.7)
                                                        }
                                                    }
                                                }
                                                Text {
                                                    anchors.right: parent.right
                                                    visible: text !== ""
                                                    text: root.homeTileCaption(root.homeIdx)
                                                    color: theme.textMuted
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: 11
                                                    font.weight: Font.Medium
                                                }
                                            }

                                            Image {
                                                Layout.preferredWidth: 16
                                                Layout.preferredHeight: 16
                                                Layout.alignment: Qt.AlignVCenter
                                                opacity: homeTileMa.containsMouse ? 0.9 : 0.45
                                                Behavior on opacity { NumberAnimation { duration: 140 } }
                                                sourceSize: Qt.size(32, 32)
                                                source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='" + theme.urlColor(theme.textDim) + "' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'><path d='m9 6 6 6-6 6'/></svg>"
                                            }
                                        }

                                        ParallelAnimation {
                                            id: homeSlide
                                            NumberAnimation { target: homeContentRow; property: "x"; to: 0; duration: 260; easing.type: Easing.OutCubic }
                                            NumberAnimation { target: homeContentRow; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic }
                                        }

                                        // Horizontal swipe cycles options; a short press opens the page
                                        MouseArea {
                                            id: homeTileMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            property real pressX: 0
                                            onPressed: pressX = mouse.x
                                            onReleased: {
                                                let d = mouse.x - pressX;
                                                if (d < -24 && root.homeIdx < 4) { root.homeDir = 1; root.homeIdx += 1; return; }
                                                if (d > 24 && root.homeIdx > 0) { root.homeDir = -1; root.homeIdx -= 1; return; }
                                                if (Math.abs(d) < 8) pageSwipe.currentIndex = [1, 3, 2, 4, 5][root.homeIdx];
                                            }
                                        }
                                    }
                                }
                            }

                            // PAGE 0: CALENDAR & EVENTS
                            Item {
                                id: calPageItem
                                width: pageSwipe.width
                                implicitHeight: calendarTabCol.implicitHeight
                                visible: pageSwipe.currentIndex === 1

                            // Lateral slide-in when this page becomes current
                            onVisibleChanged: if (visible) { x = 46 * pageSwipe.swipeDir; opacity = 0; enterCal.restart(); }
                            ParallelAnimation {
                                id: enterCal
                                NumberAnimation { target: calPageItem; property: "x"; to: 0; duration: 300; easing.type: Easing.OutCubic }
                                NumberAnimation { target: calPageItem; property: "opacity"; to: 1; duration: 300; easing.type: Easing.OutCubic }
                            }
                                ClockCalendarPage {
                                    id: calendarTabCol
                                    width: parent.width
                                    clock: root
                                    theme: theme
                                }
                            } // end calPageItem

                            // PAGE 1: TIMERS (iOS-inspired Scroll Wheel + Grouped Card + Active & Recents)
                            Item {
                                id: tmrPageItem
                                width: pageSwipe.width
                                implicitHeight: timersTabCol.implicitHeight
                                visible: pageSwipe.currentIndex === 2

                            // Lateral slide-in when this page becomes current
                            onVisibleChanged: if (visible) { x = 46 * pageSwipe.swipeDir; opacity = 0; enterTmr.restart(); }
                            ParallelAnimation {
                                id: enterTmr
                                NumberAnimation { target: tmrPageItem; property: "x"; to: 0; duration: 300; easing.type: Easing.OutCubic }
                                NumberAnimation { target: tmrPageItem; property: "opacity"; to: 1; duration: 300; easing.type: Easing.OutCubic }
                            }
                                ClockTimersPage {
                                    id: timersTabCol
                                    width: parent.width
                                    clock: root
                                    theme: theme
                                }
                            } // end tmrPageItem

                            // PAGE 2: WEATHER (fed by the shared WeatherService)
                            Item {
                                id: wxPageItem
                                width: pageSwipe.width
                                implicitHeight: wxTabCol.implicitHeight
                                visible: pageSwipe.currentIndex === 3

                            // Lateral slide-in when this page becomes current
                            onVisibleChanged: if (visible) { x = 46 * pageSwipe.swipeDir; opacity = 0; enterWx.restart(); }
                            ParallelAnimation {
                                id: enterWx
                                NumberAnimation { target: wxPageItem; property: "x"; to: 0; duration: 300; easing.type: Easing.OutCubic }
                                NumberAnimation { target: wxPageItem; property: "opacity"; to: 1; duration: 300; easing.type: Easing.OutCubic }
                            }
                                ClockWeatherPage {
                                    id: wxTabCol
                                    width: parent.width
                                    clock: root
                                    theme: theme
                                }
                            }
                            // PAGE 5: GITHUB — today's contributions, streak and open PRs
                            Item {
                                id: ghPageItem
                                width: pageSwipe.width
                                implicitHeight: ghTabCol.implicitHeight
                                visible: pageSwipe.currentIndex === 4

                            onVisibleChanged: if (visible) { x = 46 * pageSwipe.swipeDir; opacity = 0; enterGh.restart(); ghTabCol.reveal(); }
                            ParallelAnimation {
                                id: enterGh
                                NumberAnimation { target: ghPageItem; property: "x"; to: 0; duration: 300; easing.type: Easing.OutCubic }
                                NumberAnimation { target: ghPageItem; property: "opacity"; to: 1; duration: 300; easing.type: Easing.OutCubic }
                            }
                                ClockGithubPage {
                                    id: ghTabCol
                                    width: parent.width
                                    clock: root
                                    theme: theme
                                }
                            }
                            // PAGE 6: AI AGENTS — running agent sessions
                            Item {
                                id: agentsPageItem
                                width: pageSwipe.width
                                implicitHeight: agentsTabCol.implicitHeight
                                visible: pageSwipe.currentIndex === 5

                            onVisibleChanged: if (visible) { x = 46 * pageSwipe.swipeDir; opacity = 0; enterAg.restart(); }
                            ParallelAnimation {
                                id: enterAg
                                NumberAnimation { target: agentsPageItem; property: "x"; to: 0; duration: 300; easing.type: Easing.OutCubic }
                                NumberAnimation { target: agentsPageItem; property: "opacity"; to: 1; duration: 300; easing.type: Easing.OutCubic }
                            }
                                ClockAgentsPage {
                                    id: agentsTabCol
                                    width: parent.width
                                    clock: root
                                    theme: theme
                                }
                            }
                        } // end pageSwipe
                    } // end pageContainer wrapper Item

                    // Minimalist Page Dots Indicator (Home / Calendar / Timers / Weather / Media / GitHub / Agents)
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 6

                        Repeater {
                            model: 6
                            Rectangle {
                                property bool isCur: pageSwipe.currentIndex === index
                                property bool hasAlert: index === 2 && !!(root.timerService && root.timerService.finishedCount > 0)
                                width: isCur ? 16 : 5
                                height: 4
                                radius: 2
                                color: hasAlert ? theme.red : (isCur ? theme.blueLight : (dotMa.containsMouse ? theme.textSub : theme.textDim))

                                MouseArea {
                                    id: dotMa
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: pageSwipe.currentIndex = index
                                }
                            }
                        }
                    }


                }
            }
        }
    }
}
