import QtQuick
import Quickshell.Io
import "../theme"
import "DayClock.js" as DayClock

// What should I be doing? The current block of today's calendar, and what follows.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 211

    property var now: new Date()
    property var events: []
    property bool loaded: false
    readonly property int nowSecs: DayClock.secondsOf(now)
    readonly property bool resting: !!goals.status && goals.status.rest_today
    readonly property bool hasWorkout: events.some(isWorkout)
    readonly property var blocks: events.filter(e => !(resting && isWorkout(e)))
    // Of two blocks at once, the one that started last
    readonly property var current: blocks.filter(b => start(b) <= nowSecs && nowSecs < end(b)).pop() || null
    readonly property var next: blocks.find(b => start(b) > nowSecs) || null
    readonly property int until: {
        let ends = [];
        if (current) ends.push(end(current));
        if (next) ends.push(start(next));
        return ends.length > 0 ? Math.min(...ends) : -1;
    }
    readonly property var phone: goals.status ? goals.status.evening.find(e => e.icon === "phone") || null : null
    readonly property color yellow: isLight ? "#a16207" : "#ffd043"

    function start(e) { return DayClock.secs(e.time); }
    function end(e) { return start(e) + (e.duration_min || 60) * 60; }
    function isWorkout(e) { return e.category === "Sport"; }
    function hhmm(s) { return DayClock.clock(s % 86400).slice(0, -3).padStart(5, "0"); }

    GoalsData {
        id: goals
        isLive: root.isLive
    }

    Process {
        id: agenda
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.events = JSON.parse(text).filter(e => !e.all_day && e.time)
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
        onTriggered: {
            if (agenda.running) return;
            agenda.command = [Paths.bin + "hypr-reminders", "list", "--date", Qt.formatDate(new Date(), "yyyy-MM-dd")];
            agenda.running = true;
        }
    }

    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.isLive
        onTriggered: root.now = new Date()
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: 26
        anchors.rightMargin: 26
        anchors.topMargin: 22
        anchors.bottomMargin: 22
        visible: root.loaded

        Item {
            id: top
            width: parent.width
            height: 30

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.until >= 0 ? "Until " + root.hhmm(root.until) : "Rest of the day"
                color: root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 17
            }

            Text {
                anchors.right: toggle.left
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                visible: root.hasWorkout
                text: "Workout today"
                color: root.ink
                font.family: root.fontFamily
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }

            Rectangle {
                id: toggle
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: root.hasWorkout
                width: 50
                height: 30
                radius: 15
                color: root.resting ? root.track : "#f5c02e"
                Behavior on color { ColorAnimation { duration: 160 } }

                Rectangle {
                    x: root.resting ? 3 : parent.width - width - 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                    height: 24
                    radius: 12
                    color: "#ffffff"
                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }

                WidgetDragArea {
                    anchors.margins: -6
                    idleCursor: Qt.PointingHandCursor
                    onTapped: if (!root.editing) goals.run(["rest"])
                }
            }
        }

        Row {
            anchors.top: top.bottom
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
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - (icon.visible ? icon.width + parent.spacing : 0)
                text: root.current ? root.current.title : "Free time"
                color: root.ink
                font.family: root.fontFamily
                font.pixelSize: 32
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
            rowSpacing: 5

            Text {
                text: root.next ? "Then " + root.next.time : "Then"
                color: root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 16
            }
            Text {
                width: rows.parent.width - 130
                text: root.next ? root.next.title : "Nothing else today"
                color: root.ink
                font.family: root.fontFamily
                font.pixelSize: 16
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                visible: root.phone !== null
                text: "Phone off in"
                color: root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 16
            }
            Text {
                visible: root.phone !== null
                text: root.phone ? DayClock.clock(DayClock.until(root.phone.time, root.nowSecs)) : ""
                color: root.yellow
                font.family: root.fontFamily
                font.pixelSize: 16
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }
    }
}
