import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../theme"
import "ReminderUtils.js" as ReminderUtils

// Today's session and the week, one kind of training per day.
// The button logs today; a tap on an earlier day logs that one.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 211
    retroTitle: todayLabel
    readonly property string todayLabel: isOptional(session, today) ? "Today, optional" : "Today"

    property var events: []
    property string today: isoDate(new Date())
    readonly property int weekday: (dayAfter(today, 0).getDay() + 6) % 7
    readonly property var session: sessionOn(today)
    readonly property bool sessionDone: isDone(session, today)
    readonly property color blue: isLight ? "#3f5fb8" : "#7c9cf5"
    readonly property color orange: isLight ? "#c2570c" : "#ff8a3d"
    readonly property string iconFont: "GeistMono Nerd Font Propo"
    readonly property var icons: ({ "Cindy": "󰔛", "Upper": "󰿗", "Lower": "󱅝", "Basketball": "󰠆", "Rest": "󰒲" })

    function isoDate(d) { return Qt.formatDate(d, "yyyy-MM-dd"); }
    function dayAfter(date, n) {
        let p = date.split("-");
        return new Date(p[0], p[1] - 1, Number(p[2]) + n);
    }
    function sessionOn(date) {
        let day = dayAfter(date, 0);
        let event = events.find(e => ReminderUtils.occursOnDate(e, day));
        if (event) return isBasketball(event) ? "Basketball" : event.title.replace(/ workout$/i, "");
        return goals.status ? goals.status.plan[(day.getDay() + 6) % 7] : "Rest";
    }
    function isBasketball(e) { return /basketball/i.test(e.title); }
    function habitOf(session) { return session === "Basketball" ? "basketball" : "workout"; }
    function tintOf(session) { return session === "Basketball" ? orange : blue; }
    function fillOf(session) { return session === "Basketball" ? "#cf6a1c" : "#4c74ab"; }
    function iconOf(session) { return icons[session.split(" ")[0]] || "󰇦"; }
    function isOptional(session, date) {
        let day = (dayAfter(date, 0).getDay() + 6) % 7;
        return !!goals.status && goals.status.optional.includes(day) && goals.status.plan[day] === session;
    }
    function isDone(session, date) {
        let habit = goals.status ? goals.status.habits.find(h => h.id === habitOf(session)) : null;
        return session !== "Rest" && !!habit && habit.week.some(d => d.date === date);
    }
    function toggle(session, date) {
        if (!editing && session !== "Rest") goals.run(["toggle", habitOf(session), date]);
    }

    GoalsData {
        id: goals
        isLive: root.isLive
    }

    Process {
        id: calendar
        command: [Paths.bin + "hypr-reminders", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.events = JSON.parse(text).filter(e => !e.done && (e.category === "Sport" || (e.category !== "NBA" && root.isBasketball(e))));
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
            root.today = root.isoDate(new Date());
            if (!calendar.running) calendar.running = true;
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: root.isRetro ? 14 : 24
        anchors.topMargin: root.isRetro ? 10 : 24
        anchors.bottomMargin: root.isRetro ? 12 : 20
        visible: goals.status !== null

        Text {
            id: label
            visible: !root.isRetro
            text: root.todayLabel
            color: root.inkMuted
            font.family: root.fontFamily
            font.pixelSize: 17
        }
        Text {
            anchors.top: root.isRetro ? parent.top : label.bottom
            anchors.left: parent.left
            anchors.leftMargin: root.isRetro ? 6 : 0
            text: root.session
            width: parent.width - 80
            elide: Text.ElideRight
            color: root.ink
            font.family: root.fontFamily
            font.pixelSize: 38
            font.weight: Font.Bold
        }

        GoalsGroup {
            id: button
            anchors.right: parent.right
            y: 3
            width: root.isRetro ? 54 : 62
            height: root.isRetro ? 38 : 58
            visible: root.session !== "Rest"
            card: root
            hovered: logArea.containsMouse
            opacity: root.isRetro ? 1 : 0
            fill: root.sessionDone ? root.fillOf(root.session) : "transparent"
        }

        GoalsCheck {
            id: check
            x: root.isRetro ? button.x + (button.width - width) / 2 : parent.width - width
            y: root.isRetro ? button.y + (button.height - height) / 2 : 6
            visible: root.session !== "Rest"
            card: root
            tint: root.isRetro ? "#ffffff" : root.tintOf(root.session)
            done: root.sessionDone
            hovered: logArea.containsMouse
            font.pixelSize: root.isRetro ? 26 : 50
        }

        WidgetDragArea {
            id: logArea
            anchors.fill: button
            enabled: root.session !== "Rest"
            idleCursor: Qt.PointingHandCursor
            onTapped: root.toggle(root.session, "today")
        }

        Text {
            anchors.right: parent.right
            y: root.isRetro ? 14 : label.y
            visible: root.session === "Rest"
            text: "Tomorrow: " + root.sessionOn(root.isoDate(root.dayAfter(root.today, 1)))
            color: root.inkMuted
            font.family: root.fontFamily
            font.pixelSize: 17
        }

        // Segmented control: today is the pressed segment
        GoalsGroup {
            id: segments
            visible: root.isRetro
            anchors.fill: weekRow
            card: root
        }

        RowLayout {
            id: weekRow
            anchors.bottom: parent.bottom
            // Wider than the card's content, so the first and last icons line up with its edges
            x: root.isRetro ? 0 : -14
            width: parent.width - 2 * x
            spacing: 0

            Repeater {
                model: 7

                delegate: Item {
                    id: cell
                    required property int index
                    readonly property string date: root.isoDate(root.dayAfter(root.today, index - root.weekday))
                    readonly property string session: root.sessionOn(date)
                    readonly property bool isToday: index === root.weekday
                    readonly property bool done: root.isDone(session, date)
                    readonly property color tint: root.tintOf(session)
                    readonly property bool optional: root.isOptional(session, date)

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: root.isRetro ? 78 : 62

                    GoalsGroup {
                        visible: root.isRetro && cell.isToday
                        anchors.fill: parent
                        card: root
                        fill: root.fillOf(cell.session)
                        radius: 0
                        topLeftRadius: cell.index === 0 ? segments.radius : 0
                        bottomLeftRadius: topLeftRadius
                        topRightRadius: cell.index === 6 ? segments.radius : 0
                        bottomRightRadius: topRightRadius
                    }
                    Rectangle {
                        visible: root.isRetro && cell.index > 0 && !cell.isToday && cell.index !== root.weekday + 1
                        y: 1
                        width: 1
                        height: parent.height - 2
                        color: root.divider
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.isRetro ? 10 : 0
                        height: 38
                        verticalAlignment: Text.AlignVCenter
                        text: cell.done ? "󰄬" : root.iconOf(cell.session)
                        color: root.isRetro && cell.isToday ? "#ffffff" : (cell.done ? cell.tint : (cell.isToday ? root.ink : root.inkMuted))
                        opacity: cell.done || cell.isToday || (cell.index > root.weekday && cell.session !== "Rest" && !cell.optional) ? 1 : 0.4
                        font.family: root.iconFont
                        font.pixelSize: cell.session === "Rest" ? 22 : 30
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: root.isRetro ? 9 : 0
                        text: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][cell.index]
                        color: cell.isToday ? (root.isRetro ? "#ffffff" : root.ink) : root.inkMuted
                        font.family: root.fontFamily
                        font.pixelSize: 13
                        font.weight: cell.isToday ? Font.Bold : Font.Medium
                    }

                    WidgetDragArea {
                        enabled: cell.index <= root.weekday && cell.session !== "Rest"
                        idleCursor: Qt.PointingHandCursor
                        onTapped: root.toggle(cell.session, cell.isToday ? "today" : cell.date)
                    }
                }
            }
        }
    }
}
