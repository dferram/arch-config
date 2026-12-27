import QtQuick
import "../theme"
import "ReminderUtils.js" as ReminderUtils

// Month calendar for the lock screen. The grid stretches to fill the card;
// a highlighted "Next up" strip at the bottom surfaces the closest reminder.
Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }
    property date now: new Date()
    property var reminders: []
    property color accent: theme.blue
    property bool active: false
    property bool isRetro: false
    property bool isLight: false
    radius: root.isRetro ? 12 : 16
    color: root.isRetro ? "transparent" : (root.isLight ? Qt.rgba(0.90, 0.94, 1.0, 0.42) : Qt.rgba(0.05, 0.06, 0.10, 0.55))
    border.width: root.isRetro ? 0 : 1
    border.color: theme.border
    clip: true
    implicitWidth: 280
    implicitHeight: 330

    PopupThemeBackdrop {
        isRetro: root.isRetro
        isLight: theme.isLight
        cardRadius: root.radius
        retroHeaderHeight: 44
    }

    // Liquid Glass body — crown sheen falling off over the translucent smoked base
    Rectangle {
        visible: !root.isRetro
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.isLight ? 0.11 : 0.085) }
            GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.015) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.05) }
        }
    }

    // Specular top hairline catching the key light
    Rectangle {
        visible: !root.isRetro
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.25; color: Qt.rgba(1, 1, 1, 0.32) }
            GradientStop { position: 0.75; color: Qt.rgba(1, 1, 1, 0.32) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    readonly property int year: now.getFullYear()
    readonly property int month: now.getMonth()
    readonly property int firstDow: (new Date(year, month, 1).getDay() + 6) % 7   // Monday first
    readonly property int daysInMonth: new Date(year, month + 1, 0).getDate()
    readonly property int weeks: Math.ceil((firstDow + daysInMonth) / 7)

    function pad(n) { return (n < 10 ? "0" : "") + n; }
    function dateKey(d) { return year + "-" + pad(month + 1) + "-" + pad(d); }
    function countFor(d) {
        const dObj = new Date(year, month, d);
        let c = 0;
        for (let i = 0; i < reminders.length; i++) {
            const r = reminders[i];
            if (!r || r.done || !r.date) continue;
            if (ReminderUtils.occursOnDate(r, dObj)) c++;
        }
        return c;
    }
    readonly property var upcoming: {
        const from = now.getTime() - 60000;
        const baseDay = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        const list = [];
        for (let i = 0; i < reminders.length; i++) {
            const r = reminders[i];
            if (!r || r.done || !r.date) continue;
            const rep = (r.repeat || "none").toLowerCase();
            if (rep === "" || rep === "none") {
                const dt = ReminderUtils.toDate(r);
                if (dt.getTime() >= from) {
                    list.push({
                        title: r.title || "",
                        category: r.category || "",
                        notes: r.notes || "",
                        logo: r.logo || "",
                        dt: dt
                    });
                }
            } else {
                for (let offset = 0; offset <= 30; offset++) {
                    const cand = new Date(baseDay.getFullYear(), baseDay.getMonth(), baseDay.getDate() + offset);
                    if (!ReminderUtils.occursOnDate(r, cand)) continue;
                    const cStr = cand.getFullYear() + "-" + pad(cand.getMonth() + 1) + "-" + pad(cand.getDate());
                    const dt = ReminderUtils.toDate(r, cStr);
                    if (dt.getTime() >= from) {
                        list.push({
                            title: r.title || "",
                            category: r.category || "",
                            notes: r.notes || "",
                            logo: r.logo || "",
                            dt: dt
                        });
                        break;
                    }
                }
            }
        }
        list.sort((a, b) => a.dt - b.dt);
        return list;
    }
    function relative(dt) {
        const mins = Math.round((dt - now) / 60000);
        if (mins < 1) return "Now";
        if (mins < 60) return "in " + mins + " min";
        if (dt.toDateString() === now.toDateString()) return "Today · " + Qt.formatDateTime(dt, "h:mm AP");
        const tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
        if (dt.toDateString() === tomorrow.toDateString()) return "Tomorrow · " + Qt.formatDateTime(dt, "h:mm AP");
        return Qt.locale("en_US").toString(dt, "ddd d") + " · " + Qt.formatDateTime(dt, "h:mm AP");
    }

    // ---- header ----
    Row {
        id: header
        x: 16; y: root.isRetro ? 11 : 14
        width: root.isRetro ? implicitWidth : parent.width - 32
        anchors.horizontalCenter: root.isRetro ? parent.horizontalCenter : undefined
        Text {
            text: Qt.locale("en_US").monthName(root.month)
            color: root.isRetro ? "#ffffff" : theme.text
            font.family: theme.fontFamily
            font.pixelSize: 17
            font.weight: Font.Bold
        }
        Text {
            leftPadding: 6
            text: root.year
            color: root.isRetro ? Qt.rgba(1, 1, 1, 0.85) : theme.textDim
            font.family: theme.fontFamily
            font.pixelSize: 17
            font.weight: Font.Medium
        }
    }

    // ---- footer: next-up highlight ----
    Rectangle {
        id: footer
        x: 12
        width: parent.width - 24
        height: 54
        y: parent.height - height - 12
        radius: 12
        clip: true
        readonly property var next: root.upcoming.length > 0 ? root.upcoming[0] : null
        readonly property bool soon: next !== null && (next.dt - root.now) < 3600000
        readonly property color evColor: next ? Qt.color(ReminderUtils.categoryColor(next.category, next.title)) : root.accent
        readonly property string evBadgeTextColor: ReminderUtils.contrastTextColor(evColor)
        color: Qt.rgba(evColor.r, evColor.g, evColor.b, 0.14)
        border.width: 1
        border.color: Qt.rgba(evColor.r, evColor.g, evColor.b, 0.45)

        opacity: root.active ? 1 : 0

        // icon badge colored by the next reminder's category
        Rectangle {
            id: badge
            x: 9; anchors.verticalCenter: parent.verticalCenter
            width: 36; height: 36; radius: 10
            color: footer.next ? Qt.rgba(footer.evColor.r, footer.evColor.g, footer.evColor.b, 0.18) : (root.isRetro && theme.isLight ? Qt.rgba(15/255, 23/255, 42/255, 0.05) : Qt.rgba(1, 1, 1, 0.08))
            border.width: 1
            border.color: footer.next ? Qt.rgba(footer.evColor.r, footer.evColor.g, footer.evColor.b, 0.55) : (root.isRetro && theme.isLight ? "#b9c2ce" : Qt.rgba(1, 1, 1, 0.14))

            ReminderCategoryIcon {
                visible: footer.next !== null
                anchors.centerIn: parent
                boxSize: 22
                category: footer.next ? footer.next.category : ""
                title: footer.next ? footer.next.title : ""
                notes: footer.next ? footer.next.notes : ""
                logo: footer.next ? footer.next.logo : ""
            }

            Text {
                visible: footer.next === null
                anchors.centerIn: parent
                text: "󰸗"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 16
                color: theme.textMuted
            }
        }
        Column {
            anchors.left: badge.right; anchors.leftMargin: 10
            anchors.right: parent.right; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text {
                width: parent.width
                text: footer.next ? footer.next.title : "All clear"
                elide: Text.ElideRight
                color: theme.text
                font.family: theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
            }
            Text {
                width: parent.width
                text: footer.next
                      ? root.relative(footer.next.dt) + (root.upcoming.length > 1 ? "   +" + (root.upcoming.length - 1) + " more" : "")
                      : "No upcoming reminders"
                elide: Text.ElideRight
                color: footer.next ? (footer.soon ? theme.textSub : theme.textMuted) : theme.textMuted
                font.family: theme.fontFamily; font.pixelSize: 11
                font.weight: footer.soon ? Font.Medium : Font.Normal
            }
        }
    }

    // ---- month grid (fills the space between header and footer) ----
    Item {
        id: gridArea
        x: 12
        y: root.isRetro ? 50 : (header.y + header.height + 8)
        width: parent.width - 24
        height: footer.y - y - 8

        readonly property real cellW: width / 7
        readonly property real wdH: 18
        readonly property real cellH: Math.max(18, (height - wdH) / root.weeks)

        Row {
            Repeater {
                model: ["M", "T", "W", "T", "F", "S", "S"]
                delegate: Text {
                    width: gridArea.cellW
                    height: gridArea.wdH
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: index >= 5 ? (root.isRetro ? (theme.isLight ? "#4c70a1" : "#60a5fa") : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.8)) : theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }
            }
        }

        Repeater {
            model: root.weeks * 7
            delegate: Item {
                id: cellItem
                x: (index % 7) * gridArea.cellW
                y: gridArea.wdH + Math.floor(index / 7) * gridArea.cellH
                width: gridArea.cellW
                height: gridArea.cellH
                readonly property int day: index - root.firstDow + 1
                readonly property bool valid: day >= 1 && day <= root.daysInMonth
                readonly property bool isToday: valid && day === root.now.getDate()
                readonly property bool isDecember: root.now.getMonth() === 11
                readonly property bool isChristmasEve: isDecember && valid && day === 24
                readonly property bool isChristmasDay: isDecember && valid && day === 25
                readonly property bool past: valid && day < root.now.getDate()
                readonly property int count: valid ? root.countFor(day) : 0
                readonly property real d: Math.min(gridArea.cellW, gridArea.cellH) - 6

                // staggered pop-in
                scale: root.active ? 1 : 0.6
                opacity: root.active ? 1 : 0
                Behavior on scale { SequentialAnimation { PauseAnimation { duration: 120 + index * 9 } NumberAnimation { duration: 320; easing.type: Easing.OutBack } } }
                Behavior on opacity { SequentialAnimation { PauseAnimation { duration: 120 + index * 9 } NumberAnimation { duration: 260 } } }

                // Highlight 24 (subtle gold) & 25 (festive red/gold badge + star) in December
                Rectangle {
                    anchors.centerIn: parent
                    width: cellItem.d; height: cellItem.d
                    radius: Math.max(5, Math.round(cellItem.d * 0.25))
                    visible: !cellItem.isToday && (cellItem.isChristmasEve || cellItem.isChristmasDay)
                    color: cellItem.isChristmasDay ? "transparent" : Qt.rgba(245/255, 158/255, 11/255, 0.14)
                    border.width: 1
                    border.color: cellItem.isChristmasDay ? "#fbbf24" : Qt.rgba(245/255, 158/255, 11/255, 0.65)

                    Gradient {
                        id: lockDec25Grad
                        GradientStop { position: 0.0; color: Qt.rgba(239/255, 68/255, 68/255, 0.72) }
                        GradientStop { position: 1.0; color: Qt.rgba(153/255, 27/255, 27/255, 0.85) }
                    }

                    // Gradient in its own item: clearing a gradient on a translucent Rectangle leaves a hole after a live theme switch
                    Rectangle {
                        visible: cellItem.isChristmasDay
                        anchors.fill: parent
                        radius: parent.radius
                        gradient: lockDec25Grad
                        border.width: parent.border.width
                        border.color: parent.border.color
                    }
                }

                // Mini gold 4-point star on Dec 25
                Canvas {
                    visible: cellItem.isChristmasDay
                    width: 8
                    height: 8
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 1
                    anchors.rightMargin: 2
                    z: 3
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.beginPath();
                        ctx.moveTo(4, 0);
                        ctx.lineTo(5.1, 2.9);
                        ctx.lineTo(8, 4);
                        ctx.lineTo(5.1, 5.1);
                        ctx.lineTo(4, 8);
                        ctx.lineTo(2.9, 5.1);
                        ctx.lineTo(0, 4);
                        ctx.lineTo(2.9, 2.9);
                        ctx.closePath();
                        ctx.fillStyle = "#fde047";
                        ctx.fill();
                    }
                }

                CalendarDayTile {
                    id: todayTile
                    anchors.centerIn: parent
                    width: cellItem.d; height: cellItem.d
                    visible: cellItem.isToday
                    accentColor: root.isRetro ? (theme.isLight ? "#4c70a1" : "#5b81b3") : "#94a3b8"
                    SequentialAnimation on opacity {
                        running: cellItem.isToday && root.active
                        loops: Animation.Infinite
                        NumberAnimation { from: 1.0; to: 0.72; duration: 1400; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 0.72; to: 1.0; duration: 1400; easing.type: Easing.InOutSine }
                    }
                }
                // soft rounded-square ring on days with reminders (neutral)
                Rectangle {
                    anchors.centerIn: parent
                    width: cellItem.d; height: cellItem.d
                    radius: Math.max(5, Math.round(cellItem.d * 0.25))
                    visible: cellItem.count > 0 && !cellItem.isToday && !cellItem.isChristmasEve && !cellItem.isChristmasDay
                    color: root.isRetro && theme.isLight ? Qt.rgba(76/255, 112/255, 161/255, 0.10) : Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1
                    border.color: root.isRetro && theme.isLight ? Qt.rgba(76/255, 112/255, 161/255, 0.42) : Qt.rgba(1, 1, 1, 0.28)
                }
                Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: cellItem.count > 0 ? -1 : (cellItem.isToday ? 1 : 0)
                    visible: cellItem.valid
                    text: cellItem.day
                    color: cellItem.isToday ? todayTile.autoTextColor : (cellItem.isChristmasDay ? "#ffffff" : (cellItem.isChristmasEve ? "#fcd34d" : (cellItem.past ? theme.textDim : theme.textSub)))
                    font.family: theme.fontFamily
                    font.pixelSize: cellItem.isToday ? 11 : 12
                    font.weight: (cellItem.isToday || cellItem.isChristmasDay || cellItem.isChristmasEve) ? Font.Bold : Font.Medium
                }
                Rectangle {
                    visible: cellItem.count > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: 0
                    y: parent.height / 2 + cellItem.d / 2 - 5
                    width: 4; height: 4; radius: 2
                    color: cellItem.isToday ? todayTile.autoTextColor : (root.isRetro && theme.isLight ? "#4c70a1" : "#cbd5e1")
                }
            }
        }
    }
}
