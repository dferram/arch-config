import QtQuick
import "../theme"
import "ReminderUtils.js" as ReminderUtils

// Upcoming calendar reminders (from hypr-reminders) for the lock screen.
Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }
    property date now: new Date()
    property var reminders: []
    property color accent: theme.blue
    property bool active: false
    property int maxItems: 3
    property bool expanded: false     // widget-stack mode: always visible, no 2h window
    property bool isRetro: false
    property bool isLight: false
    radius: root.isRetro ? 12 : 16
    color: root.isRetro ? "transparent" : (root.isLight ? Qt.rgba(0.90, 0.94, 1.0, 0.42) : Qt.rgba(0.05, 0.06, 0.10, 0.55))
    border.width: root.isRetro ? 0 : 1
    border.color: theme.border
    clip: true
    implicitHeight: 56 + Math.max(1, upcoming.length) * 42
    visible: expanded || upcoming.length > 0

    PopupThemeBackdrop {
        isRetro: root.isRetro
        isLight: theme.isLight
        cardRadius: root.radius
        retroHeaderHeight: 40
    }

    // Liquid Glass body — crown sheen + specular top hairline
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

    readonly property var upcoming: {
        // Only surface what is imminent: due within the next 2 hours (1 min grace for "Now")
        const from = now.getTime() - 60000;
        const to = now.getTime() + 120 * 60000;
        const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        const tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
        const list = [];
        for (let i = 0; i < reminders.length; i++) {
            const r = reminders[i];
            if (!r || r.done || !r.date) continue;
            const cands = [today, tomorrow];
            for (let c = 0; c < cands.length; c++) {
                if (!ReminderUtils.occursOnDate(r, cands[c])) continue;
                const cStr = cands[c].getFullYear() + "-" + String(cands[c].getMonth() + 1).padStart(2, '0') + "-" + String(cands[c].getDate()).padStart(2, '0');
                const dt = ReminderUtils.toDate(r, cStr);
                if (dt.getTime() >= from && dt.getTime() <= to) {
                    list.push({
                        title: r.title || "",
                        category: r.category || "",
                        notes: r.notes || "",
                        logo: r.logo || "",
                        dt: dt
                    });
                }
            }
        }
        // Expanded (widget stack): nothing imminent → show the next events up ahead
        if (expanded && list.length === 0) {
            for (let d = 0; d < 31 && list.length < maxItems; d++) {
                const day = new Date(now.getFullYear(), now.getMonth(), now.getDate() + d);
                for (let i = 0; i < reminders.length; i++) {
                    const r = reminders[i];
                    if (!r || r.done || !r.date) continue;
                    if (!ReminderUtils.occursOnDate(r, day)) continue;
                    const cStr = day.getFullYear() + "-" + String(day.getMonth() + 1).padStart(2, '0') + "-" + String(day.getDate()).padStart(2, '0');
                    const dt = ReminderUtils.toDate(r, cStr);
                    if (dt.getTime() >= from) {
                        list.push({
                            title: r.title || "",
                            category: r.category || "",
                            notes: r.notes || "",
                            logo: r.logo || "",
                            dt: dt
                        });
                    }
                }
            }
        }
        list.sort((a, b) => a.dt - b.dt);
        return list.slice(0, maxItems);
    }
    function relative(dt) {
        const mins = Math.round((dt - now) / 60000);
        if (mins < 1) return "Now";
        if (mins < 60) return "in " + mins + " min";
        const sameDay = dt.toDateString() === now.toDateString();
        if (sameDay) return "in " + Math.floor(mins / 60) + "h " + (mins % 60) + "m";
        const tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
        if (dt.toDateString() === tomorrow.toDateString()) return "Tomorrow " + Qt.formatDateTime(dt, "h:mm AP");
        return Qt.locale("en_US").toString(dt, "ddd d") + " " + Qt.formatDateTime(dt, "h:mm AP");
    }

    Text {
        id: head
        x: 18; y: root.isRetro ? 11 : 16
        anchors.horizontalCenter: root.isRetro ? parent.horizontalCenter : undefined
        text: root.expanded ? "Upcoming" : "Coming up soon"
        color: root.isRetro ? "#ffffff" : theme.text
        font.family: theme.fontFamily
        font.pixelSize: 15
        font.weight: root.isRetro ? Font.Bold : Font.DemiBold
    }
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.verticalCenter: head.verticalCenter
        text: "Heads up"
        color: root.isRetro ? Qt.rgba(1, 1, 1, 0.85) : theme.textDim
        font.family: theme.fontFamily
        font.pixelSize: 11
    }

    Text {
        visible: root.expanded && root.upcoming.length === 0
        x: 18; y: root.isRetro ? 52 : 54
        width: parent.width - 36
        text: "Nothing scheduled"
        color: theme.textMuted
        font.family: theme.fontFamily
        font.pixelSize: 12
        horizontalAlignment: Text.AlignHCenter
    }

    Column {
        x: 18; y: root.isRetro ? 46 : 48
        width: parent.width - 36
        spacing: 6
        Repeater {
            model: root.upcoming
            delegate: Rectangle {
                id: row
                width: parent.width
                height: 36
                radius: 10
                readonly property bool soon: (modelData.dt - root.now) < 3600000
                readonly property color catColor: Qt.color(ReminderUtils.categoryColor(modelData.category, modelData.title))
                color: Qt.rgba(catColor.r, catColor.g, catColor.b, 0.08)
                border.width: 1
                border.color: Qt.rgba(catColor.r, catColor.g, catColor.b, 0.24)

                Rectangle {
                    id: bar
                    x: 8; anchors.verticalCenter: parent.verticalCenter
                    width: 3; height: 18; radius: 1.5
                    color: row.catColor
                }
                Rectangle {
                    id: iconBadge
                    anchors.left: bar.right; anchors.leftMargin: 9
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22; height: 22; radius: 6
                    color: Qt.rgba(row.catColor.r, row.catColor.g, row.catColor.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(row.catColor.r, row.catColor.g, row.catColor.b, 0.28)
                    ReminderCategoryIcon {
                        anchors.centerIn: parent
                        boxSize: 13
                        category: modelData.category
                        title: modelData.title
                        notes: modelData.notes
                        logo: modelData.logo
                    }
                }
                Text {
                    anchors.left: iconBadge.right; anchors.leftMargin: 9
                    anchors.right: whenText.left; anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.title
                    elide: Text.ElideRight
                    color: theme.text
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
                Text {
                    id: whenText
                    anchors.right: parent.right; anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.relative(modelData.dt)
                    color: row.soon ? theme.text : theme.textMuted
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: row.soon ? Font.DemiBold : Font.Medium
                }
            }
        }
    }
}
