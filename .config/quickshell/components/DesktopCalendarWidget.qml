import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 165
    implicitHeight: 165
    width: implicitWidth
    height: implicitHeight

    radius: 20
    // Glass (Obsidian) | Dynamic (Wallpaper Color) | Retro (Mac OS X iCal Paper)
    color: widgetTheme === "dynamic"
        ? Qt.rgba(Math.min(1, theme.blue.r * 0.50 + 0.10), Math.min(1, theme.blue.g * 0.50 + 0.10), Math.min(1, theme.blue.b * 0.50 + 0.10), 0.58)
        : (widgetTheme === "retro" ? (isLight ? "#cfd8e4" : "#1a2636") : (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass))
    border.color: widgetTheme === "dynamic"
        ? Qt.rgba(theme.blueLight.r, theme.blueLight.g, theme.blueLight.b, 0.50)
        : (widgetTheme === "retro" ? (isLight ? "#94a3b8" : "#64748b") : (isLight ? Qt.rgba(1, 1, 1, 0.72) : theme.borderSubtle))
    border.width: widgetTheme === "retro" ? 1.5 : 1
    clip: true

    SystemClock {
        id: sysClock
        precision: SystemClock.Minutes
    }

    property date now: sysClock.date
    readonly property int currentYear: now.getFullYear()
    readonly property int currentMonth: now.getMonth()
    readonly property int currentDay: now.getDate()
    readonly property int currentDow: now.getDay()
    readonly property bool isDecember: currentMonth === 11

    // Global theme ("dynamic" | "retro") + color mode ("dark" | "light") + click-to-toggle view (0 = Month, 1 = Day)
    property string widgetTheme: "dynamic"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
    property int calViewMode: 0
    readonly property var viewNames: ["Month", "Day"]
    readonly property string viewCachePath: Quickshell.env("HOME") + "/.cache/quickshell-calendar-view"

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

    Process {
        id: loadViewProc
        command: ["cat", root.viewCachePath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let v = parseInt(text.trim(), 10);
                if (!isNaN(v) && (v === 0 || v === 1)) root.calViewMode = v;
            }
        }
    }

    function toggleViewMode() {
        root.calViewMode = root.calViewMode === 0 ? 1 : 0;
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + root.calViewMode + "' > '" + root.viewCachePath + "'"]);
        styleBadgeTimer.restart();
        styleBadge.opacity = 1.0;
    }

    Timer {
        id: styleBadgeTimer
        interval: 1500
        onTriggered: styleBadge.opacity = 0.0
    }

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
    readonly property var shortMonthNames: [
        "Jan", "Feb", "Mar", "Apr", "May", "Jun",
        "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"
    ]
    readonly property var shortDayNames: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    readonly property var fullDayNames: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    readonly property var dayLabels: ["S", "M", "T", "W", "T", "F", "S"]

    // Drag & Click-to-Cycle-Style MouseArea
    MouseArea {
        id: bgMouseArea
        anchors.fill: parent
        z: 10
        hoverEnabled: true
        cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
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
            if (!bgMouseArea.pressed || (mouse.buttons & Qt.LeftButton) === 0) {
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
            root.toggleViewMode();
            if (!loadViewProc.running) loadViewProc.running = true;
        }
    }

    // =========================================================================
    // VIEW 0: Monthly Grid (Glass / Dynamic / Retro iCal Paper)
    // =========================================================================
    Rectangle {
        visible: root.calViewMode === 0
        z: 1
        anchors.fill: parent
        radius: 20
        color: "transparent"

        // Classic Ivory Paper + Glossy Crimson iCal Header (Cleanly Masked to Card Corners)
        Item {
            id: retroMonthBg
            visible: root.widgetTheme === "retro"
            anchors.fill: parent
            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: retroMonthBg.width
                    height: retroMonthBg.height
                    radius: 20
                }
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.isLight ? "#ffffff" : "#151e2a" }
                    GradientStop { position: 1.0; color: root.isLight ? "#edf2f7" : "#0b1018" }
                }
            }

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 36
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.isLight ? "#9ebae0" : "#334357" }
                    GradientStop { position: 0.49; color: root.isLight ? "#6e93c2" : "#222f40" }
                    GradientStop { position: 0.50; color: root.isLight ? "#5b81b3" : "#1a2533" }
                    GradientStop { position: 1.0; color: root.isLight ? "#4c70a1" : "#131c27" }
                }
            }
        }

        Item {
            anchors.fill: parent
            anchors.topMargin: 12
            anchors.bottomMargin: 12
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
                color: root.widgetTheme === "retro" ? "#ffffff" : (root.widgetTheme === "dynamic" ? "#ffffff" : (root.isLight ? "#0f172a" : "#ffffff"))
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
                font.letterSpacing: 0.8
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.currentYear.toString()
                color: root.widgetTheme === "retro" ? Qt.rgba(1, 1, 1, 0.88) : (root.widgetTheme === "dynamic" ? Qt.rgba(1, 1, 1, 0.78) : (root.isLight ? "#0f172a" : "#cbd5e1"))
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
                        color: root.widgetTheme === "retro"
                            ? (root.isLight ? "#475569" : "#94a3b8")
                            : (root.widgetTheme === "dynamic" ? Qt.rgba(1, 1, 1, 0.72) : (root.isLight ? "#475569" : theme.textDim))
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

                    // iOS Liquid Glass: floating accent-glass bubble behind "today"
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(24, Math.min(parent.width, cell.height) - 2) + 8
                        height: width
                        radius: width / 2
                        visible: cell.isToday && root.widgetTheme !== "retro"
                        color: "transparent"
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.30) }
                            GradientStop { position: 0.55; color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.10) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(24, Math.min(parent.width, cell.height) - 2)
                        height: width
                        radius: width / 2
                        visible: cell.isToday && root.widgetTheme !== "retro"
                        border.color: Qt.rgba(1, 1, 1, 0.42)
                        border.width: 1
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.lighter(theme.blue, 1.38) }
                            GradientStop { position: 0.45; color: theme.blue }
                            GradientStop { position: 1.0; color: Qt.darker(theme.blue, 1.32) }
                        }
                        // Specular pool on the bubble crown
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 2
                            height: parent.height * 0.52
                            radius: width / 2
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.55) }
                                GradientStop { position: 0.75; color: Qt.rgba(1, 1, 1, 0.10) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }
                        // Bottom refractive crescent
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 1.5
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width * 0.62
                            height: 2.5
                            radius: 1.25
                            color: Qt.rgba(1, 1, 1, 0.30)
                        }
                    }

                    // Dynamic Today Indicator (Minimalist Blue Tile)
                    CalendarDayTile {
                        id: todayTile
                        anchors.centerIn: parent
                        width: Math.min(24, Math.min(parent.width, cell.height) - 2)
                        height: width
                        visible: cell.isToday && root.widgetTheme === "retro"
                        accentColor: "#4c70a1"
                    }

                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: cell.isToday ? 1 : 0
                        text: cell.dayNumber.toString()
                        color: cell.isToday
                            ? "#ffffff"
                            : (root.isLight ? (cell.isCurrentMonth ? "#0f172a" : "#94a3b8") : (cell.isCurrentMonth ? "#f8fafc" : "#64748b"))
                        opacity: cell.isToday ? 1.0 : (cell.isCurrentMonth ? 0.95 : 0.45)
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: cell.isToday ? Font.Bold : (cell.isCurrentMonth ? Font.Medium : Font.Normal)
                    }
                }
            }
        }
        }
    }

    // =========================================================================
    // VIEW 1 (Dynamic): macOS Sonoma Day Card (Wed Aug / 21)
    // =========================================================================
    Item {
        visible: root.calViewMode === 1 && root.widgetTheme !== "retro"
        z: 1
        anchors.fill: parent
        anchors.margins: 16

        Column {
            anchors.centerIn: parent
            spacing: Math.max(2, Math.round(root.height * 0.02))

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6

                Text {
                    text: root.shortDayNames[root.currentDow]
                    color: theme.blueLight != "" ? theme.blueLight : theme.blue
                    font.family: theme.fontFamily
                    font.pixelSize: Math.max(16, Math.round(Math.min(root.width, root.height) * 0.12))
                    font.weight: Font.Bold
                }

                Text {
                    text: root.shortMonthNames[root.currentMonth]
                    color: root.isLight ? "#475569" : theme.textMuted
                    font.family: theme.fontFamily
                    font.pixelSize: Math.max(16, Math.round(Math.min(root.width, root.height) * 0.12))
                    font.weight: Font.DemiBold
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: String(root.currentDay)
                color: root.isLight ? "#0f172a" : "#ffffff"
                font.family: theme.fontFamily
                font.pixelSize: Math.max(54, Math.round(Math.min(root.width, root.height) * 0.44))
                font.weight: Font.Bold
                lineHeight: 0.92
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: yearPillTxt.implicitWidth + 16
                height: 20
                radius: 10
                color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.16)
                border.width: 1
                border.color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.35)

                Text {
                    id: yearPillTxt
                    anchors.centerIn: parent
                    text: root.isDecember && root.currentDay === 25 ? "Merry Christmas" : String(root.currentYear)
                    color: theme.blueLight != "" ? theme.blueLight : theme.blue
                    font.family: theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    // =========================================================================
    // VIEW 1 (Retro): Retro Mac OS X Dashboard Flip Calendar (Masked Corners)
    // =========================================================================
    Item {
        id: retroDayRoot
        visible: root.calViewMode === 1 && root.widgetTheme === "retro"
        z: 1
        anchors.fill: parent
        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: retroDayRoot.width
                height: retroDayRoot.height
                radius: 20
            }
        }

        // Glossy Retro Header Bar (iOS 6 Blue)
        Rectangle {
            id: retroHeader
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.max(34, Math.round(root.height * 0.23))
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.isLight ? "#9ebae0" : "#334357" }
                GradientStop { position: 0.5; color: root.isLight ? "#5b81b3" : "#1a2533" }
                GradientStop { position: 1.0; color: root.isLight ? "#4c70a1" : "#131c27" }
            }

            Text {
                anchors.centerIn: parent
                text: root.fullDayNames[root.currentDow]
                color: "#ffffff"
                font.family: theme.fontFamily
                font.pixelSize: Math.max(13, Math.round(Math.min(root.width, root.height) * 0.085))
                font.weight: Font.Bold
            }
        }

        // Classic White Paper (Light) or Dark Slate (Dark) Body
        Rectangle {
            anchors.top: retroHeader.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.isLight ? "#ffffff" : "#151e2a" }
                GradientStop { position: 1.0; color: root.isLight ? "#edf2f7" : "#0b1018" }
            }

            // Subtle flip-clock horizontal crease
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                height: 1
                color: root.isLight ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.08)
            }

            Column {
                anchors.centerIn: parent
                spacing: 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String(root.currentDay)
                    color: root.isLight ? "#0f172a" : "#f8fafc"
                    font.family: theme.fontFamily
                    font.pixelSize: Math.max(58, Math.round(Math.min(root.width, root.height) * 0.45))
                    font.weight: Font.Black
                    lineHeight: 0.9
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.shortMonthNames[root.currentMonth].toUpperCase() + " " + root.currentYear
                    color: root.isLight ? "#0f172a" : "#cbd5e1"
                    font.family: theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    font.letterSpacing: 1.2
                }
            }
        }
    }

    // Brief Style Indicator Pill when cycling styles
    Rectangle {
        id: styleBadge
        z: 20
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 8
        width: styleBadgeTxt.implicitWidth + 14
        height: 20
        radius: 10
        color: "#cc0f172a"
        border.color: Qt.rgba(1, 1, 1, 0.25)
        border.width: 1
        opacity: 0.0
        Behavior on opacity { NumberAnimation { duration: 220 } }

        Text {
            id: styleBadgeTxt
            anchors.centerIn: parent
            text: root.viewNames[root.calViewMode]
            color: "#ffffff"
            font.family: theme.fontFamily
            font.pixelSize: 10
            font.weight: Font.DemiBold
        }
    }
}
