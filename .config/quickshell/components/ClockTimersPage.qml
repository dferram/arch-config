import QtQuick
import "PomodoroLogic.js" as Logic

// Timers page of the clock popup (index 2): pomodoro dial, custom timers and recents.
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
    property string segment: "focus"

    readonly property bool retro: !!(clock.parentWindow && clock.parentWindow.isRetro)
    readonly property color accent: retro ? (theme.isLight ? "#4c70a1" : "#60a5fa") : theme.blueLight
    readonly property color cardColor: retro ? (theme.isLight ? "#ffffff" : "#151e2b") : theme.surface
    readonly property color cardBorder: retro ? (theme.isLight ? "#b9c2ce" : "#243244") : theme.borderSubtle
    readonly property color dividerColor: retro ? (theme.isLight ? "#e2e6ec" : "#233042") : theme.borderSubtle
    readonly property color mutedColor: retro ? (theme.isLight ? "#4c566c" : "#8fa1b5") : theme.textMuted
    readonly property color activeText: retro ? (theme.isLight ? "#324f85" : "#60a5fa") : theme.textSub

    readonly property var service: clock.timerService
    readonly property var timers: service ? service.timers : []
    readonly property var phase: Logic.phaseTimer(timers)
    readonly property string phaseKey: phase ? phase.id : ""
    readonly property var main: Logic.mainTimer(timers, segment)
    readonly property var others: timers.filter(t => !main || t.id !== main.id)
    readonly property var recents: service ? service.recents.slice(0, 3) : []

    readonly property string mainKind: main ? (main.kind || "custom") : segment
    readonly property bool finished: !!(main && main.finished)
    readonly property bool running: !!(main && main.running)
    readonly property int remaining: main && service ? service.getRemainingSec(main) : 0
    readonly property bool untouched: !!main && !running && !finished && remaining >= main.totalSec
    readonly property int customTotal: customHours * 3600 + customMins * 60 + customSecs
    readonly property int idleTotal: segment === "custom" ? customTotal : Logic.durations[segment]
    readonly property int todayCount: service ? Logic.focusCount(service.focusLog, (clock.now || new Date()).getTime()) : 0
    readonly property string nextKind: Logic.nextKind(mainKind, todayCount)
    readonly property color phaseColor: mainKind === "short" || mainKind === "long" ? theme.green : accent

    onPhaseKeyChanged: if (phase) segment = phase.kind
    Component.onCompleted: if (phase) segment = phase.kind

    function formatDuration(sec) {
        return service ? service.formatDuration(sec) : "0:00";
    }

    function selectSegment(kind) {
        if (kind === segment) return;
        if (phase) {
            if (phase.running) return;
            service.removeTimer(phase.id);
        }
        segment = kind;
        soundPickerOpen = false;
    }

    function startPhase(kind) {
        if (!service) return;
        service.addTimer(Logic.labels[kind], Logic.durations[kind], true, "alarm", kind);
        segment = kind;
    }

    function startCustomTimer() {
        if (!service || customTotal <= 0) return;
        service.addTimer(timerLabelInput.text, customTotal, true, selectedSound, "custom");
        timerLabelInput.text = "";
        soundPickerOpen = false;
    }

    function primaryAction() {
        if (!service) return;
        if (finished && mainKind !== "custom") startPhase(nextKind);
        else if (main) service.toggleTimer(main.id);
        else if (segment === "custom") startCustomTimer();
        else startPhase(segment);
    }

    // Second press on an already rewound timer clears it, which is the only way back to idle
    function resetAction() {
        if (!service || !main) return;
        if (finished || untouched) service.removeTimer(main.id);
        else service.resetTimer(main.id);
    }

    // 1. Segmented control
    Rectangle {
        width: parent.width
        height: 30
        radius: page.retro ? 6 : theme.radiusSmall
        color: page.retro ? (theme.isLight ? "#43648f" : "#32527e") : theme.surface

        Row {
            anchors.fill: parent
            anchors.margins: page.retro ? 1 : 3
            spacing: page.retro ? 1 : 0

            Repeater {
                model: ["focus", "short", "long", "custom"]

                Rectangle {
                    id: seg
                    required property string modelData
                    required property int index
                    readonly property bool current: page.segment === modelData
                    readonly property bool locked: !current && !!page.phase && page.phase.running
                    objectName: "segment_" + modelData
                    width: (parent.width - parent.spacing * 3) / 4
                    height: parent.height
                    radius: page.retro ? 0 : theme.radiusSmall - 3
                    topLeftRadius: page.retro ? (index === 0 ? 5 : 0) : radius
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: page.retro ? (index === 3 ? 5 : 0) : radius
                    bottomRightRadius: topRightRadius
                    color: page.retro ? "transparent" : (current ? theme.surfaceActive : (segMa.containsMouse && !locked ? theme.surfaceHover : "transparent"))

                    Rectangle {
                        visible: page.retro
                        anchors.fill: parent
                        topLeftRadius: seg.topLeftRadius
                        bottomLeftRadius: seg.bottomLeftRadius
                        topRightRadius: seg.topRightRadius
                        bottomRightRadius: seg.bottomRightRadius
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: seg.current ? "#9ebae0" : (theme.isLight ? "#ffffff" : "#2a3749") }
                            GradientStop { position: 0.49; color: seg.current ? "#6e93c2" : (theme.isLight ? "#f1f4f8" : "#222f40") }
                            GradientStop { position: 0.50; color: seg.current ? "#5b81b3" : (theme.isLight ? "#e6ebf2" : "#1a2533") }
                            GradientStop { position: 1.0; color: seg.current ? "#4c70a1" : (theme.isLight ? "#eef2f8" : "#151e2b") }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: Logic.labels[seg.modelData]
                        opacity: seg.locked ? 0.45 : 1
                        color: page.retro
                            ? (seg.current ? "#ffffff" : (theme.isLight ? "#4c566c" : "#c3cedd"))
                            : (seg.current ? theme.text : theme.textMuted)
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: seg.current ? Font.Bold : Font.Medium
                    }

                    MouseArea {
                        id: segMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: seg.locked ? Qt.ArrowCursor : Qt.PointingHandCursor
                        onClicked: page.selectSegment(seg.modelData)
                    }
                }
            }
        }
    }

    // 2. Dial
    TimerDial {
        anchors.horizontalCenter: parent.horizontalCenter
        fontFamily: theme.fontFamily
        textColor: theme.text
        captionColor: page.finished ? theme.red : page.mutedColor
        ringColor: page.finished ? theme.red : page.phaseColor
        animate: page.running && clock.popupVisible
        progress: {
            if (!page.main || page.finished) return 1;
            if (page.running) return (page.main.endEpochMs - page.service.currentNowMs) / (page.main.totalSec * 1000);
            return page.remaining / page.main.totalSec;
        }
        timeText: page.formatDuration(page.main ? page.remaining : page.idleTotal)
        caption: {
            if (!page.main) return "";
            if (page.finished) return "Time's up";
            if (page.running) {
                if (page.mainKind === "custom" && page.main.label !== "Timer") return page.main.label;
                return "Ends " + Qt.formatTime(new Date(page.main.endEpochMs), "h:mm AP");
            }
            return page.untouched ? "" : "Paused";
        }
    }

    // 3. Controls
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 18

        TimerIconButton {
            objectName: "resetButton"
            anchors.verticalCenter: parent.verticalCenter
            theme: page.theme
            retro: page.retro
            icon: page.finished ? "close" : "reset"
            enabled: !!page.main
            onClicked: page.resetAction()
        }

        Rectangle {
            id: primary
            objectName: "primaryButton"
            readonly property bool pill: page.finished
            readonly property color ink: page.retro ? "#ffffff" : "#0c0f17"
            readonly property color face: page.finished
                ? (page.mainKind === "focus" ? theme.green : page.accent)
                : page.phaseColor
            width: pill ? pillText.implicitWidth + 40 : 48
            height: 48
            radius: 24
            enabled: !!page.main || page.segment !== "custom" || page.customTotal > 0
            opacity: enabled ? 1 : 0.35
            color: page.retro ? (theme.isLight ? "#43648f" : "#32527e") : (primaryMa.containsMouse ? Qt.lighter(face, 1.12) : face)

            Rectangle {
                visible: page.retro
                anchors.fill: parent
                anchors.margins: 1
                radius: height / 2
                gradient: Gradient {
                    GradientStop { position: 0.0; color: primaryMa.containsMouse ? "#b3caea" : "#9ebae0" }
                    GradientStop { position: 0.49; color: primaryMa.containsMouse ? "#7fa2ce" : "#6e93c2" }
                    GradientStop { position: 0.50; color: primaryMa.containsMouse ? "#6a8fc0" : "#5b81b3" }
                    GradientStop { position: 1.0; color: primaryMa.containsMouse ? "#5a7fb0" : "#4c70a1" }
                }
            }

            Image {
                visible: !primary.pill
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: page.running ? 0 : 1
                width: 18
                height: 18
                sourceSize: Qt.size(48, 48)
                source: plusButton.svg(page.running ? "pause" : "play", primary.ink)
            }

            Text {
                id: pillText
                visible: primary.pill
                anchors.centerIn: parent
                text: page.mainKind === "custom" ? "Start again" : "Start " + Logic.labels[page.nextKind].toLowerCase()
                color: primary.ink
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
            }

            MouseArea {
                id: primaryMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: page.primaryAction()
            }
        }

        TimerIconButton {
            id: plusButton
            objectName: "plusButton"
            anchors.verticalCenter: parent.verticalCenter
            theme: page.theme
            retro: page.retro
            icon: "plusOne"
            // Not on a finished timer: it would finish again and count a second focus session
            enabled: !!page.main && !page.finished
            onClicked: page.service.addMinutes(page.main.id, 1)
        }
    }

    // 4. Focus progress for today
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 10

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5

            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    width: 6
                    height: 6
                    radius: 3
                    color: index < Logic.cycleDots(page.todayCount) ? page.accent : Qt.rgba(page.accent.r, page.accent.g, page.accent.b, 0.22)
                }
            }
        }

        Text {
            text: page.todayCount === 0 ? "No focus sessions yet today"
                : page.todayCount + " focus session" + (page.todayCount === 1 ? "" : "s") + " today"
            color: page.mutedColor
            font.family: theme.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
        }
    }

    // 5. Custom timer: wheel, label and sound
    Rectangle {
        visible: page.segment === "custom" && !page.main
        width: parent.width
        height: customCol.implicitHeight + 2
        radius: page.retro ? 10 : theme.radius
        color: page.cardColor
        border.color: page.cardBorder
        border.width: 1

        Column {
            id: customCol
            x: 1
            y: 1
            width: parent.width - 2

            Item {
                width: parent.width
                height: 112
                clip: true

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    y: 42
                    height: 28
                    radius: 9
                    color: page.retro ? (theme.isLight ? "#eef2f8" : "#1d293a") : theme.surfaceHover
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
                            preferredHighlightBegin: 42
                            preferredHighlightEnd: 70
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
                                    opacity: dist === 0 ? 1.0 : (dist === 1 ? 0.50 : 0)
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
                            y: 42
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

            Rectangle {
                width: parent.width
                height: 1
                color: page.dividerColor
            }

            Item {
                width: parent.width
                height: 32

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
                    color: page.activeText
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
                        color: page.retro ? (theme.isLight ? "#9aa5b4" : "#64748b") : theme.textDim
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

            Rectangle {
                width: parent.width
                height: 1
                color: page.dividerColor
            }

            Item {
                width: parent.width
                height: 32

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
                        text: page.service ? page.service.getSoundLabel(page.selectedSound) : "Alarm"
                        color: page.activeText
                        font.family: theme.fontFamily
                        font.pixelSize: 12
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12
                        height: 12
                        rotation: page.soundPickerOpen ? 90 : 0
                        sourceSize: Qt.size(32, 32)
                        source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='" + theme.urlColor(page.mutedColor) + "' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'><path d='m9 6 6 6-6 6'/></svg>"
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
                        property bool retro: page.retro
                        height: 24
                        width: sndTxt.implicitWidth + 14
                        radius: 7
                        color: isSel
                            ? (retro ? (theme.isLight ? "#e8eef9" : "#22314a") : Qt.rgba(page.accent.r, page.accent.g, page.accent.b, 0.22))
                            : (sndMa.containsMouse ? (retro ? (theme.isLight ? "#eef2f8" : "#1d293a") : theme.surfaceHover) : (retro ? (theme.isLight ? "#f8fafc" : "#101824") : theme.surface))
                        border.color: isSel ? (retro ? (theme.isLight ? "#8ba3cc" : "#3a5a8c") : page.accent) : (retro ? (theme.isLight ? "#b9c2ce" : "#243244") : theme.borderSubtle)
                        border.width: retro ? 1 : 0

                        Text {
                            id: sndTxt
                            anchors.centerIn: parent
                            text: modelData.label
                            color: isSel ? (parent.retro ? (theme.isLight ? "#324f85" : "#60a5fa") : page.accent) : theme.textSub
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

    // 6. Other timers
    Rectangle {
        visible: page.others.length > 0
        width: parent.width
        height: othersCol.implicitHeight
        radius: page.retro ? 10 : theme.radius
        color: page.cardColor
        border.color: page.cardBorder
        border.width: 1

        Column {
            id: othersCol
            width: parent.width

            Repeater {
                model: page.others

                Item {
                    id: row
                    required property var modelData
                    required property int index
                    width: othersCol.width
                    height: 34

                    HoverHandler { id: rowHover }

                    Rectangle {
                        visible: row.index > 0
                        x: 12
                        width: parent.width - 13
                        height: 1
                        color: page.dividerColor
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.right: rowTime.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.label
                        color: theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Text {
                        id: rowTime
                        anchors.right: parent.right
                        anchors.rightMargin: rowHover.hovered ? 66 : 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.finished ? "Done" : page.formatDuration(page.service.getRemainingSec(row.modelData))
                        color: row.modelData.finished ? theme.red : page.mutedColor
                        font.family: theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        font.features: { "tnum": 1 }
                    }

                    Row {
                        visible: rowHover.hovered
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        TimerIconButton {
                            implicitWidth: 24
                            implicitHeight: 24
                            iconSize: 11
                            theme: page.theme
                            retro: page.retro
                            icon: row.modelData.running ? "pause" : "play"
                            onClicked: page.service.toggleTimer(row.modelData.id)
                        }

                        TimerIconButton {
                            implicitWidth: 24
                            implicitHeight: 24
                            iconSize: 11
                            theme: page.theme
                            retro: page.retro
                            icon: "close"
                            onClicked: page.service.removeTimer(row.modelData.id)
                        }
                    }
                }
            }
        }
    }

    // 7. Recents
    Flow {
        visible: page.recents.length > 0
        width: parent.width
        spacing: 6

        Repeater {
            model: page.recents

            Rectangle {
                id: chip
                required property var modelData
                height: 26
                width: chipLabel.width + chipTime.implicitWidth + 20
                radius: page.retro ? 6 : 13
                color: page.retro && chipHover.hovered ? (theme.isLight ? "#eef2f8" : "#1d293a")
                    : (chipHover.hovered ? theme.surfaceHover : page.cardColor)
                border.color: page.cardBorder
                border.width: 1

                HoverHandler { id: chipHover }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        page.service.addTimer(chip.modelData.label, chip.modelData.totalSec, true, chip.modelData.sound || "alarm", "custom");
                        if (!page.phase) page.segment = "custom";
                    }
                }

                Text {
                    id: chipLabel
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 66)
                    text: chip.modelData.label
                    color: theme.text
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                Text {
                    id: chipTime
                    anchors.left: chipLabel.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: " · " + page.formatDuration(chip.modelData.totalSec)
                    opacity: chipHover.hovered ? 0 : 1
                    color: page.mutedColor
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.features: { "tnum": 1 }
                }

                Item {
                    anchors.right: parent.right
                    width: 20
                    height: parent.height
                    opacity: chipHover.hovered ? 1 : 0

                    Image {
                        anchors.centerIn: parent
                        width: 8
                        height: 8
                        sourceSize: Qt.size(32, 32)
                        source: plusButton.svg("close", page.mutedColor)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: page.service.removeRecent(chip.modelData.id)
                    }
                }
            }
        }
    }
}
