import QtQuick
import QtQuick.Layouts

// Timers page of the clock popup (index 2): wheel picker, running timers and recents.
Column {
    id: page
    required property var clock    // ClockWidget root
    required property var theme
    spacing: 12

    property int customHours: 0
    property int customMins: 15
    property int customSecs: 0
    property string selectedSound: "alarm"
    property bool soundPickerOpen: false
    signal wheelReset()

    function startCustomTimer() {
        if (!clock.timerService) return;
        let total = (customHours * 3600) + (customMins * 60) + customSecs;
        if (total <= 0) return;
        clock.timerService.addTimer(timerLabelInput.text, total, true, selectedSound);
        timerLabelInput.text = "";
        soundPickerOpen = false;
    }

    function resetWheel() {
        customHours = 0;
        customMins = 0;
        customSecs = 0;
        timerLabelInput.text = "";
        wheelReset();
    }

    // 1. iOS Top Action Row: Circular Reset (X) | "Timer" | Circular Dynamic Start (▶)
    Item {
        width: parent.width
        height: 36

        Rectangle {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            height: 32
            radius: 16
            color: wheelResetMa.containsMouse ? theme.surfaceHover : theme.surface
            border.color: theme.borderSubtle
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "✕"
                color: theme.textSub
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            MouseArea {
                id: wheelResetMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: page.resetWheel()
            }
        }

        Text {
            anchors.centerIn: parent
            text: "Timer"
            color: theme.text
            font.family: theme.fontFamily
            font.pixelSize: 14
            font.weight: Font.Bold
        }

        Rectangle {
            property bool canStart: (page.customHours + page.customMins + page.customSecs) > 0
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            height: 32
            radius: 16
            color: canStart
                ? (topStartMa.containsMouse ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.34) : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.22))
                : theme.surface
            border.color: canStart ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.55) : theme.borderSubtle
            border.width: 1
            Behavior on color { ColorAnimation { duration: 180 } }
            Behavior on border.color { ColorAnimation { duration: 180 } }

            Image {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: 1
                width: 12
                height: 12
                source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='" + theme.urlColor(parent.canStart ? theme.blueLight : theme.textDim) + "'><polygon points='6 4 20 12 6 20 6 4'/></svg>"
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            MouseArea {
                id: topStartMa
                anchors.fill: parent
                hoverEnabled: true
                enabled: parent.canStart
                cursorShape: parent.canStart ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: page.startCustomTimer()
            }
        }
    }

    // 2. iOS 3-Column Scroll Wheel Picker (hours | min | sec)
    Rectangle {
        width: parent.width
        height: 140
        clip: true
        color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#ffffff" : "#151e2b") : theme.surface
        radius: (clock.parentWindow && clock.parentWindow.isRetro) ? 10 : theme.radiusSmall
        border.color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#b9c2ce" : "#243244") : theme.borderSubtle
        border.width: 1

        // Center rounded highlight pill bar across all 3 columns
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            y: 56
            height: 28
            radius: 9
            color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#eef2f8" : "#1d293a") : theme.surfaceHover
            border.color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#d0d8e4" : "#334155") : theme.borderSubtle
            border.width: 1
        }

        Row {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 4

            Repeater {
                model: [
                    { key: "hours", count: 24, unit: "hours", initVal: 0 },
                    { key: "mins", count: 60, unit: "min", initVal: 15 },
                    { key: "secs", count: 60, unit: "sec", initVal: 0 }
                ]

                Item {
                    width: (parent.width - 8) / 3
                    height: parent.height

                    Connections {
                        target: page
                        function onWheelReset() {
                            wheelList.positionViewAtIndex(0, ListView.Center);
                            wheelList.currentIndex = 0;
                        }
                    }

                    Connections {
                        target: page
                        function onVisibleChanged() {
                            Qt.callLater(wheelList.initWheelPos);
                        }
                    }

                    Connections {
                        target: clock
                        function onPopupVisibleChanged() {
                            Qt.callLater(wheelList.initWheelPos);
                        }
                    }

                    ListView {
                        id: wheelList
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * 0.52
                        model: modelData.count
                        clip: true
                        property bool wheelPositioned: false
                        snapMode: ListView.SnapToItem
                        highlightRangeMode: ListView.StrictlyEnforceRange
                        preferredHighlightBegin: 56
                        preferredHighlightEnd: 84
                        highlightMoveDuration: 150
                        boundsBehavior: Flickable.StopAtBounds
                        currentIndex: modelData.initVal

                        function initWheelPos() {
                            if (wheelPositioned || !page.visible || !clock.popupVisible || height <= 0 || width <= 0) return;
                            wheelPositioned = true;
                            currentIndex = modelData.initVal;
                            positionViewAtIndex(modelData.initVal, ListView.Center);
                        }

                        onCurrentIndexChanged: {
                            if (currentIndex < 0) return;
                            if (modelData.key === "hours") page.customHours = currentIndex;
                            else if (modelData.key === "mins") page.customMins = currentIndex;
                            else page.customSecs = currentIndex;
                        }

                        onWidthChanged: Qt.callLater(initWheelPos)
                        onHeightChanged: Qt.callLater(initWheelPos)
                        Component.onCompleted: Qt.callLater(initWheelPos)

                        delegate: Item {
                            width: wheelList.width
                            height: 28
                            property int dist: Math.abs(index - wheelList.currentIndex)

                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                text: index
                                color: theme.text
                                opacity: dist === 0 ? 1.0 : (dist === 1 ? 0.50 : (dist === 2 ? 0.22 : 0.08))
                                font.family: theme.fontFamily
                                font.pixelSize: dist === 0 ? 18 : (dist === 1 ? 15 : 13)
                                font.weight: dist === 0 ? Font.DemiBold : Font.Normal
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: wheelList.currentIndex = index
                            }
                        }
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.AllDevices
                        property real wheelAccum: 0
                        onWheel: (event) => {
                            let d = event.angleDelta.y;
                            if (d === 0 && event.pixelDelta.y !== 0) d = event.pixelDelta.y * 2;
                            wheelAccum += d;
                            if (wheelAccum >= 60) {
                                wheelAccum = 0;
                                if (wheelList.currentIndex > 0) wheelList.currentIndex--;
                            } else if (wheelAccum <= -60) {
                                wheelAccum = 0;
                                if (wheelList.currentIndex < modelData.count - 1) wheelList.currentIndex++;
                            }
                            event.accepted = true;
                        }
                    }

                    Text {
                        x: wheelList.width + 2
                        y: 56
                        height: 28
                        verticalAlignment: Text.AlignVCenter
                        text: modelData.unit
                        color: theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }

    // 3. iOS Grouped Settings Card: Label + When Timer Ends
    Rectangle {
        width: parent.width
        implicitHeight: tmrSettingsCol.implicitHeight
        radius: (clock.parentWindow && clock.parentWindow.isRetro) ? 10 : 12
        color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#ffffff" : "#151e2b") : theme.surface
        border.color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#b9c2ce" : "#243244") : theme.borderSubtle
        border.width: 1
        clip: true

        Column {
            id: tmrSettingsCol
            width: parent.width

            // Row 1: Label
            Item {
                width: parent.width
                height: 36

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Label"
                    color: theme.text
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }

                TextInput {
                    id: timerLabelInput
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 80
                    horizontalAlignment: Text.AlignRight
                    color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.textSub
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    clip: true
                    selectByMouse: true

                    Keys.onReturnPressed: page.startCustomTimer()
                    Keys.onEnterPressed: page.startCustomTimer()

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignVCenter
                        visible: !parent.text
                        text: "Timer"
                        color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#9aa5b4" : "#64748b") : theme.textDim
                        font.family: theme.fontFamily
                        font.pixelSize: 12
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    z: -1
                    onClicked: timerLabelInput.forceActiveFocus()
                }
            }

            // Hairline divider
            Rectangle {
                width: parent.width - 12
                anchors.right: parent.right
                height: 1
                color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#e2e6ec" : "#233042") : theme.borderSubtle
            }

            // Row 2: When Timer Ends
            Item {
                width: parent.width
                height: 36

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "When Timer Ends"
                    color: theme.text
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Text {
                        text: clock.timerService ? clock.timerService.getSoundLabel(page.selectedSound) : "Alarm"
                        color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.textSub
                        font.family: theme.fontFamily
                        font.pixelSize: 12
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: page.soundPickerOpen ? "⌄" : "›"
                        color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#9aa5b4" : "#64748b") : theme.textDim
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: page.soundPickerOpen = !page.soundPickerOpen
                }
            }

            // Expandable Sound Options Row
            Flow {
                visible: page.soundPickerOpen
                width: parent.width - 20
                anchors.horizontalCenter: parent.horizontalCenter
                topPadding: 2
                bottomPadding: 10
                spacing: 6

                Repeater {
                    model: clock.timerService ? clock.timerService.soundOptions : []
                    Rectangle {
                        property bool isSel: page.selectedSound === modelData.id
                        property bool retro: clock.parentWindow && clock.parentWindow.isRetro
                        height: 24
                        width: sndTxt.implicitWidth + 14
                        radius: 7
                        color: isSel
                            ? (retro ? (theme.isLight ? "#e8eef9" : "#22314a") : Qt.rgba(theme.peach.r, theme.peach.g, theme.peach.b, 0.22))
                            : (sndMa.containsMouse ? (retro ? (theme.isLight ? "#eef2f8" : "#1d293a") : theme.surfaceHover) : (retro ? (theme.isLight ? "#f8fafc" : "#101824") : theme.bgDark))
                        border.color: isSel ? (retro ? (theme.isLight ? "#8ba3cc" : "#3a5a8c") : theme.peach) : (retro ? (theme.isLight ? "#b9c2ce" : "#243244") : theme.borderSubtle)
                        border.width: 1

                        Text {
                            id: sndTxt
                            anchors.centerIn: parent
                            text: modelData.label
                            color: isSel ? (parent.retro ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.peach) : theme.textSub
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: isSel ? Font.Bold : Font.Medium
                        }

                        MouseArea {
                            id: sndMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                page.selectedSound = modelData.id;
                                if (clock.timerService) clock.timerService.playSound(modelData.id);
                            }
                        }
                    }
                }
            }
        }
    }

    // 4. Active / Running Timers (if any)
    Column {
        visible: !!(clock.timerService && clock.timerService.timers.length > 0)
        width: parent.width
        spacing: 6

        Text {
            text: "Running"
            color: theme.text
            font.family: theme.fontFamily
            font.pixelSize: 13
            font.weight: Font.Bold
        }

        Repeater {
            model: clock.timerService ? clock.timerService.timers : []

            Rectangle {
                id: runningTmrCard
                readonly property int liveRemainingSec: clock.timerService ? clock.timerService.getRemainingSec(modelData) : (modelData.remainingSec || 0)
                width: page.width
                height: 68
                radius: 12
                color: modelData.finished
                    ? Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.16)
                    : theme.surface
                border.color: modelData.finished
                    ? theme.red
                    : (modelData.running ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.45) : theme.borderSubtle)
                border.width: 1
                clip: true

                // Bottom progress indicator
                Rectangle {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    height: 2.5
                    width: {
                        if (!modelData.totalSec || modelData.totalSec <= 0) return 0;
                        let pct = Math.max(0, Math.min(1, parent.liveRemainingSec / modelData.totalSec));
                        return Math.round(parent.width * pct);
                    }
                    color: modelData.finished ? theme.red : (modelData.running ? theme.blueLight : theme.textDim)
                    Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                }

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12

                    Column {
                        anchors.left: parent.left
                        anchors.right: runTmrBtns.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: clock.timerService ? clock.timerService.formatDuration(runningTmrCard.liveRemainingSec) : "0:00"
                            color: modelData.finished ? theme.red : theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 24
                            font.weight: Font.Light
                        }

                        Text {
                            width: parent.width
                            text: modelData.label + (modelData.finished ? " • Done!" : (" • " + (clock.timerService ? clock.timerService.formatDuration(modelData.totalSec) : "")))
                            color: modelData.finished ? theme.red : theme.textSub
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    Row {
                        id: runTmrBtns
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            width: 28; height: 28; radius: 14
                            color: p1Ma.containsMouse ? theme.surfaceHover : theme.bgDark
                            border.color: theme.borderSubtle; border.width: 1
                            Text { anchors.centerIn: parent; text: "+1m"; color: theme.textSub; font.family: theme.fontFamily; font.pixelSize: 9; font.weight: Font.Bold }
                            MouseArea { id: p1Ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (clock.timerService) clock.timerService.addMinutes(modelData.id, 1) }
                        }

                        Rectangle {
                            width: 30; height: 30; radius: 15
                            color: modelData.running ? Qt.rgba(theme.peach.r, theme.peach.g, theme.peach.b, 0.22) : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.22)
                            border.color: modelData.running ? theme.peach : theme.blue; border.width: 1
                            Image {
                                anchors.centerIn: parent
                                width: 12
                                height: 12
                                source: modelData.running
                                    ? ("data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='" + theme.urlColor(theme.peach) + "'><rect x='6' y='4' width='4' height='16' rx='1'/><rect x='14' y='4' width='4' height='16' rx='1'/></svg>")
                                    : ("data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='" + theme.urlColor(theme.blueLight) + "'><polygon points='6 4 20 12 6 20 6 4'/></svg>")
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (clock.timerService) clock.timerService.toggleTimer(modelData.id) }
                        }

                        Rectangle {
                            width: 28; height: 28; radius: 14
                            color: rResetMa.containsMouse ? theme.surfaceHover : theme.bgDark
                            border.color: theme.borderSubtle; border.width: 1
                            Text { anchors.centerIn: parent; text: "↺"; color: theme.textSub; font.pixelSize: 12; font.bold: true }
                            MouseArea { id: rResetMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (clock.timerService) clock.timerService.resetTimer(modelData.id) }
                        }

                        Rectangle {
                            width: 28; height: 28; radius: 14
                            color: rDelMa.containsMouse ? theme.red : theme.bgDark
                            border.color: rDelMa.containsMouse ? theme.red : theme.borderSubtle; border.width: 1
                            Text { anchors.centerIn: parent; text: "✕"; color: rDelMa.containsMouse ? "#ffffff" : theme.textMuted; font.pixelSize: 9; font.bold: true }
                            MouseArea { id: rDelMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (clock.timerService) clock.timerService.removeTimer(modelData.id) }
                        }
                    }
                }
            }
        }
    }

    // 6. Recents Section (matching iOS bottom Recents list with big numerals + green play button)
    Column {
        visible: !!(clock.timerService && clock.timerService.recents.length > 0)
        width: parent.width
        spacing: 6

        Text {
            text: "Recents"
            color: theme.text
            font.family: theme.fontFamily
            font.pixelSize: 13
            font.weight: Font.Bold
        }

        Rectangle {
            width: parent.width
            implicitHeight: recentsListCol.implicitHeight
            radius: 12
            color: theme.surface
            border.color: theme.borderSubtle
            border.width: 1
            clip: true

            Column {
                id: recentsListCol
                width: parent.width

                Repeater {
                    model: clock.timerService ? clock.timerService.recents : []

                    Item {
                        id: recRowItem
                        width: recentsListCol.width
                        height: 58

                        Rectangle {
                            visible: index > 0
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.right: parent.right
                            height: 1
                            color: theme.borderSubtle
                        }

                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.right: recPlayBtn.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                text: clock.timerService ? clock.timerService.formatDuration(modelData.totalSec) : "0:00"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 22
                                font.weight: Font.Light
                            }

                            Text {
                                width: parent.width
                                text: modelData.label
                                color: theme.textMuted
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }

                        // Subtle delete button on hover
                        Rectangle {
                            id: recDelBtn
                            anchors.right: recPlayBtn.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 22
                            height: 22
                            radius: 11
                            opacity: (recRowMa.containsMouse || recDelMa.containsMouse) ? 1.0 : 0.0
                            color: recDelMa.containsMouse ? theme.red : theme.bgDark
                            border.color: recDelMa.containsMouse ? theme.red : theme.borderSubtle
                            border.width: 1
                            Behavior on opacity { NumberAnimation { duration: 140 } }

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                color: recDelMa.containsMouse ? "#ffffff" : theme.textMuted
                                font.pixelSize: 8
                                font.bold: true
                            }

                            MouseArea {
                                id: recDelMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (clock.timerService) clock.timerService.removeRecent(modelData.id)
                            }
                        }

                        // Circular Dynamic Play button
                        Rectangle {
                            id: recPlayBtn
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: 34
                            height: 34
                            radius: 17
                            color: recPlayMa.containsMouse ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.34) : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.20)
                            border.color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.50)
                            border.width: 1
                            Behavior on color { ColorAnimation { duration: 180 } }

                            Image {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: 1
                                width: 12
                                height: 12
                                source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='" + theme.urlColor(theme.blueLight) + "'><polygon points='6 4 20 12 6 20 6 4'/></svg>"
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            MouseArea {
                                id: recPlayMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (clock.timerService) {
                                        clock.timerService.addTimer(modelData.label, modelData.totalSec, true, modelData.sound || "alarm");
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: recRowMa
                            anchors.fill: parent
                            z: -1
                            hoverEnabled: true
                        }
                    }
                }
            }
        }
    }
}
