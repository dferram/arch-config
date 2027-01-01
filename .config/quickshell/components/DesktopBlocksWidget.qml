import QtQuick
import Quickshell.Io
import "../theme"
import "DayClock.js" as DayClock

// What should I be doing? The current work, tech or workout block of the calendar, and what
// follows. From bedtime to waking up it is time to sleep, and what follows is the morning.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 211
    retroTitle: untilLabel
    readonly property string untilLabel: until >= 0 ? "Until " + hhmm(until) : "Rest of the day"

    property var now: new Date()
    property var blocks: []
    readonly property var shownCategories: ["Sport", "Colgate-Palmolive", "Course", "Projects", "Free Lance", "Workshops", "Community", "School", "Escuela"]
    // Tech that is filed under another category, such as LeetCode under Personal
    readonly property var techTitle: /leetcode|\baws\b|software|\bcod(e|ing)\b|script|cloud|linux|raspberry|hackathon/i
    property bool loaded: false
    readonly property int nowSecs: DayClock.secondsOf(now)
    // Of two blocks at once, the one that started last
    readonly property var current: asleep ? null : blocks.filter(b => start(b) <= nowSecs && nowSecs < end(b)).pop() || null
    readonly property var next: blocks.find(b => bedtime || start(b) > nowSecs) || null
    readonly property int until: {
        if (asleep) return DayClock.secs(cutoff.time);
        let ends = [];
        if (current) ends.push(end(current));
        if (next) ends.push(start(next));
        return ends.length > 0 ? Math.min(...ends) : -1;
    }
    // The next of phone off, bed and waking up
    readonly property var cutoffs: goals.status ? goals.status.evening.filter(e => ["wake", "phone", "bed"].includes(e.icon)) : []
    readonly property var cutoff: cutoffs.find(e => DayClock.secs(e.time) > nowSecs) || cutoffs[0] || null
    readonly property bool asleep: !!cutoff && cutoff.icon === "wake"
    readonly property bool bedtime: asleep && nowSecs > DayClock.secs(cutoff.time)    // asleep, before midnight
    readonly property color purple: isLight ? "#7440b8" : "#b48cf2"
    readonly property color yellow: isLight ? "#a16207" : "#ffd043"

    onBedtimeChanged: {
        blocks = [];
        fetch();
    }
    function fetch() {
        const day = new Date();
        if (bedtime) day.setDate(day.getDate() + 1);
        agenda.running = false;
        agenda.command = [Paths.bin + "hypr-reminders", "list", "--date", Qt.formatDate(day, "yyyy-MM-dd")];
        agenda.running = true;
    }

    function start(e) { return DayClock.secs(e.time); }
    function end(e) { return start(e) + (e.duration_min || 60) * 60; }
    function isShown(e) { return shownCategories.includes(e.category) || techTitle.test(e.title); }
    function hhmm(s) { return DayClock.clock(s % 86400).slice(0, -3).padStart(5, "0"); }

    GoalsData {
        id: goals
        isLive: root.isLive
    }

    Process {
        id: agenda
        stdout: StdioCollector {
            onStreamFinished: {
                if (text === "") return;    // stopped by a newer fetch
                try {
                    root.blocks = JSON.parse(text).filter(e => !e.all_day && !e.done && e.time && root.isShown(e))
                        .sort((a, b) => root.start(a) - root.start(b));
                    root.loaded = true;
                } catch (e) {
                    console.warn("hypr-reminders:", e);
                }
            }
        }
    }

    Timer {
        interval: 60000
        repeat: true
        triggeredOnStart: true
        running: root.isLive
        onTriggered: root.fetch()
    }

    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.isLive
        onTriggered: root.now = new Date()
    }

    GoalsGroup {
        visible: root.isRetro && root.loaded
        anchors.fill: parent
        anchors.margins: 12
        card: root

        Repeater {
            model: root.cutoff ? 2 : 1
            delegate: Rectangle {
                required property int index
                x: 1
                y: parent.height - (index + 1) * 36
                width: parent.width - 2
                height: 1
                color: root.divider
            }
        }
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: 26
        anchors.rightMargin: 26
        anchors.topMargin: root.isRetro ? 12 : 22
        anchors.bottomMargin: root.isRetro ? 20 : 22
        visible: root.loaded

        Item {
            id: topRow
            width: parent.width
            height: root.isRetro ? 0 : 30
            visible: !root.isRetro

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.untilLabel
                color: root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 17
            }
        }

        Row {
            anchors.top: topRow.bottom
            anchors.bottom: rows.top
            width: parent.width
            spacing: 14

            ReminderCategoryIcon {
                id: icon
                anchors.verticalCenter: parent.verticalCenter
                visible: root.current !== null
                boxSize: 32
                width: 32
                height: 32
                category: root.current ? root.current.category || "" : ""
                title: root.current ? root.current.title : ""
                notes: root.current ? root.current.notes || "" : ""
                logo: root.current ? root.current.logo || "" : ""
            }
            Text {
                id: moon
                anchors.verticalCenter: parent.verticalCenter
                visible: root.asleep
                text: "󰖔"
                color: root.purple
                font.family: "GeistMono Nerd Font Propo"
                font.pixelSize: 30
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - (moon.visible ? moon.width + parent.spacing : 0) - (icon.visible ? icon.width + parent.spacing : 0)
                text: root.asleep ? "Sleeping" : (root.current ? root.current.title : "Free time")
                color: root.ink
                font.family: root.fontFamily
                font.pixelSize: root.isRetro ? 28 : 32
                font.weight: Font.Bold
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 20
                elide: Text.ElideRight
            }
        }

        Grid {
            id: rows
            anchors.bottom: parent.bottom
            columns: 2
            columnSpacing: 20
            rowSpacing: root.isRetro ? 17 : 5

            Text {
                text: root.next ? "Then " + root.next.time : "Then"
                color: root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 16
            }
            Text {
                width: rows.parent.width - 130
                text: root.next ? root.next.title : (root.asleep ? "Nothing planned" : "Nothing else today")
                color: root.ink
                font.family: root.fontFamily
                font.pixelSize: 16
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                visible: root.cutoff !== null
                text: root.cutoff ? (root.cutoff.icon === "bed" ? "Bedtime" : root.cutoff.name) + " in" : ""
                color: root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 16
            }
            Text {
                visible: root.cutoff !== null
                text: root.cutoff ? DayClock.clock(DayClock.until(root.cutoff.time, root.nowSecs)) : ""
                color: root.asleep ? root.purple : root.yellow
                font.family: root.fontFamily
                font.pixelSize: 16
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }
    }
}
