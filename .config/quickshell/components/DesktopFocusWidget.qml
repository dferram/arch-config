import QtQuick
import QtQuick.Layouts
import Quickshell
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 216
    implicitHeight: 207
    width: implicitWidth
    height: implicitHeight

    radius: 20
    // Glass | Dynamic (Wallpaper Color) | Retro (Mac OS X Dashboard)
    color: widgetTheme === "glass" ? (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass) : "transparent"
    border.color: widgetTheme === "glass" ? (isLight ? Qt.rgba(1, 1, 1, 0.72) : (hoverArea.containsMouse ? theme.border : theme.borderSubtle)) : "transparent"
    border.width: widgetTheme === "glass" ? 1 : 0
    clip: true

    property string widgetTheme: "dynamic"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"

    WidgetThemeBackdrop {
        widgetTheme: root.widgetTheme
        widgetColorMode: root.widgetColorMode
        retroHeaderHeight: 38
        retroHeaderTop: root.pomodoroPhase === "short" ? "#16a34a" : (root.pomodoroPhase === "long" ? "#0284c7" : "#dc2626")
        retroHeaderBot: root.pomodoroPhase === "short" ? "#14532d" : (root.pomodoroPhase === "long" ? "#075985" : "#7f1d1d")
    }

    Behavior on border.color { ColorAnimation { duration: 180 } }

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
    property var timerService: null
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    property int selectedMinutes: 25
    property string selectedLabel: "Pomodoro"
    property string pomodoroPhase: "focus" // "focus" | "short" | "long"
    property int pomodoroRound: 1          // 1..4
    property int completedPomodoros: 0

    // Find active focus/first timer in sharedTimerService
    readonly property var activeTimer: {
        if (!timerService || !timerService.timers || timerService.timers.length === 0) return null;
        for (let i = 0; i < timerService.timers.length; i++) {
            if (timerService.timers[i].running) return timerService.timers[i];
        }
        for (let j = 0; j < timerService.timers.length; j++) {
            let lbl = (timerService.timers[j].label || "").toLowerCase();
            if (lbl.indexOf("focus") !== -1 || lbl.indexOf("break") !== -1 || lbl.indexOf("pomodoro") !== -1 || lbl.indexOf("deep") !== -1) {
                return timerService.timers[j];
            }
        }
        return timerService.timers[0];
    }

    readonly property bool isRunning: !!(activeTimer && activeTimer.running)
    readonly property bool isFinished: !!(activeTimer && activeTimer.finished)
    readonly property int totalSeconds: activeTimer ? Math.max(1, activeTimer.totalSec || (selectedMinutes * 60)) : (selectedMinutes * 60)
    readonly property int remainingSeconds: {
        if (!activeTimer) return selectedMinutes * 60;
        return timerService ? timerService.getRemainingSec(activeTimer) : (activeTimer.remainingSec || 0);
    }
    readonly property real progressRatio: totalSeconds > 0 ? Math.max(0, Math.min(1, remainingSeconds / totalSeconds)) : 1.0
    readonly property string timeText: timerService ? timerService.formatDuration(remainingSeconds) : (selectedMinutes + ":00")
    readonly property color phaseColor: {
        if (pomodoroPhase === "short") return "#30d158";
        if (pomodoroPhase === "long") return "#38bdf8";
        return "#ff453a";
    }
    readonly property color accentColor: isFinished ? "#ff453a" : (isRunning ? phaseColor : (root.isLight ? "#0f172a" : phaseColor))

    function advancePomodoroPhase() {
        if (pomodoroPhase === "focus") {
            completedPomodoros++;
            if (pomodoroRound >= 4) {
                pomodoroPhase = "long";
                selectPreset(15, "Long Break", "long");
            } else {
                pomodoroPhase = "short";
                selectPreset(5, "Short Break", "short");
            }
        } else {
            pomodoroRound = (pomodoroPhase === "long") ? 1 : (pomodoroRound + 1);
            pomodoroPhase = "focus";
            selectPreset(25, "Pomodoro", "focus");
        }
    }

    onIsFinishedChanged: {
        if (isFinished && timerService && activeTimer) {
            timerService.removeTimer(activeTimer.id);
            advancePomodoroPhase();
        }
    }

    function selectPreset(mins, label, phase) {
        selectedMinutes = mins;
        selectedLabel = label;
        if (phase) pomodoroPhase = phase;
        if (!timerService) return;
        if (activeTimer && !activeTimer.running) {
            timerService.removeTimer(activeTimer.id);
            timerService.addTimer(label, mins * 60, false, "complete");
        }
    }

    function toggleStartPause() {
        if (!timerService) return;
        if (activeTimer) {
            timerService.toggleTimer(activeTimer.id);
        } else {
            timerService.addTimer(selectedLabel, selectedMinutes * 60, true, "complete");
        }
    }

    function resetFocus() {
        if (!timerService || !activeTimer) return;
        timerService.resetTimer(activeTimer.id);
    }

    function addFiveMin() {
        if (!timerService) return;
        if (activeTimer) {
            timerService.addMinutes(activeTimer.id, 5);
        } else {
            selectedMinutes = Math.min(120, selectedMinutes + 5);
        }
    }

    // Drag & right-click menu MouseArea
    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.ArrowCursor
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
            if (!hoverArea.pressed || (mouse.buttons & Qt.LeftButton) === 0) {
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
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 9

        // Header: 4-Round Dots only
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            // 4 Pomodoro Cycle Dots
            Row {
                spacing: 4
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                Repeater {
                    model: 4
                    delegate: Rectangle {
                        required property int index
                        width: 7
                        height: 7
                        radius: 3.5
                        color: (index + 1) < root.pomodoroRound
                            ? "#4ade80"
                            : ((index + 1) === root.pomodoroRound ? (root.widgetTheme === "retro" ? "#fef08a" : root.phaseColor) : Qt.rgba(1, 1, 1, 0.28))
                        border.width: 1
                        border.color: Qt.rgba(0, 0, 0, 0.25)
                    }
                }
            }
        }

        // Countdown Hero: Recessed Mechanical Kitchen-Timer Bezel in Retro / Clean Bar in Glass
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 64
            radius: root.widgetTheme === "retro" ? 9 : 10
            color: root.widgetTheme === "retro" ? (root.isLight ? "#cbd5e1" : "#0b111a") : "transparent"
            border.width: root.widgetTheme === "retro" ? 1.2 : 0
            border.color: root.widgetTheme === "retro" ? (root.isLight ? "#64748b" : "#334155") : "transparent"
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                anchors.topMargin: 4
                anchors.bottomMargin: 6
                spacing: 4

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.timeText
                    color: root.isFinished ? "#ff453a" : (root.isLight ? "#0f172a" : "#ffffff")
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 30
                    font.bold: true
                }

                // Mechanical Kitchen-Timer Tick Marks in Retro / Clean Progress Bar in Glass
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.widgetTheme === "retro" ? 10 : 5

                    // Retro tick dial
                    Row {
                        visible: root.widgetTheme === "retro"
                        anchors.fill: parent
                        spacing: 0
                        Repeater {
                            model: 21
                            delegate: Item {
                                required property int index
                                width: parent.width / 21
                                height: parent.height
                                readonly property bool major: index % 5 === 0
                                readonly property bool lit: (index / 20.0) <= root.progressRatio
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    width: parent.major ? 2 : 1
                                    height: parent.major ? 9 : 5
                                    radius: 0.5
                                    color: parent.lit ? root.phaseColor : (root.isLight ? Qt.rgba(0, 0, 0, 0.20) : Qt.rgba(1, 1, 1, 0.16))
                                }
                            }
                        }
                    }

                    // Glass progress bar
                    Rectangle {
                        visible: root.widgetTheme !== "retro"
                        anchors.fill: parent
                        radius: 2.5
                        color: root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.08)

                        Rectangle {
                            height: parent.height
                            width: Math.max(4, Math.round(parent.width * root.progressRatio))
                            radius: 2.5
                            color: root.accentColor
                            Behavior on width { NumberAnimation { duration: 250 } }
                        }
                    }
                }
            }
        }

        // Preset Pills (25m Pomodoro, 5m Short Break, 15m Long Break, 50m Deep)
        RowLayout {
            Layout.fillWidth: true
            spacing: 5

            Repeater {
                model: [
                    { "m": 25, "lbl": "Pomodoro",    "ph": "focus", "txt": "25m" },
                    { "m": 5,  "lbl": "Short Break", "ph": "short", "txt": "5m"  },
                    { "m": 15, "lbl": "Long Break",  "ph": "long",  "txt": "15m" },
                    { "m": 50, "lbl": "Deep Focus",  "ph": "focus", "txt": "50m" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isSel: !root.isRunning && (Math.round(root.totalSeconds / 60) === modelData.m) && root.pomodoroPhase === modelData.ph
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22
                    radius: root.widgetTheme === "retro" ? 11 : 6
                    color: isSel ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.25) : (preMa.containsMouse ? (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.12)) : (root.isLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(1, 1, 1, 0.05)))
                    border.color: isSel ? root.accentColor : (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(255, 255, 255, 0.08))
                    border.width: 1

                    // Aqua Top Gloss Cap in Retro
                    Rectangle {
                        visible: root.widgetTheme === "retro"
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: 1.5
                        anchors.leftMargin: 3
                        anchors.rightMargin: 3
                        height: parent.height * 0.44
                        radius: height / 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.isLight ? 0.72 : 0.34) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: modelData.txt
                        color: isSel ? (root.isLight ? "#0f172a" : "#ffffff") : (root.isLight ? "#475569" : theme.textSub)
                        font.family: theme.fontFamily
                        font.pixelSize: 9
                        font.bold: isSel
                    }

                    MouseArea {
                        id: preMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectPreset(modelData.m, modelData.lbl, modelData.ph)
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Action Controls Row: Start/Pause, Reset, +5m
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                radius: root.widgetTheme === "retro" ? 14 : 8
                color: startMa.containsMouse ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.36) : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.24)
                border.color: root.accentColor
                border.width: 1

                // Aqua Gel Top Specular Cap in Retro
                Rectangle {
                    visible: root.widgetTheme === "retro"
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.topMargin: 1.5
                    anchors.leftMargin: 5
                    anchors.rightMargin: 5
                    height: parent.height * 0.45
                    radius: height / 2
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.55) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.06) }
                    }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 5
                    Text {
                        text: root.isRunning ? "󰏤" : "󰐊"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        color: root.isLight ? "#0f172a" : "#ffffff"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: root.isFinished ? "Restart" : (root.isRunning ? "Pause" : "Start")
                        color: root.isLight ? "#0f172a" : "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: startMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleStartPause()
                }
            }

            Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                radius: root.widgetTheme === "retro" ? 14 : 8
                color: rstMa.containsMouse ? (root.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.14)) : (root.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.06))
                border.color: root.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(255, 255, 255, 0.10)
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "󰑙"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: root.isLight ? "#475569" : theme.textSub
                }

                MouseArea {
                    id: rstMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.resetFocus()
                }
            }

            Rectangle {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 28
                radius: root.widgetTheme === "retro" ? 14 : 8
                color: plusMa.containsMouse ? (root.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.14)) : (root.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.06))
                border.color: root.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(255, 255, 255, 0.10)
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "+5m"
                    color: root.isLight ? "#475569" : theme.textSub
                    font.family: theme.fontFamily
                    font.pixelSize: 9
                    font.bold: true
                }

                MouseArea {
                    id: plusMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.addFiveMin()
                }
            }
        }
    }
}
