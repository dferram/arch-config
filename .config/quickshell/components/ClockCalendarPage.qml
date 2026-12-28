import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "../theme"

// Calendar page of the clock popup (index 1): month grid, agenda and the event form.
Column {
    id: page
    required property var clock    // ClockWidget root
    required property var theme
    // ClockWidget fills these when an event is added or edited
    property alias form: addFormRect
    property alias titleField: titleInput
    property alias timeField: timeInput
    spacing: 12

    // 1. Clock Header Display (Clean iOS 6 Grouped Card in Retro)
    Rectangle {
        width: parent.width
        height: (clock.parentWindow && clock.parentWindow.isRetro) ? 62 : clockHdrCol.implicitHeight
        radius: (clock.parentWindow && clock.parentWindow.isRetro) ? 10 : 0
        color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#ffffff" : "#151e2b") : "transparent"
        border.width: (clock.parentWindow && clock.parentWindow.isRetro) ? 1 : 0
        border.color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#b9c2ce" : "#243244") : "transparent"

        Column {
            id: clockHdrCol
            anchors.centerIn: parent
            width: parent.width
            spacing: 2

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4

                Text {
                    text: clock.timeStr
                    color: theme.text
                    font.family: theme.fontFamily
                    font.pixelSize: 28
                    font.weight: Font.Bold
                }

                Text {
                    text: ":" + clock.secondsStr
                    color: theme.frost
                    font.family: theme.fontFamily
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                    anchors.baseline: parent.children[0].baseline
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: clock.dateFullStr
                color: theme.textSub
                font.family: theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }
    }

    // Divider
    Rectangle {
        width: parent.width
        height: 1
        color: theme.borderSubtle
    }

    // 2. Calendar Month & Grid Container
    Rectangle {
        width: parent.width
        implicitHeight: calCol.implicitHeight + 18
        color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#ffffff" : "#151e2b") : theme.surface
        radius: (clock.parentWindow && clock.parentWindow.isRetro) ? 10 : theme.radiusSmall
        border.color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#b9c2ce" : "#243244") : theme.borderSubtle
        border.width: 1

        Column {
            id: calCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 8

            // Month Navigation Header (Cleanly anchored Left & Right)
            Item {
                width: parent.width
                height: 26

                // Left: Month and Year Title
                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Text {
                        text: clock.monthNames[clock.navMonth]
                        color: theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 15
                        font.weight: Font.Bold
                    }

                    Text {
                        text: clock.navYear
                        color: theme.textMuted
                        font.family: theme.fontFamily
                        font.pixelSize: 15
                        font.weight: Font.Normal
                    }
                }

                // Right: Header Navigation Controls (Today + Prev + Next)
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    // "Today" button
                    Rectangle {
                        width: 48
                        height: 24
                        radius: 12
                        property bool isCurMonth: clock.navYear === clock.now.getFullYear() && clock.navMonth === clock.now.getMonth()
                        color: todayMa.containsMouse ? theme.surfaceHover : (isCurMonth ? theme.surface : Qt.rgba(255, 255, 255, 0.12))
                        border.color: todayMa.containsMouse ? theme.borderGlow : ((clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#94a3b8" : "#475569") : theme.borderSubtle)
                        border.width: 1

                        Rectangle {
                            visible: (clock.parentWindow && clock.parentWindow.isRetro) ? true : false
                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                            anchors.margins: 1.5
                            height: parent.height * 0.44
                            radius: height / 2
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, theme.isLight ? 0.55 : 0.28) }
                                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.03) }
                            }
                        }

                        scale: todayMa.pressed ? 0.94 : (todayMa.containsMouse ? 1.04 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: "Today"
                            color: parent.isCurMonth ? theme.textSub : theme.frost
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: todayMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clock.goToToday()
                        }
                    }

                    // Previous Month Button
                    Rectangle {
                        width: 24
                        height: 24
                        radius: 12
                        color: prevMa.containsMouse ? theme.surfaceHover : "transparent"
                        border.color: prevMa.containsMouse ? theme.border : "transparent"
                        border.width: 1

                        scale: prevMa.pressed ? 0.88 : (prevMa.containsMouse ? 1.10 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: "‹"
                            color: prevMa.containsMouse ? theme.text : theme.textSub
                            font.family: theme.fontFamily
                            font.pixelSize: 16
                            font.bold: true
                        }

                        MouseArea {
                            id: prevMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clock.prevMonth()
                        }
                    }

                    // Next Month Button
                    Rectangle {
                        width: 24
                        height: 24
                        radius: 12
                        color: nextMa.containsMouse ? theme.surfaceHover : "transparent"
                        border.color: nextMa.containsMouse ? theme.border : "transparent"
                        border.width: 1

                        scale: nextMa.pressed ? 0.88 : (nextMa.containsMouse ? 1.10 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: "›"
                            color: nextMa.containsMouse ? theme.text : theme.textSub
                            font.family: theme.fontFamily
                            font.pixelSize: 16
                            font.bold: true
                        }

                        MouseArea {
                            id: nextMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clock.nextMonth()
                        }
                    }
                }
            }

            // Day of week headers (7 equal columns)
            Row {
                width: parent.width
                spacing: 0
                Repeater {
                    model: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
                    Item {
                        width: calCol.width / 7
                        height: 20
                        Text {
                            anchors.centerIn: parent
                            text: modelData
                            color: (index >= 5) ? theme.textDim : theme.textMuted
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }

            // 42-day Grid (6 full weeks, centered, dynamic width)
            Grid {
                id: daysGrid
                width: parent.width
                columns: 7
                rowSpacing: 4

                property int curYear: clock.now.getFullYear()
                property int curMonth: clock.now.getMonth()
                property int curDay: clock.now.getDate()

                property int firstDayIndex: (new Date(clock.navYear, clock.navMonth, 1).getDay() + 6) % 7
                property int daysInNavMonth: new Date(clock.navYear, clock.navMonth + 1, 0).getDate()
                property int daysInPrevMonth: new Date(clock.navYear, clock.navMonth, 0).getDate()

                Repeater {
                    model: 42
                    Item {
                        id: dayCell
                        width: daysGrid.width / 7
                        height: 30

                        // Compute cell date information
                        property int offset: index - daysGrid.firstDayIndex
                        property bool isPrevMonth: offset < 0
                        property bool isNextMonth: offset >= daysGrid.daysInNavMonth
                        property bool isCurrentMonth: !isPrevMonth && !isNextMonth

                        property int dayNum: {
                            if (isPrevMonth) {
                                return daysGrid.daysInPrevMonth + offset + 1;
                            } else if (isNextMonth) {
                                return offset - daysGrid.daysInNavMonth + 1;
                            } else {
                                return offset + 1;
                            }
                        }

                        property string dateStr: {
                            let y = clock.navYear;
                            let m = clock.navMonth + 1;
                            if (isPrevMonth) {
                                m -= 1;
                                if (m < 1) { m = 12; y -= 1; }
                            } else if (isNextMonth) {
                                m += 1;
                                if (m > 12) { m = 1; y += 1; }
                            }
                            let mm = String(m).padStart(2, '0');
                            let dd = String(dayNum).padStart(2, '0');
                            return y + "-" + mm + "-" + dd;
                        }

                        property bool isToday: isCurrentMonth && (dayNum === daysGrid.curDay) && (clock.navMonth === daysGrid.curMonth) && (clock.navYear === daysGrid.curYear)
                        property bool isDecember: clock.navMonth === 11
                        property bool isChristmasEve: isDecember && isCurrentMonth && (dayNum === 24)
                        property bool isChristmasDay: isDecember && isCurrentMonth && (dayNum === 25)
                        property bool isSelected: dateStr === clock.selectedDateStr
                        property var dayCats: clock.getDayCategories(dateStr)
                        property var mexicanHoliday: clock.getMexicanHoliday(dateStr)

                        Item {
                            id: cellBox
                            anchors.centerIn: parent
                            width: 28
                            height: 28

                            Rectangle {
                                anchors.fill: parent
                                radius: 7
                                visible: !dayCell.isSelected
                                color: {
                                    if (dayCell.isChristmasDay) return "transparent";
                                    if (dayCellMa.containsMouse) return theme.surfaceHover;
                                    if (dayCell.isChristmasEve) return Qt.rgba(245/255, 158/255, 11/255, 0.15);
                                    if (dayCell.mexicanHoliday && dayCell.isCurrentMonth) return Qt.rgba(245/255, 158/255, 11/255, 0.15);
                                    if (dayCell.isToday) return Qt.rgba(76/255, 112/255, 161/255, 0.16);
                                    return "transparent";
                                }
                                border.color: dayCell.isChristmasDay
                                    ? "#fbbf24"
                                    : (dayCell.isChristmasEve
                                        ? Qt.rgba(245/255, 158/255, 11/255, 0.65)
                                        : (dayCell.mexicanHoliday && dayCell.isCurrentMonth
                                            ? Qt.rgba(245/255, 158/255, 11/255, 0.50)
                                            : (dayCell.isToday ? "#4c70a1" : "transparent")))
                                border.width: 1

                                Gradient {
                                    id: clockDec25Grad
                                    GradientStop { position: 0.0;  color: Qt.rgba(244/255, 114/255, 102/255, 0.85) }
                                    GradientStop { position: 0.49; color: Qt.rgba(230/255, 68/255, 58/255, 0.85) }
                                    GradientStop { position: 0.50; color: Qt.rgba(200/255, 50/255, 40/255, 0.88) }
                                    GradientStop { position: 1.0;  color: Qt.rgba(143/255, 30/255, 24/255, 0.92) }
                                }

                                // Gradient in its own item: clearing a gradient on a translucent Rectangle leaves a hole after a live theme switch
                                Rectangle {
                                    visible: dayCell.isChristmasDay
                                    anchors.fill: parent
                                    radius: parent.radius
                                    gradient: clockDec25Grad
                                    border.width: parent.border.width
                                    border.color: parent.border.color
                                }

                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            // Mini gold 4-point star on Dec 25
                            Canvas {
                                visible: dayCell.isChristmasDay && !dayCell.isSelected
                                width: 8
                                height: 8
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: -1
                                anchors.rightMargin: -1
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
                                id: selectedTile
                                anchors.fill: parent
                                visible: dayCell.isSelected
                                accentColor: (clock.parentWindow && clock.parentWindow.isRetro) ? "#4c70a1" : theme.blue
                            }

                            Text {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: dayCell.isSelected ? (dayCell.dayCats.length > 0 ? -0.5 : 1) : 0
                                text: dayCell.dayNum
                                color: {
                                    if (!dayCell.isCurrentMonth) return theme.textMuted;
                                    if (dayCell.isSelected) return "#ffffff";
                                    if (dayCell.isChristmasDay) return "#ffffff";
                                    if (dayCell.isChristmasEve) return "#fcd34d";
                                    if (dayCell.isToday) return "#4c70a1";
                                    if (dayCell.mexicanHoliday) return "#fbbf24";
                                    return theme.text;
                                }
                                font.family: theme.fontFamily
                                font.pixelSize: dayCell.isSelected ? 11 : 12
                                font.weight: (dayCell.isSelected || dayCell.isToday || dayCell.mexicanHoliday || dayCell.isChristmasDay || dayCell.isChristmasEve) ? Font.Bold : Font.DemiBold
                            }

                            Row {
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 2.5
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 2

                                Repeater {
                                    model: Math.min(dayCell.dayCats.length, 3)
                                    Rectangle {
                                        width: 4
                                        height: 4
                                        radius: 2
                                        color: dayCell.isSelected ? selectedTile.autoTextColor : clock.getCategoryColor(dayCell.dayCats[index])
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: dayCellMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                clock.selectedDateStr = dayCell.dateStr;
                                if (dayCell.isPrevMonth) clock.prevMonth();
                                else if (dayCell.isNextMonth) clock.nextMonth();
                            }
                        }
                    }
                }
            }
        }
    }

    // 2b. Minimalist December Christmas & New Year Countdown
    Rectangle {
        readonly property date nowDate: new Date()
        readonly property bool isDec: nowDate.getMonth() === 11
        readonly property int curDay: nowDate.getDate()
        readonly property int daysToXmas: 25 - curDay
        readonly property int daysToNewYear: 32 - curDay
        visible: isDec
        width: parent.width
        height: 36
        radius: (clock.parentWindow && clock.parentWindow.isRetro) ? 10 : theme.radiusSmall
        color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#ffffff" : "#151e2b") : theme.surface
        border.color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#b9c2ce" : "#243244") : theme.borderSubtle
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 10

            Text {
                text: parent.parent.daysToXmas > 0
                    ? ("Christmas · " + parent.parent.daysToXmas + "d")
                    : (parent.parent.daysToXmas === 0 ? "Merry Christmas" : "Christmas Passed")
                color: theme.text
                font.family: theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                width: 1
                height: 16
                color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#e2e6ec" : "#233042") : theme.borderSubtle
            }

            Item { Layout.fillWidth: true }

            Text {
                text: "New Year · " + parent.parent.daysToNewYear + "d"
                color: theme.textSub
                font.family: theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
        }
    }

    // 3. Day Detail Card Container (iOS 6 Grouped White/Dark Card in Retro)
    Rectangle {
        width: parent.width
        implicitHeight: dayDetailCol.implicitHeight + 20
        color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#ffffff" : "#151e2b") : theme.surface
        radius: (clock.parentWindow && clock.parentWindow.isRetro) ? 10 : theme.radiusSmall
        border.color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#b9c2ce" : "#243244") : theme.borderSubtle
        border.width: 1

        Column {
            id: dayDetailCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 10

            // Day Detail Header (Cleanly anchored Left & Right)
            Item {
                width: parent.width
                height: 28

                Column {
                    anchors.left: parent.left
                    anchors.right: addBtnRect.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        width: parent.width
                        text: clock.formatSelectedDateHeading(clock.selectedDateStr)
                        color: theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: clock.daySummaryText()
                        color: theme.textMuted
                        font.family: theme.fontFamily
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }

                // Add / Close Button (Glossy iOS 6 Blue in Retro)
                Rectangle {
                    id: addBtnRect
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: addBtnRow.implicitWidth + 18
                    height: 24
                    radius: (clock.parentWindow && clock.parentWindow.isRetro) ? 6 : 12
                    color: clock.showAddForm
                        ? (addBtnMa.containsMouse ? Qt.rgba(255, 69, 58, 0.25) : Qt.rgba(255, 69, 58, 0.15))
                        : ((clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#4c70a1" : "#3f6599") : (addBtnMa.containsMouse ? Qt.rgba(255, 255, 255, 0.2) : Qt.rgba(255, 255, 255, 0.1)))
                    border.color: clock.showAddForm
                        ? theme.red
                        : ((clock.parentWindow && clock.parentWindow.isRetro) ? "#32527e" : (addBtnMa.containsMouse ? theme.borderGlow : theme.borderSubtle))
                    border.width: 1

                    // iOS 6 glossy blue (Retro Light — matches the blue nav bar)
                    Gradient {
                        id: addBtnGrad
                        GradientStop { position: 0.0; color: "#84a6d1" }
                        GradientStop { position: 0.49; color: "#5b83b6" }
                        GradientStop { position: 0.50; color: "#4870a6" }
                        GradientStop { position: 1.0; color: "#3f6599" }
                    }

                    // iOS 6 blue (Retro Dark — matches RetroMetalButton)
                    Gradient {
                        id: addBtnDarkGrad
                        GradientStop { position: 0.0; color: addBtnMa.containsMouse ? "#9ebae0" : "#84a6d1" }
                        GradientStop { position: 0.49; color: addBtnMa.containsMouse ? "#6e93c2" : "#5b83b6" }
                        GradientStop { position: 0.50; color: addBtnMa.containsMouse ? "#527db0" : "#4870a6" }
                        GradientStop { position: 1.0; color: addBtnMa.containsMouse ? "#4a73a8" : "#3f6599" }
                    }

                    Rectangle {
                        visible: !clock.showAddForm && clock.parentWindow && clock.parentWindow.isRetro
                        anchors.fill: parent
                        radius: parent.radius
                        gradient: theme.isLight ? addBtnGrad : addBtnDarkGrad
                        border.width: parent.border.width
                        border.color: parent.border.color
                    }

                    Row {
                        id: addBtnRow
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: clock.showAddForm ? "✕" : "+"
                            color: clock.showAddForm ? theme.red : ((clock.parentWindow && clock.parentWindow.isRetro) ? "#ffffff" : theme.frost)
                            font.pixelSize: clock.showAddForm ? 10 : 12
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: clock.showAddForm ? "Close" : "New Event"
                            color: clock.showAddForm ? theme.red : ((clock.parentWindow && clock.parentWindow.isRetro) ? "#ffffff" : theme.text)
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: addBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (clock.showAddForm) {
                                clock.resetForm();
                            } else {
                                clock.editingReminderId = "";
                                clock.showAddForm = true;
                                if (titleInput) titleInput.text = "";
                                addFormRect.formPhoto = "";
                                addFormRect.formNotes = "";
                                addFormRect.formRepeat = "none";
                                addFormRect.formLogo = "auto";
                                if (clock.selectedCategory !== "All") {
                                    addFormRect.formCat = clock.selectedCategory;
                                }
                                Qt.callLater(() => titleInput.forceActiveFocus());
                            }
                        }
                    }
                }
            }

            // Category Filter Dropdown
            Column {
                width: parent.width
                spacing: 4

                // Dropdown Button
                Rectangle {
                    id: filterDropBtn
                    width: parent.width
                    height: 30
                    radius: 7
                    color: (clock.parentWindow && clock.parentWindow.isRetro)
                        ? (filterDropMa.containsMouse ? (theme.isLight ? "#eef2f8" : "#1d293a") : (theme.isLight ? "#f1f5f9" : "#1c2738"))
                        : (filterDropMa.containsMouse ? theme.surfaceHover : theme.surface)
                    border.color: clock.filterDropdownOpen ? theme.frost : ((clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#cbd5e1" : "#2c3b4f") : theme.borderSubtle)
                    border.width: 1

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7

                        Text {
                            text: "󰈲"
                            font.family: "GeistMono Nerd Font Propo"
                            font.pixelSize: 11
                            color: clock.selectedCategory === "All" ? theme.textDim : clock.getCategoryColor(clock.selectedCategory)
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Item {
                            id: filterBtnIconBox
                            visible: clock.selectedCategory !== "All"
                            property var iconMeta: clock.getCategoryIconMeta(clock.selectedCategory, "", "", "")
                            width: iconMeta.width
                            height: iconMeta.height
                            anchors.verticalCenter: parent.verticalCenter

                            Image {
                                visible: filterBtnIconBox.iconMeta.source !== ""
                                anchors.fill: parent
                                source: filterBtnIconBox.iconMeta.source
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }
                            Rectangle {
                                visible: filterBtnIconBox.iconMeta.source === ""
                                anchors.fill: parent
                                radius: width / 2
                                color: clock.getCategoryColor(clock.selectedCategory)
                            }
                        }

                        Text {
                            text: clock.selectedCategory === "All" ? "Filter: All Categories" : ("Filter: " + clock.selectedCategory)
                            color: clock.selectedCategory === "All" ? theme.textSub : theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: clock.selectedCategory === "All" ? Font.Medium : Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    // Right controls: Clear button (if filtered) + Chevron
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            visible: clock.selectedCategory !== "All"
                            width: 16
                            height: 16
                            radius: 8
                            color: clearFMa.containsMouse ? Qt.rgba(255, 255, 255, 0.22) : Qt.rgba(255, 255, 255, 0.08)
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.pixelSize: 7
                                color: theme.textMuted
                            }
                            MouseArea {
                                id: clearFMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: clock.selectedCategory = "All"
                            }
                        }

                        Text {
                            text: clock.filterDropdownOpen ? "▲" : "▼"
                            color: theme.textDim
                            font.pixelSize: 7
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: filterDropMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: clock.filterDropdownOpen = !clock.filterDropdownOpen
                    }
                }

                // Dropdown List Menu
                Rectangle {
                    visible: clock.filterDropdownOpen
                    width: parent.width
                    implicitHeight: Math.min(210, filterListCol.implicitHeight + 10)
                    color: theme.bgDark
                    radius: 7
                    border.color: theme.borderGlow
                    border.width: 1
                    clip: true

                    Flickable {
                        anchors.fill: parent
                        anchors.margins: 4
                        contentHeight: filterListCol.implicitHeight
                        clip: true

                        Column {
                            id: filterListCol
                            width: parent.width
                            spacing: 2

                            Repeater {
                                model: ["All"].concat(clock.availableCategories)
                                Rectangle {
                                    id: filterOptRect
                                    property bool isAct: clock.selectedCategory === modelData
                                    property color catCol: clock.getCategoryColor(modelData)
                                    width: parent.width
                                    height: 25
                                    radius: 4
                                    color: isAct ? Qt.rgba(catCol.r, catCol.g, catCol.b, 0.20) : (fOptMa.containsMouse ? theme.surfaceHover : "transparent")

                                    Row {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 7

                                        Item {
                                            id: filterItemIconBox
                                            property var iconMeta: clock.getCategoryIconMeta(modelData, "", "", "")
                                            width: iconMeta.source !== "" ? iconMeta.width : 7
                                            height: iconMeta.source !== "" ? iconMeta.height : 7
                                            anchors.verticalCenter: parent.verticalCenter

                                            Image {
                                                visible: filterItemIconBox.iconMeta.source !== ""
                                                anchors.fill: parent
                                                source: filterItemIconBox.iconMeta.source
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                            }
                                            Rectangle {
                                                visible: filterItemIconBox.iconMeta.source === ""
                                                anchors.fill: parent
                                                radius: width / 2
                                                color: modelData === "All" ? theme.frost : filterOptRect.catCol
                                            }
                                        }

                                        Text {
                                            text: modelData === "All" ? "All Categories" : modelData
                                            color: filterOptRect.isAct ? (modelData === "All" ? theme.frost : filterOptRect.catCol) : (fOptMa.containsMouse ? theme.text : theme.textSub)
                                            font.family: theme.fontFamily
                                            font.pixelSize: 10
                                            font.weight: filterOptRect.isAct ? Font.Bold : Font.Normal
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    Text {
                                        visible: filterOptRect.isAct
                                        anchors.right: parent.right
                                        anchors.rightMargin: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "✓"
                                        color: modelData === "All" ? theme.frost : filterOptRect.catCol
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        id: fOptMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            clock.selectedCategory = modelData;
                                            clock.filterDropdownOpen = false;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Inline Add / Edit Form (if showAddForm)
            Rectangle {
                id: addFormRect
                visible: clock.showAddForm
                width: parent.width
                implicitHeight: addCol.implicitHeight + 16
                color: theme.bgDark
                radius: theme.radiusSmall
                border.color: titleError ? theme.red : theme.borderGlow
                border.width: 1

                property string formCat: "Colgate-Palmolive"
                property string formNotes: ""
                property string formPhoto: ""
                property string formRepeat: "none"
                property string formLogo: "auto"
                property bool titleError: false
                property bool showTimePicker: false
                property bool formCatDropdownOpen: false
                property string timePickerMode: "hours"

                function getCurH24() {
                    let parts = (timeInput && timeInput.text) ? timeInput.text.split(":") : ["12", "00"];
                    return parseInt(parts[0], 10) || 0;
                }

                function getCurMin() {
                    let parts = (timeInput && timeInput.text) ? timeInput.text.split(":") : ["12", "00"];
                    return parseInt(parts[1], 10) || 0;
                }

                function setTime(h24, min) {
                    h24 = Math.max(0, Math.min(23, h24));
                    min = Math.max(0, Math.min(59, min));
                    let sH = h24 < 10 ? ("0" + h24) : ("" + h24);
                    let sM = min < 10 ? ("0" + min) : ("" + min);
                    if (timeInput) timeInput.text = sH + ":" + sM;
                }

                function doSave() {
                    let t = titleInput.text.trim();
                    if (!t) {
                        addFormRect.titleError = true;
                        titleInput.forceActiveFocus();
                        return;
                    }
                    if (clock.editingReminderId !== "") {
                        clock.editReminder(
                            clock.editingReminderId,
                            t,
                            clock.selectedDateStr,
                            timeInput.text,
                            addFormRect.formCat,
                            addFormRect.formNotes,
                            addFormRect.formPhoto,
                            addFormRect.formRepeat,
                            addFormRect.formCat === "Community" ? addFormRect.formLogo : ""
                        );
                    } else {
                        clock.addReminder(
                            t,
                            clock.selectedDateStr,
                            timeInput.text,
                            addFormRect.formCat,
                            addFormRect.formNotes,
                            addFormRect.formPhoto,
                            addFormRect.formRepeat,
                            addFormRect.formCat === "Community" ? addFormRect.formLogo : ""
                        );
                    }
                }

                Column {
                    id: addCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    spacing: 8

                    // Form Header with Date
                    Row {
                        width: parent.width
                        spacing: 4

                        Text {
                            text: (clock.editingReminderId !== "" ? "Edit Event • " : "Schedule Event • ") + clock.selectedDateStr
                            color: theme.frost
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        Item {
                            Layout.fillWidth: true
                            width: parent.width - 240
                            height: 1
                        }

                        Text {
                            visible: addFormRect.titleError
                            text: "Title is required!"
                            color: theme.red
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }

                    // Title input
                    Rectangle {
                        width: parent.width
                        height: 28
                        radius: 6
                        color: theme.surface
                        border.color: addFormRect.titleError ? theme.red : (titleInput.activeFocus ? theme.frost : theme.border)
                        border.width: 1

                        TextInput {
                            id: titleInput
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            anchors.topMargin: 5
                            anchors.bottomMargin: 5
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            focus: clock.showAddForm
                            clip: true
                            selectByMouse: true

                            onTextChanged: {
                                if (addFormRect.titleError && text.trim().length > 0) {
                                    addFormRect.titleError = false;
                                }
                            }

                            Keys.onReturnPressed: addFormRect.doSave()
                            Keys.onEnterPressed: addFormRect.doSave()
                            Keys.onEscapePressed: {
                                clock.resetForm();
                            }

                            Text {
                                anchors.fill: parent
                                visible: !parent.text
                                text: addFormRect.titleError ? "Title is required! Type here..." : "Event title or task name..."
                                color: addFormRect.titleError ? theme.red : theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            z: -1
                            onClicked: titleInput.forceActiveFocus()
                        }
                    }

                    // Optional Notes input
                    Rectangle {
                        width: parent.width
                        height: 26
                        radius: 6
                        color: theme.surface
                        border.color: notesInput.activeFocus ? theme.frost : theme.borderSubtle
                        border.width: 1

                        TextInput {
                            id: notesInput
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            anchors.topMargin: 5
                            anchors.bottomMargin: 5
                            text: addFormRect.formNotes
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            clip: true
                            selectByMouse: true
                            onTextChanged: addFormRect.formNotes = text

                            Text {
                                anchors.fill: parent
                                visible: !parent.text
                                text: "Optional note, location, or details..."
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                            }
                        }
                    }

                    // Invisible backing state for timeInput to preserve existing API compatibility
                    TextInput {
                        id: timeInput
                        visible: false
                        text: Qt.formatDateTime(new Date(Date.now() + 300000), "hh:mm")
                    }

                    // Time and Category Trigger Buttons
                    Row {
                        width: parent.width
                        spacing: 8

                        // Android Clock Time Trigger Button
                        Rectangle {
                            id: timeBtnRect
                            width: 110
                            height: 32
                            radius: 6
                            color: timeBtnMa.containsMouse ? theme.surfaceHover : theme.surface
                            border.color: addFormRect.showTimePicker ? theme.frost : theme.borderSubtle
                            border.width: 1

                            Row {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: "󱑎"
                                    font.family: "GeistMono Nerd Font Propo"
                                    font.pixelSize: 13
                                    color: addFormRect.showTimePicker ? theme.frost : theme.textSub
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: timeInput.text
                                    color: theme.text
                                    font.family: theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: addFormRect.showTimePicker ? "▲" : "▼"
                                    font.pixelSize: 7
                                    color: theme.textDim
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: timeBtnMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    addFormRect.showTimePicker = !addFormRect.showTimePicker;
                                    if (addFormRect.showTimePicker) addFormRect.formCatDropdownOpen = false;
                                }
                            }
                        }

                        // Category Dropdown Button in Form
                        Rectangle {
                            id: formCatDropBtn
                            width: parent.width - 118
                            height: 32
                            radius: 6
                            color: fCatDropMa.containsMouse ? theme.surfaceHover : theme.surface
                            border.color: addFormRect.formCatDropdownOpen ? theme.frost : theme.borderSubtle
                            border.width: 1

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Item {
                                    id: formCatBtnIconBox
                                    property var iconMeta: clock.getCategoryIconMeta(addFormRect.formCat, titleInput ? titleInput.text : "", addFormRect.formNotes, addFormRect.formLogo)
                                    width: iconMeta.width
                                    height: iconMeta.height
                                    anchors.verticalCenter: parent.verticalCenter

                                    Image {
                                        visible: formCatBtnIconBox.iconMeta.source !== ""
                                        anchors.fill: parent
                                        source: formCatBtnIconBox.iconMeta.source
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                    }
                                    Rectangle {
                                        visible: formCatBtnIconBox.iconMeta.source === ""
                                        anchors.fill: parent
                                        radius: width / 2
                                        color: clock.getCategoryColor(addFormRect.formCat)
                                    }
                                }

                                Text {
                                    width: parent.width - 34
                                    text: addFormRect.formCat
                                    color: theme.text
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: addFormRect.formCatDropdownOpen ? "▲" : "▼"
                                    font.pixelSize: 7
                                    color: theme.textDim
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: fCatDropMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    addFormRect.formCatDropdownOpen = !addFormRect.formCatDropdownOpen;
                                    if (addFormRect.formCatDropdownOpen) addFormRect.showTimePicker = false;
                                }
                            }
                        }
                    }

                    // Android Material Radial Clock Picker Card
                    Rectangle {
                        id: androidClockCard
                        visible: addFormRect.showTimePicker
                        width: parent.width
                        implicitHeight: clockPickerCol.implicitHeight + 16
                        radius: 8
                        color: theme.surface
                        border.color: theme.borderGlow
                        border.width: 1

                        Column {
                            id: clockPickerCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 8
                            spacing: 10

                            // 1. Digital Time Header (Hour chip : Minute chip + AM/PM toggle)
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 8

                                // Hour Digital Chip
                                Rectangle {
                                    width: 52
                                    height: 36
                                    radius: 6
                                    color: addFormRect.timePickerMode === "hours" ? Qt.rgba(theme.frost.r, theme.frost.g, theme.frost.b, 0.22) : theme.bgDark
                                    border.color: addFormRect.timePickerMode === "hours" ? theme.frost : theme.borderSubtle
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: {
                                            let h24 = addFormRect.getCurH24();
                                            let h12 = h24 % 12;
                                            if (h12 === 0) h12 = 12;
                                            return h12 < 10 ? ("0" + h12) : ("" + h12);
                                        }
                                        color: addFormRect.timePickerMode === "hours" ? theme.frost : theme.text
                                        font.family: theme.fontFamily
                                        font.pixelSize: 18
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: addFormRect.timePickerMode = "hours"
                                    }
                                }

                                Text {
                                    text: ":"
                                    color: theme.textSub
                                    font.family: theme.fontFamily
                                    font.pixelSize: 18
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                // Minute Digital Chip
                                Rectangle {
                                    width: 52
                                    height: 36
                                    radius: 6
                                    color: addFormRect.timePickerMode === "minutes" ? Qt.rgba(theme.frost.r, theme.frost.g, theme.frost.b, 0.22) : theme.bgDark
                                    border.color: addFormRect.timePickerMode === "minutes" ? theme.frost : theme.borderSubtle
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: {
                                            let m = addFormRect.getCurMin();
                                            return m < 10 ? ("0" + m) : ("" + m);
                                        }
                                        color: addFormRect.timePickerMode === "minutes" ? theme.frost : theme.text
                                        font.family: theme.fontFamily
                                        font.pixelSize: 18
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: addFormRect.timePickerMode = "minutes"
                                    }
                                }

                                // AM / PM Switcher
                                Column {
                                    spacing: 2
                                    anchors.verticalCenter: parent.verticalCenter

                                    // AM button
                                    Rectangle {
                                        property bool isAM: addFormRect.getCurH24() < 12
                                        width: 32
                                        height: 17
                                        radius: 4
                                        color: isAM ? theme.frost : theme.bgDark
                                        border.color: isAM ? theme.frost : theme.borderSubtle
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "AM"
                                            color: parent.isAM ? "#000000" : theme.textMuted
                                            font.family: theme.fontFamily
                                            font.pixelSize: 8
                                            font.weight: Font.Bold
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                let h = addFormRect.getCurH24();
                                                if (h >= 12) addFormRect.setTime(h - 12, addFormRect.getCurMin());
                                            }
                                        }
                                    }

                                    // PM button
                                    Rectangle {
                                        property bool isPM: addFormRect.getCurH24() >= 12
                                        width: 32
                                        height: 17
                                        radius: 4
                                        color: isPM ? theme.frost : theme.bgDark
                                        border.color: isPM ? theme.frost : theme.borderSubtle
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "PM"
                                            color: parent.isPM ? "#000000" : theme.textMuted
                                            font.family: theme.fontFamily
                                            font.pixelSize: 8
                                            font.weight: Font.Bold
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                let h = addFormRect.getCurH24();
                                                if (h < 12) addFormRect.setTime(h + 12, addFormRect.getCurMin());
                                            }
                                        }
                                    }
                                }
                            }

                            // 2. Android Radial Clock Face
                            Item {
                                width: 180
                                height: 180
                                anchors.horizontalCenter: parent.horizontalCenter

                                // Circular dial background
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 90
                                    color: Qt.rgba(0, 0, 0, 0.45)
                                    border.color: theme.borderSubtle
                                    border.width: 1
                                }

                                // Center pivot pin
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 8
                                    height: 8
                                    radius: 4
                                    color: theme.frost
                                    z: 6
                                }

                                // Rotating Clock Hand Line
                                Rectangle {
                                    id: radialHand
                                    property real angleDeg: {
                                        let curH24 = addFormRect.getCurH24();
                                        let curM = addFormRect.getCurMin();
                                        if (addFormRect.timePickerMode === "hours") {
                                            let h12 = curH24 % 12;
                                            return h12 * 30; // 0..360 deg
                                        } else {
                                            return curM * 6; // 60 min -> 360 deg
                                        }
                                    }
                                    width: 2
                                    height: 60
                                    color: theme.frost
                                    transformOrigin: Item.Bottom
                                    x: 90 - 1
                                    y: 90 - 60
                                    rotation: angleDeg
                                    z: 2

                                    Behavior on rotation {
                                        RotationAnimation { duration: 160; direction: RotationAnimation.Shortest; easing.type: Easing.OutCubic }
                                    }
                                }

                                // Selection Bubble Circle at hand tip
                                Rectangle {
                                    property real angleRad: (radialHand.angleDeg - 90) * Math.PI / 180
                                    width: 26
                                    height: 26
                                    radius: 13
                                    color: theme.frost
                                    x: 90 + 60 * Math.cos(angleRad) - 13
                                    y: 90 + 60 * Math.sin(angleRad) - 13
                                    z: 3

                                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                }

                                // 12 Numbers around the dial
                                Repeater {
                                    model: 12
                                    Item {
                                        id: dialNumItem
                                        property int numVal: {
                                            if (addFormRect.timePickerMode === "hours") {
                                                return index === 0 ? 12 : index;
                                            } else {
                                                return index * 5;
                                            }
                                        }
                                        property string numLabel: {
                                            if (addFormRect.timePickerMode === "hours") {
                                                return "" + numVal;
                                            } else {
                                                return numVal < 10 ? ("0" + numVal) : ("" + numVal);
                                            }
                                        }
                                        property real deg: index * 30
                                        property real rad: (deg - 90) * Math.PI / 180
                                        property real posX: 90 + 60 * Math.cos(rad)
                                        property real posY: 90 + 60 * Math.sin(rad)
                                        property bool isSelected: {
                                            let curH24 = addFormRect.getCurH24();
                                            let curM = addFormRect.getCurMin();
                                            if (addFormRect.timePickerMode === "hours") {
                                                let h12 = curH24 % 12;
                                                if (h12 === 0) h12 = 12;
                                                return h12 === numVal;
                                            } else {
                                                return Math.round(curM / 5) * 5 % 60 === numVal;
                                            }
                                        }

                                        x: posX - 12
                                        y: posY - 12
                                        width: 24
                                        height: 24
                                        z: 5

                                        Text {
                                            anchors.centerIn: parent
                                            text: dialNumItem.numLabel
                                            color: dialNumItem.isSelected ? "#000000" : theme.text
                                            font.family: theme.fontFamily
                                            font.pixelSize: 10
                                            font.weight: dialNumItem.isSelected ? Font.Bold : Font.DemiBold
                                        }
                                    }
                                }

                                // Interactive MouseArea for Clock Dial
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    preventStealing: true
                                    cursorShape: Qt.PointingHandCursor

                                    function updateFromPos(mx, my, isRelease) {
                                        let dx = mx - 90;
                                        let dy = my - 90;
                                        let rad = Math.atan2(dy, dx);
                                        let deg = rad * 180 / Math.PI + 90;
                                        if (deg < 0) deg += 360;

                                        if (addFormRect.timePickerMode === "hours") {
                                            let step = Math.round(deg / 30) % 12;
                                            let h12 = (step === 0 ? 12 : step);
                                            let curH = addFormRect.getCurH24();
                                            let isPM = curH >= 12;
                                            let finalH = isPM ? (h12 === 12 ? 12 : h12 + 12) : (h12 === 12 ? 0 : h12);
                                            addFormRect.setTime(finalH, addFormRect.getCurMin());
                                            if (isRelease) {
                                                addFormRect.timePickerMode = "minutes";
                                            }
                                        } else {
                                            let step5 = Math.round(deg / 30) * 5 % 60;
                                            addFormRect.setTime(addFormRect.getCurH24(), step5);
                                        }
                                    }

                                    onPositionChanged: (mouse) => {
                                        if (pressed) updateFromPos(mouse.x, mouse.y, false);
                                    }
                                    onPressed: (mouse) => {
                                        updateFromPos(mouse.x, mouse.y, false);
                                    }
                                    onReleased: (mouse) => {
                                        updateFromPos(mouse.x, mouse.y, true);
                                    }
                                }
                            }

                            // 3. Preset chips & Quick Action Row
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 5

                                Repeater {
                                    model: [":00", ":15", ":30", ":45"]
                                    Rectangle {
                                        width: 34
                                        height: 22
                                        radius: 11
                                        color: pChipMa.containsMouse ? theme.surfaceHover : theme.bgDark
                                        border.color: theme.borderSubtle
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData
                                            color: theme.textSub
                                            font.family: theme.fontFamily
                                            font.pixelSize: 9
                                            font.weight: Font.DemiBold
                                        }
                                        MouseArea {
                                            id: pChipMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                let m = parseInt(modelData.replace(":", ""), 10) || 0;
                                                addFormRect.setTime(addFormRect.getCurH24(), m);
                                                addFormRect.timePickerMode = "minutes";
                                            }
                                        }
                                    }
                                }

                                // Stepper +15m
                                Rectangle {
                                    width: 40
                                    height: 22
                                    radius: 11
                                    color: step15Ma.containsMouse ? theme.surfaceHover : theme.bgDark
                                    border.color: theme.borderSubtle
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "+15m"
                                        color: theme.frost
                                        font.family: theme.fontFamily
                                        font.pixelSize: 9
                                        font.weight: Font.DemiBold
                                    }
                                    MouseArea {
                                        id: step15Ma
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: clock.adjustTime(15)
                                    }
                                }

                                // Done Button
                                Rectangle {
                                    width: 52
                                    height: 22
                                    radius: 11
                                    color: doneClockMa.containsMouse ? Qt.rgba(theme.frost.r, theme.frost.g, theme.frost.b, 0.35) : Qt.rgba(theme.frost.r, theme.frost.g, theme.frost.b, 0.2)
                                    border.color: theme.frost
                                    border.width: 1

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 3
                                        Text {
                                            text: "✓"
                                            color: theme.frost
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                        Text {
                                            text: "Done"
                                            color: theme.frost
                                            font.family: theme.fontFamily
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }
                                    MouseArea {
                                        id: doneClockMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: addFormRect.showTimePicker = false
                                    }
                                }
                            }
                        }
                    }

                    // Category Dropdown List Menu inside Form
                    Rectangle {
                        id: formCatDropPanel
                        visible: addFormRect.formCatDropdownOpen
                        width: parent.width
                        implicitHeight: Math.min(210, formCatListCol.implicitHeight + 12)
                        radius: 8
                        color: theme.surface
                        border.color: theme.borderGlow
                        border.width: 1
                        clip: true

                        Flickable {
                            anchors.fill: parent
                            anchors.margins: 4
                            contentHeight: formCatListCol.implicitHeight
                            clip: true

                            Column {
                                id: formCatListCol
                                width: parent.width
                                spacing: 2

                                Repeater {
                                    model: clock.availableCategories
                                    Rectangle {
                                        id: fCatItemRect
                                        property bool isSel: addFormRect.formCat === modelData
                                        property color catCol: clock.getCategoryColor(modelData)
                                        width: parent.width
                                        height: 26
                                        radius: 4
                                        color: isSel ? Qt.rgba(catCol.r, catCol.g, catCol.b, 0.22) : (fCatItemMa.containsMouse ? theme.surfaceHover : "transparent")

                                        Row {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 7

                                            Item {
                                                id: formCatItemIconBox
                                                property var iconMeta: clock.getCategoryIconMeta(modelData, "", "", "")
                                                width: iconMeta.source !== "" ? iconMeta.width : 7
                                                height: iconMeta.source !== "" ? iconMeta.height : 7
                                                anchors.verticalCenter: parent.verticalCenter

                                                Image {
                                                    visible: formCatItemIconBox.iconMeta.source !== ""
                                                    anchors.fill: parent
                                                    source: formCatItemIconBox.iconMeta.source
                                                    fillMode: Image.PreserveAspectFit
                                                    smooth: true
                                                }
                                                Rectangle {
                                                    visible: formCatItemIconBox.iconMeta.source === ""
                                                    anchors.fill: parent
                                                    radius: width / 2
                                                    color: fCatItemRect.catCol
                                                }
                                            }

                                            Text {
                                                text: modelData
                                                color: fCatItemRect.isSel ? fCatItemRect.catCol : (fCatItemMa.containsMouse ? theme.text : theme.textSub)
                                                font.family: theme.fontFamily
                                                font.pixelSize: 10
                                                font.weight: fCatItemRect.isSel ? Font.Bold : Font.Normal
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Text {
                                            visible: fCatItemRect.isSel
                                            anchors.right: parent.right
                                            anchors.rightMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "✓"
                                            color: fCatItemRect.catCol
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }

                                        MouseArea {
                                            id: fCatItemMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                addFormRect.formCat = modelData;
                                                addFormRect.formCatDropdownOpen = false;
                                            }
                                        }
                                    }
                                }

                                // Divider before "+ Add Category"
                                Rectangle {
                                    width: parent.width
                                    height: 1
                                    color: theme.borderSubtle
                                }

                                // Inline "+ Add Category" input
                                Row {
                                    width: parent.width
                                    height: 26
                                    spacing: 4

                                    Item { width: 4; height: 1 }

                                    TextInput {
                                        id: newCatFormInput
                                        width: parent.width - 40
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: theme.text
                                        font.family: theme.fontFamily
                                        font.pixelSize: 10
                                        clip: true
                                        selectByMouse: true

                                        function commitFormCat() {
                                            let name = newCatFormInput.text.trim();
                                            if (name) {
                                                clock.addNewCategory(name);
                                                addFormRect.formCat = name;
                                                newCatFormInput.text = "";
                                                addFormRect.formCatDropdownOpen = false;
                                            }
                                        }

                                        Keys.onReturnPressed: commitFormCat()
                                        Keys.onEnterPressed: commitFormCat()

                                        Text {
                                            anchors.fill: parent
                                            visible: !parent.text
                                            text: "+ New Category..."
                                            color: theme.textDim
                                            font.family: theme.fontFamily
                                            font.pixelSize: 10
                                        }
                                    }

                                    Rectangle {
                                        width: 20
                                        height: 20
                                        radius: 10
                                        color: addCatSubmitMa.containsMouse ? theme.surfaceHover : "transparent"
                                        anchors.verticalCenter: parent.verticalCenter

                                        Text {
                                            anchors.centerIn: parent
                                            text: "✔"
                                            color: theme.frost
                                            font.pixelSize: 9
                                        }
                                        MouseArea {
                                            id: addCatSubmitMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: newCatFormInput.commitFormCat()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Community Brand Logo Picker (when Community category is selected)
                    Column {
                        visible: addFormRect.formCat === "Community"
                        width: parent.width
                        spacing: 5

                        Text {
                            text: "Community Logo"
                            color: theme.textMuted
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                        }

                        Flow {
                            width: parent.width
                            spacing: 5

                            Repeater {
                                model: clock.communityLogos
                                Rectangle {
                                    property bool isLogoSel: addFormRect.formLogo === modelData.id
                                    height: 24
                                    width: logoChipRow.implicitWidth + 14
                                    radius: 6
                                    color: isLogoSel ? Qt.rgba(245/255, 158/255, 11/255, 0.22) : (logoChipMa.containsMouse ? theme.surfaceHover : theme.surface)
                                    border.color: isLogoSel ? "#f59e0b" : theme.borderSubtle
                                    border.width: 1

                                    Row {
                                        id: logoChipRow
                                        anchors.centerIn: parent
                                        spacing: 5

                                        Image {
                                            visible: modelData.icon !== ""
                                            width: 12
                                            height: 12
                                            source: modelData.icon
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: modelData.label
                                            color: isLogoSel ? "#fbbf24" : theme.textSub
                                            font.family: theme.fontFamily
                                            font.pixelSize: 9
                                            font.weight: isLogoSel ? Font.Bold : Font.Medium
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: logoChipMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: addFormRect.formLogo = modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // Event Recurrence / Repeat Picker
                    Column {
                        width: parent.width
                        spacing: 5

                        Row {
                            spacing: 5
                            Text {
                                text: "󰑖"
                                font.family: "GeistMono Nerd Font Propo"
                                font.pixelSize: 10
                                color: addFormRect.formRepeat !== "none" ? theme.blueLight : theme.textMuted
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Repeat"
                                color: theme.textMuted
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Flow {
                            width: parent.width
                            spacing: 5

                            Repeater {
                                model: clock.repeatOptions
                                Rectangle {
                                    property bool isRepSel: addFormRect.formRepeat === modelData.id
                                    height: 22
                                    width: repChipTxt.implicitWidth + 14
                                    radius: 6
                                    color: isRepSel ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.24) : (repChipMa.containsMouse ? theme.surfaceHover : theme.surface)
                                    border.color: isRepSel ? theme.blue : theme.borderSubtle
                                    border.width: 1

                                    Text {
                                        id: repChipTxt
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: isRepSel ? theme.blueLight : theme.textSub
                                        font.family: theme.fontFamily
                                        font.pixelSize: 9
                                        font.weight: isRepSel ? Font.Bold : Font.Medium
                                    }

                                    MouseArea {
                                        id: repChipMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: addFormRect.formRepeat = modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // Photo attachment row (Attach / Change / Remove photo)
                    Row {
                        width: parent.width
                        spacing: 8
                        anchors.verticalCenterOffset: 0

                        Rectangle {
                            height: 24
                            width: photoBtnRow.implicitWidth + 16
                            radius: 6
                            color: photoBtnMa.containsMouse ? theme.surfaceHover : theme.surface
                            border.color: addFormRect.formPhoto ? theme.blue : theme.borderSubtle
                            border.width: 1

                            Row {
                                id: photoBtnRow
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    text: "󰄄"
                                    font.family: "GeistMono Nerd Font Propo"
                                    font.pixelSize: 12
                                    color: addFormRect.formPhoto ? theme.blue : theme.textSub
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: addFormRect.formPhoto ? "Change Photo" : "Attach Photo"
                                    font.family: theme.fontFamily
                                    font.pixelSize: 10
                                    color: addFormRect.formPhoto ? theme.blue : theme.textSub
                                    font.weight: Font.Medium
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: photoBtnMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    clock.photoPicker.running = false;
                                    clock.photoPicker.running = true;
                                }
                            }
                        }

                        // Photo Preview & Clear Chip
                        Row {
                            visible: addFormRect.formPhoto !== ""
                            spacing: 6
                            anchors.verticalCenter: parent.verticalCenter

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 4
                                clip: true
                                color: "black"
                                border.color: theme.borderSubtle
                                border.width: 1

                                Image {
                                    anchors.fill: parent
                                    source: addFormRect.formPhoto ? (addFormRect.formPhoto.startsWith("http") || addFormRect.formPhoto.startsWith("file://") ? addFormRect.formPhoto : ("file://" + addFormRect.formPhoto)) : ""
                                    fillMode: Image.PreserveAspectCrop
                                }
                            }

                            Text {
                                text: {
                                    let p = addFormRect.formPhoto || "";
                                    return p.substring(p.lastIndexOf("/") + 1) || "photo";
                                }
                                color: theme.textMuted
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                elide: Text.ElideRight
                                width: Math.min(120, parent.parent.width - 160)
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 9
                                color: removePhotoMa.containsMouse ? theme.red : Qt.rgba(255, 255, 255, 0.08)
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    font.pixelSize: 8
                                    color: removePhotoMa.containsMouse ? "#ffffff" : theme.textMuted
                                }
                                MouseArea {
                                    id: removePhotoMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: addFormRect.formPhoto = ""
                                }
                            }
                        }
                    }

                    // Save and Cancel buttons
                    Row {
                        anchors.right: parent.right
                        spacing: 6

                        Rectangle {
                            width: 60
                            height: 24
                            radius: 6
                            color: cancelMa.containsMouse ? theme.surfaceHover : "transparent"
                            border.color: theme.borderSubtle
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "Cancel"
                                color: theme.textMuted
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                            }

                            MouseArea {
                                id: cancelMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: clock.resetForm()
                            }
                        }

                        Rectangle {
                            width: clock.editingReminderId !== "" ? 84 : 76
                            height: 24
                            radius: 6
                            color: saveMa.containsMouse ? theme.text : theme.frost

                            Text {
                                anchors.centerIn: parent
                                text: clock.editingReminderId !== "" ? "Update" : "Save Event"
                                color: theme.bgDark
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                id: saveMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: addFormRect.doSave()
                            }
                        }
                    }
                }
            }

            // 4. Reminders List for Selected Day
            Column {
                width: parent.width
                spacing: 6

                property var dayItems: clock.remindersForSelectedDate()

                // Formula 1 Grand Prix Thematic Card (Google Calendar style with F1 SVG, Red Color & Speed Animation)
                Rectangle {
                    id: f1EventCard
                    visible: !!clock.selectedF1Event && (clock.selectedCategory === "All" || clock.selectedCategory === "F1")
                    width: parent.width
                    radius: 8
                    implicitHeight: f1Row.implicitHeight + 20
                    color: Qt.rgba(225/255, 6/255, 0/255, 0.16)
                    border.color: Qt.rgba(225/255, 6/255, 0/255, 0.60)
                    border.width: 1
                    clip: true

                    // Continuous Red Neon Racing Breathing Glow Animation
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: "transparent"
                        border.color: "#E10600"
                        border.width: 1.5
                        opacity: 0.70

                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            running: clock.popupVisible && f1EventCard.visible
                            NumberAnimation { from: 0.25; to: 0.95; duration: 1100; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 0.95; to: 0.25; duration: 1100; easing.type: Easing.InOutSine }
                        }
                    }

                    // Formula 1 Left Racing Stripe Bar
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 4
                        color: "#E10600"
                        radius: 2
                    }

                    // Official Round / Race Tag in top-right corner
                    Rectangle {
                        id: roundBadge
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 10
                        z: 2
                        height: 18
                        width: roundTxt.implicitWidth + 10
                        radius: 4
                        color: "#E10600"

                        Text {
                            id: roundTxt
                            anchors.centerIn: parent
                            text: (clock.selectedF1Event && clock.selectedF1Event.round) ? clock.selectedF1Event.round.toUpperCase() : "F1"
                            color: "#ffffff"
                            font.family: theme.fontFamily
                            font.pixelSize: 8
                            font.weight: Font.Bold
                        }
                    }

                    RowLayout {
                        id: f1Row
                        anchors.left: parent.left
                        anchors.right: roundBadge.left
                        anchors.rightMargin: 8
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 10

                        // Official F1 SVG Emblem Container with animated breathing scale
                        Rectangle {
                            Layout.preferredWidth: 42
                            Layout.preferredHeight: 38
                            radius: 8
                            color: Qt.rgba(225/255, 6/255, 0/255, 0.22)
                            border.color: Qt.rgba(225/255, 6/255, 0/255, 0.65)
                            border.width: 1

                            Image {
                                id: f1SvgIcon
                                anchors.centerIn: parent
                                source: Paths.icons + "f1.svg"
                                sourceSize.width: 32
                                sourceSize.height: 22
                                width: 28
                                height: 18
                                smooth: true
                                fillMode: Image.PreserveAspectFit
                            }
                        }

                        // F1 Race Information
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                text: clock.selectedF1Event ? clock.selectedF1Event.raceName : ""
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: text !== ""
                                text: {
                                    let e = clock.selectedF1Event;
                                    if (!e) return "";
                                    let s = e.circuit || "";
                                    if (e.time) {
                                        let d = new Date(clock.selectedDateStr + "T" + e.time);
                                        if (!isNaN(d.getTime())) {
                                            s += (s ? " • " : "") + d.toLocaleTimeString(Qt.locale(), "HH:mm");
                                        }
                                    }
                                    return s;
                                }
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: clock.playF1Sound()
                    }
                }

                // NBA Game Card — same style as the F1 card (navy/orange NBA branding)
                Repeater {
                    model: clock.selectedNbaReminders
                    delegate: Rectangle {
                        id: nbaEventCard
                        property var game: modelData
                        property string tvBadge: {
                            let m = (game.notes || "").match(/\|\s*([A-Z/ ]+)\s*$/);
                            return m ? m[1].trim() : "NBA";
                        }
                        width: parent.width
                        radius: 8
                        implicitHeight: nbaRow.implicitHeight + 20
                        color: Qt.rgba(29/255, 66/255, 138/255, 0.20)
                        border.color: Qt.rgba(29/255, 66/255, 138/255, 0.60)
                        border.width: 1
                        clip: true

                        // Breathing navy glow (mirrors the F1 card animation)
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: "transparent"
                            border.color: "#1d428a"
                            border.width: 1.5
                            opacity: 0.70

                            SequentialAnimation on opacity {
                                loops: Animation.Infinite
                                running: clock.popupVisible && nbaEventCard.visible
                                NumberAnimation { from: 0.25; to: 0.95; duration: 1100; easing.type: Easing.InOutSine }
                                NumberAnimation { from: 0.95; to: 0.25; duration: 1100; easing.type: Easing.InOutSine }
                            }
                        }

                        // NBA red left accent stripe
                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 4
                            color: "#c9082a"
                            radius: 2
                        }

                        // Broadcast / NBA badge top-right
                        Rectangle {
                            id: nbaBadge
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 10
                            z: 2
                            height: 18
                            width: nbaBadgeTxt.implicitWidth + 10
                            radius: 4
                            color: "#c9082a"

                            Text {
                                id: nbaBadgeTxt
                                anchors.centerIn: parent
                                text: nbaEventCard.tvBadge
                                color: "#ffffff"
                                font.family: theme.fontFamily
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }

                        RowLayout {
                            id: nbaRow
                            anchors.left: parent.left
                            anchors.right: nbaBadge.left
                            anchors.rightMargin: 8
                            anchors.top: parent.top
                            anchors.margins: 10
                            spacing: 10

                            // NBA logo container with breathing scale
                            Rectangle {
                                Layout.preferredWidth: 42
                                Layout.preferredHeight: 38
                                radius: 8
                                color: Qt.rgba(29/255, 66/255, 138/255, 0.28)
                                border.color: Qt.rgba(29/255, 66/255, 138/255, 0.65)
                                border.width: 1

                                Image {
                                    anchors.centerIn: parent
                                    source: clock.getCategoryIconMeta("NBA", nbaEventCard.game.title || "", nbaEventCard.game.notes || "", "").source
                                    sourceSize.width: 22
                                    sourceSize.height: 30
                                    width: 16
                                    height: 24
                                    smooth: true
                                    fillMode: Image.PreserveAspectFit
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                Text {
                                    text: nbaEventCard.game.title || ""
                                    color: theme.text
                                    font.family: theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: text !== ""
                                    text: "NBA Regular Season • " + (nbaEventCard.game.time || "")
                                    color: theme.textSub
                                    font.family: theme.fontFamily
                                    font.pixelSize: 10
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clock.playNbaSound()
                        }
                    }
                }

                // Mexican Holiday Festive Card (Google Calendar style with festive thematic SVG)
                Rectangle {
                    visible: !!clock.selectedHoliday
                    width: parent.width
                    radius: 8
                    implicitHeight: holidayRow.implicitHeight + 20
                    color: clock.selectedHoliday ? (clock.selectedHoliday.isOfficial ? Qt.rgba(16/255, 185/255, 129/255, 0.14) : Qt.rgba(245/255, 158/255, 11/255, 0.12)) : "transparent"
                    border.color: clock.selectedHoliday ? (clock.selectedHoliday.isOfficial ? Qt.rgba(16/255, 185/255, 129/255, 0.5) : Qt.rgba(245/255, 158/255, 11/255, 0.45)) : "transparent"
                    border.width: 1
                    clip: true

                    // Google Calendar Left Accent Strip
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 4
                        color: clock.selectedHoliday && clock.selectedHoliday.isOfficial ? "#10b981" : "#fbbf24"
                        radius: 2
                    }

                    RowLayout {
                        id: holidayRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 10

                        // Google Calendar Thematic Holiday Emblem
                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: 10
                            color: Qt.rgba(255, 255, 255, 0.08)
                            border.color: Qt.rgba(255, 255, 255, 0.16)
                            border.width: 1

                            Image {
                                anchors.centerIn: parent
                                source: clock.getHolidayIcon(clock.selectedHoliday)
                                sourceSize.width: 26
                                sourceSize.height: 26
                                width: 26
                                height: 26
                                smooth: true
                                fillMode: Image.PreserveAspectFit
                            }
                        }

                        // Holiday Title & Description
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                text: clock.selectedHoliday ? clock.selectedHoliday.name : ""
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            Text {
                                text: clock.selectedHoliday ? clock.selectedHoliday.desc : ""
                                color: clock.selectedHoliday && clock.selectedHoliday.isOfficial ? Qt.rgba(255, 255, 255, 0.8) : theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }

                // Empty State Card
                Rectangle {
                    readonly property bool retro: (clock.parentWindow && clock.parentWindow.isRetro) ? true : false
                    visible: parent.dayItems.length === 0 && !clock.showAddForm
                    width: parent.width
                    height: 72
                    radius: retro ? 10 : 8
                    color: retro
                        ? (emptyMa.containsMouse ? (theme.isLight ? "#eef2f8" : "#1d293a") : "transparent")
                        : (emptyMa.containsMouse ? theme.surfaceHover : Qt.rgba(255, 255, 255, 0.03))
                    border.color: retro
                        ? (theme.isLight ? "#cbd5e1" : "#334155")
                        : (emptyMa.containsMouse ? theme.borderGlow : theme.borderSubtle)
                    border.width: 1

                    Column {
                        anchors.centerIn: parent
                        spacing: 3

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 6

                            Image {
                                width: 15
                                height: 15
                                anchors.verticalCenter: parent.verticalCenter
                                source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + theme.urlColor(theme.textSub) + "' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'><rect x='3' y='4' width='18' height='18' rx='2' ry='2'/><line x1='16' y1='2' x2='16' y2='6'/><line x1='8' y1='2' x2='8' y2='6'/><line x1='3' y1='10' x2='21' y2='10'/></svg>"
                                fillMode: Image.PreserveAspectFit
                            }

                            Text {
                                text: clock.selectedHoliday ? "Holiday • No scheduled tasks" : "No reminders for this day"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Click \"+ New Event\" to schedule a task"
                            color: theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: emptyMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            clock.showAddForm = true;
                            Qt.callLater(() => titleInput.forceActiveFocus());
                        }
                    }
                }

                // Event rows — grouped iOS 6 table in Retro; spaced cards in Glass
                Column {
                    width: parent.width
                    spacing: (clock.parentWindow && clock.parentWindow.isRetro) ? 0 : 10

                    // Forward the section-level dayItems so the Repeater's
                    // `parent.dayItems` still resolves after wrapping
                    property var dayItems: parent.dayItems

                    Repeater {
                        model: {
                            let items = parent.dayItems;
                            let out = [];
                            for (let i = 0; i < items.length; i++) {
                                if ((items[i].category || "") !== "NBA") out.push(items[i]);
                            }
                            return out;
                        }
                        Rectangle {
                            id: remCard
                            readonly property bool retro: (clock.parentWindow && clock.parentWindow.isRetro) ? true : false
                            property bool isHovered: cardMa.containsMouse || delMa.containsMouse
                            property color catCol: clock.getCategoryColor(modelData.category, modelData.title)
                            property bool hasPhoto: !!(modelData.photo && modelData.photo.trim().length > 0)
                            property string catLow: (modelData.category || "").toLowerCase()
                            property string titleLow: (modelData.title || "").toLowerCase()
                            property bool isSara: catLow === "sara" || titleLow.indexOf("sara") !== -1
                            property bool isMarvel: catLow === "marvel" || titleLow.indexOf("doomsday") !== -1 || titleLow.indexOf("secret wars") !== -1 || titleLow.indexOf("marvel") !== -1
                            property bool isNSQK: titleLow.indexOf("nsqk") !== -1 || titleLow.indexOf("mosca") !== -1
                            width: dayDetailCol.width
                            height: hasPhoto ? 58 : 50
                            radius: remCard.retro ? 0 : 8
                            color: remCard.retro
                                ? (remCard.isHovered ? (theme.isLight ? "#eef2f8" : "#1d293a") : "transparent")
                                : (remCard.isHovered
                                    ? Qt.rgba(remCard.catCol.r, remCard.catCol.g, remCard.catCol.b, 0.18)
                                    : Qt.rgba(remCard.catCol.r, remCard.catCol.g, remCard.catCol.b, 0.08))
                            border.color: remCard.retro ? "transparent" : (remCard.isHovered
                                    ? remCard.catCol
                                    : Qt.rgba(remCard.catCol.r, remCard.catCol.g, remCard.catCol.b, 0.30))
                            border.width: remCard.retro ? 0 : 1
                            clip: true

                            // iOS 6 grouped row divider
                            Rectangle {
                                visible: remCard.retro && index > 0
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 1
                                color: theme.isLight ? "#e2e6ec" : "#233042"
                            }

                            Behavior on color { ColorAnimation { duration: 150 } }
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            // Google Calendar Left Accent Bar
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: 4
                                color: remCard.catCol
                                radius: 2
                            }

                            // F1 Dynamic Red Racing Pulse Animation
                            Rectangle {
                                visible: modelData.category === "F1"
                                anchors.fill: parent
                                radius: parent.radius
                                color: "transparent"
                                border.color: "#E10600"
                                border.width: 1.5
                                opacity: 0.65

                                SequentialAnimation on opacity {
                                    loops: Animation.Infinite
                                    running: clock.popupVisible && modelData.category === "F1"
                                    NumberAnimation { from: 0.25; to: 0.85; duration: 1000; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 0.85; to: 0.25; duration: 1000; easing.type: Easing.InOutSine }
                                }
                            }

                            // Sara Soft Romantic Pulse Animation
                            Rectangle {
                                visible: remCard.isSara
                                anchors.fill: parent
                                radius: parent.radius
                                color: "transparent"
                                border.color: "#ff2d55"
                                border.width: 1.5
                                opacity: 0.65

                                SequentialAnimation on opacity {
                                    loops: Animation.Infinite
                                    running: clock.popupVisible && remCard.isSara
                                    NumberAnimation { from: 0.25; to: 0.85; duration: 1100; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 0.85; to: 0.25; duration: 1100; easing.type: Easing.InOutSine }
                                }
                            }

                            // Marvel Energetic Doctor Doom Green Pulse Animation
                            Rectangle {
                                visible: remCard.isMarvel
                                anchors.fill: parent
                                radius: parent.radius
                                color: "transparent"
                                border.color: "#10b981"
                                border.width: 1.5
                                opacity: 0.65

                                SequentialAnimation on opacity {
                                    loops: Animation.Infinite
                                    running: clock.popupVisible && remCard.isMarvel
                                    NumberAnimation { from: 0.25; to: 0.85; duration: 1100; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 0.85; to: 0.25; duration: 1100; easing.type: Easing.InOutSine }
                                }
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.right: actionsRow.left
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 12
                                anchors.rightMargin: 8
                                spacing: 10

                                // Event Photo Thumbnail (if attached)
                                Rectangle {
                                    visible: remCard.hasPhoto
                                    width: 40
                                    height: 40
                                    radius: 6
                                    clip: true
                                    color: Qt.rgba(0, 0, 0, 0.45)
                                    border.color: Qt.rgba(255, 255, 255, 0.14)
                                    border.width: 1
                                    anchors.verticalCenter: parent.verticalCenter

                                    Image {
                                        anchors.fill: parent
                                        source: remCard.hasPhoto ? (modelData.photo.startsWith("http") || modelData.photo.startsWith("file://")) ? modelData.photo : ("file://" + modelData.photo) : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }
                                }

                                // Text Info
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 3
                                    width: parent.width - (remCard.hasPhoto ? 50 : 0)

                                    Text {
                                        width: parent.width
                                        text: modelData.title
                                        color: theme.text
                                        font.family: theme.fontFamily
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Row {
                                        spacing: 6

                                        Row {
                                            spacing: 4
                                            Image {
                                                width: 11
                                                height: 11
                                                anchors.verticalCenter: parent.verticalCenter
                                                source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + theme.urlColor(remCard.catCol) + "' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><circle cx='12' cy='12' r='9'/><polyline points='12 7 12 12 15 14'/></svg>"
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                            }
                                            Text {
                                                text: modelData.all_day ? "All day" : modelData.time
                                                color: theme.textSub
                                                font.family: theme.fontFamily
                                                font.pixelSize: 11
                                                font.weight: Font.Medium
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Text {
                                            text: "•"
                                            color: theme.borderSubtle
                                            font.pixelSize: 10
                                        }

                                        Row {
                                            spacing: 4
                                            anchors.verticalCenter: parent.verticalCenter

                                            Item {
                                                id: remCardIconBox
                                                property var iconMeta: clock.getCategoryIconMeta(modelData.category, modelData.title, modelData.notes, modelData.logo)
                                                visible: iconMeta.source !== ""
                                                width: iconMeta.width
                                                height: iconMeta.height
                                                anchors.verticalCenter: parent.verticalCenter

                                                Image {
                                                    anchors.fill: parent
                                                    source: remCardIconBox.iconMeta.source
                                                    fillMode: Image.PreserveAspectFit
                                                    smooth: true
                                                }
                                            }

                                            Image {
                                                visible: remCard.isNSQK
                                                width: 26
                                                height: 13
                                                anchors.verticalCenter: parent.verticalCenter
                                                source: "file://" + Quickshell.shellPath("assets/nsqk-logo-white.png")
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                            }

                                            Text {
                                                text: remCard.isSara ? (modelData.category === "Personal" ? "Sara" : modelData.category) : (remCard.isMarvel ? (modelData.category === "Personal" ? "Marvel" : modelData.category) : modelData.category)
                                                color: remCard.catCol
                                                font.family: theme.fontFamily
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Text {
                                            visible: !!(modelData.repeat && modelData.repeat !== "none")
                                            text: "󰑖 " + clock.getRepeatLabel(modelData.repeat, modelData.repeat_days)
                                            color: remCard.retro ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.blueLight
                                            font.family: "GeistMono Nerd Font Propo"
                                            font.pixelSize: 9
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            visible: !!(modelData.notes && modelData.notes.trim().length > 0)
                                            text: "• 󰍨"
                                            color: theme.textDim
                                            font.family: "GeistMono Nerd Font Propo"
                                            font.pixelSize: 10
                                        }

                                        Text {
                                            visible: remCard.hasPhoto
                                            text: "󰄄"
                                            color: remCard.retro ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.blue
                                            font.family: "GeistMono Nerd Font Propo"
                                            font.pixelSize: 10
                                            opacity: 0.85
                                        }
                                    }
                                }
                            }

                            // Actions Row (Delete button on hover; clicking the card edits)
                            Row {
                                id: actionsRow
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                opacity: remCard.isHovered ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 140 } }

                                // Delete Button
                                Rectangle {
                                    id: delBtn
                                    width: 24
                                    height: 24
                                    radius: 12
                                    color: delMa.containsMouse ? theme.red : Qt.rgba(255, 255, 255, 0.08)
                                    border.color: delMa.containsMouse ? theme.red : theme.borderSubtle
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "✕"
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        color: delMa.containsMouse ? "#ffffff" : theme.textMuted
                                    }

                                    MouseArea {
                                        id: delMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: clock.deleteReminder(modelData.id)
                                    }
                                }
                            }

                            // Full Card click opens Edit mode
                            MouseArea {
                                id: cardMa
                                anchors.fill: parent
                                z: -1
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: clock.startEdit(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
