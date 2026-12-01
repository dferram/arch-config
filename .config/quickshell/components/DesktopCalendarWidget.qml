import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

Rectangle {
    id: root
    Theme { id: theme }

    implicitWidth: 165
    implicitHeight: 165
    width: implicitWidth
    height: implicitHeight

    radius: 20
    // Apple Sonoma Translucent Obsidian Glass
    color: theme.widgetGlass
    border.color: theme.borderSubtle
    border.width: 1
    clip: true

    SystemClock {
        id: sysClock
        precision: SystemClock.Minutes
    }

    property date now: sysClock.date
    readonly property int currentYear: now.getFullYear()
    readonly property int currentMonth: now.getMonth()
    readonly property int currentDay: now.getDate()
    readonly property bool isDecember: currentMonth === 11

    // Days in current month
    readonly property int daysInMonth: new Date(currentYear, currentMonth + 1, 0).getDate()
    // Days in previous month
    readonly property int daysInPrevMonth: new Date(currentYear, currentMonth, 0).getDate()
    // First day of week for current month (0 = Sunday)
    readonly property int startDayOfWeek: new Date(currentYear, currentMonth, 1).getDay()
    // Number of visual rows needed (5 or 6)
    readonly property int numRows: Math.ceil((startDayOfWeek + daysInMonth) / 7)

    // Apple English Month Names
    readonly property var monthNames: [
        "JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE",
        "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"
    ]
    readonly property var dayLabels: ["S", "M", "T", "W", "T", "F", "S"]

    // Subtle December snowfall behind calendar grid
    Canvas {
        id: calSnowCanvas
        anchors.fill: parent
        visible: root.isDecember
        z: 0
        property var flakes: []

        function initFlakes() {
            let arr = [];
            for (let i = 0; i < 16; i++) {
                arr.push({
                    x: Math.random() * Math.max(1, width),
                    y: Math.random() * Math.max(1, height),
                    r: 0.7 + Math.random() * 1.3,
                    vy: 0.20 + Math.random() * 0.30,
                    vx: (Math.random() - 0.5) * 0.16,
                    alpha: 0.14 + Math.random() * 0.24
                });
            }
            flakes = arr;
        }

        onWidthChanged: if (flakes.length === 0 && width > 0) initFlakes()
        onHeightChanged: if (flakes.length === 0 && height > 0) initFlakes()

        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            for (let i = 0; i < flakes.length; i++) {
                let f = flakes[i];
                ctx.beginPath();
                ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
                ctx.fillStyle = "rgba(235, 245, 255, " + f.alpha + ")";
                ctx.fill();
            }
        }

        Timer {
            interval: 50
            repeat: true
            running: root.isDecember && calSnowCanvas.visible
            onTriggered: {
                if (calSnowCanvas.flakes.length === 0) calSnowCanvas.initFlakes();
                let list = calSnowCanvas.flakes;
                for (let i = 0; i < list.length; i++) {
                    let f = list[i];
                    f.y += f.vy;
                    f.x += f.vx;
                    if (f.y > calSnowCanvas.height + 4) {
                        f.y = -4;
                        f.x = Math.random() * calSnowCanvas.width;
                    }
                    if (f.x < -4) f.x = calSnowCanvas.width + 4;
                    if (f.x > calSnowCanvas.width + 4) f.x = -4;
                }
                calSnowCanvas.requestPaint();
            }
        }
    }

    Item {
        z: 1
        anchors.fill: parent
        anchors.topMargin: 14
        anchors.bottomMargin: 14
        anchors.leftMargin: 14
        anchors.rightMargin: 14

        // 1. Calendar Header (Dynamic Interface Accent Month Name + Year)
        Item {
            id: headerRow
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 22

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.monthNames[root.currentMonth]
                color: theme.blueLight != "" ? theme.blueLight : theme.blue
                font.family: theme.fontFamily
                font.pixelSize: 14
                font.weight: Font.Bold
                font.letterSpacing: 0.8
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.currentYear.toString()
                color: theme.textDim
                font.family: theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }

        // 2. Day of Week Headers (S M T W T F S)
        Grid {
            id: dayHeadersGrid
            anchors.top: headerRow.bottom
            anchors.topMargin: 6
            anchors.left: parent.left
            anchors.right: parent.right
            columns: 7
            height: 18

            Repeater {
                model: root.dayLabels
                delegate: Item {
                    width: dayHeadersGrid.width / 7
                    height: 18

                    Text {
                        anchors.centerIn: parent
                        text: modelData
                        color: theme.textDim
                        font.family: theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }
                }
            }
        }

        // 3. 7x5 or 7x6 Calendar Grid (Dynamically fills entire remaining space)
        Grid {
            id: daysGrid
            anchors.top: dayHeadersGrid.bottom
            anchors.topMargin: 4
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            columns: 7
            rowSpacing: 2
            columnSpacing: 0

            readonly property real rowHeight: Math.max(18, (height - (root.numRows - 1) * rowSpacing) / root.numRows)

            Repeater {
                model: root.numRows * 7
                delegate: Item {
                    id: cell
                    required property int index
                    width: daysGrid.width / 7
                    height: daysGrid.rowHeight

                    // Calculate day number and whether it belongs to current month
                    property int dayNumber: {
                        let d = index - root.startDayOfWeek + 1;
                        if (d <= 0) {
                            return root.daysInPrevMonth + d;
                        } else if (d > root.daysInMonth) {
                            return d - root.daysInMonth;
                        }
                        return d;
                    }
                    property bool isCurrentMonth: (index >= root.startDayOfWeek) && (index < root.startDayOfWeek + root.daysInMonth)
                    property bool isToday: isCurrentMonth && (dayNumber === root.currentDay)
                    property bool isChristmasEve: root.isDecember && isCurrentMonth && (dayNumber === 24)
                    property bool isChristmasDay: root.isDecember && isCurrentMonth && (dayNumber === 25)

                    // Highlight 24 (subtle gold) & 25 (festive red/gold badge + star) in December
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(22, Math.min(parent.width, cell.height) - 2)
                        height: width
                        radius: 6
                        visible: !cell.isToday && (cell.isChristmasEve || cell.isChristmasDay)
                        gradient: cell.isChristmasDay ? dec25Grad : null
                        color: cell.isChristmasDay ? "transparent" : Qt.rgba(245/255, 158/255, 11/255, 0.14)
                        border.width: 1
                        border.color: cell.isChristmasDay ? "#fbbf24" : Qt.rgba(245/255, 158/255, 11/255, 0.65)

                        Gradient {
                            id: dec25Grad
                            GradientStop { position: 0.0; color: Qt.rgba(239/255, 68/255, 68/255, 0.72) }
                            GradientStop { position: 1.0; color: Qt.rgba(153/255, 27/255, 27/255, 0.85) }
                        }
                    }

                    // Mini gold 4-point star on Dec 25
                    Canvas {
                        visible: cell.isChristmasDay
                        width: 8
                        height: 8
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 0
                        anchors.rightMargin: 1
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

                    // Dynamic Today Indicator (Monochrome Flip-Calendar Tile)
                    CalendarDayTile {
                        id: todayTile
                        anchors.centerIn: parent
                        width: Math.min(24, Math.min(parent.width, cell.height) - 2)
                        height: width
                        visible: cell.isToday
                        accentColor: theme.blue
                    }

                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: cell.isToday ? 1 : 0
                        text: cell.dayNumber.toString()
                        color: cell.isToday ? todayTile.autoTextColor : (cell.isChristmasDay ? "#ffffff" : (cell.isChristmasEve ? "#fcd34d" : (cell.isCurrentMonth ? theme.text : theme.textDim)))
                        opacity: cell.isToday ? 1.0 : (cell.isCurrentMonth ? 0.95 : 0.30)
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: (cell.isToday || cell.isChristmasDay || cell.isChristmasEve) ? Font.Bold : (cell.isCurrentMonth ? Font.Medium : Font.Normal)
                    }
                }
            }
        }
    }
}
