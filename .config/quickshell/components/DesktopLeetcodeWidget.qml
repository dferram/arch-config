import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"

Rectangle {
    id: root

    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 224
    implicitHeight: 208
    width: implicitWidth
    height: implicitHeight

    radius: 20
    color: widgetTheme === "glass" ? (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass) : "transparent"
    border.color: widgetTheme === "glass" ? (isLight ? Qt.rgba(1, 1, 1, 0.72) : (hoverArea.containsMouse ? theme.border : theme.borderSubtle)) : "transparent"
    border.width: widgetTheme === "glass" ? 1 : 0
    clip: true

    property string widgetTheme: "dynamic"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
    readonly property bool isRetro: widgetTheme === "retro"

    WidgetThemeBackdrop {
        widgetTheme: root.widgetTheme
        widgetColorMode: root.widgetColorMode
        retroHeaderHeight: 56
        retroHeaderTop: root.isChristmasSeason ? "#3d2028" : (root.isNewYearSeason ? "#4a3a14" : "#4a3621")
        retroHeaderBot: root.isChristmasSeason ? "#221116" : (root.isNewYearSeason ? "#2a200a" : "#291d11")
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

    readonly property string leetcodeSvg: Quickshell.shellPath("icons/leetcode.svg")
    readonly property bool isChristmasSeason: Season.isChristmas
    readonly property bool isNewYearSeason: Season.isNewYear
    readonly property color lcAmber: isChristmasSeason ? "#ef4444" : (isNewYearSeason ? Season.gold : "#ffa116")
    readonly property color easyCol: "#00b8a3"
    readonly property color medCol: "#ffc01e"
    readonly property color hardCol: "#ff375f"

    // State
    property string username: "dferram"
    property int totalSolved: 0
    property int easySolved: 0
    property int mediumSolved: 0
    property int hardSolved: 0
    property int streak: 0
    property int bestStreak: 0
    property bool solvedToday: false
    property string dailyTitle: "Loading daily..."
    property string dailyDifficulty: "Medium"
    property string dailyUrl: "https://leetcode.com/problemset/"
    property bool isLoading: false
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    function difficultyColor(diff) {
        let d = (diff || "").toLowerCase();
        if (d === "easy") return root.easyCol;
        if (d === "hard") return root.hardCol;
        return root.medCol;
    }

    Process {
        id: leetcodeProc
        command: ["python3", Quickshell.shellPath("scripts/leetcode-stats.py"), "get", root.username]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.isLoading = false;
                let txt = text.trim();
                if (!txt || !txt.startsWith("{")) return;
                try {
                    let d = JSON.parse(txt);
                    if (d.error) return;
                    if (d.username) root.username = d.username;
                    if (d.totalSolved !== undefined) root.totalSolved = d.totalSolved;
                    if (d.easySolved !== undefined) root.easySolved = d.easySolved;
                    if (d.mediumSolved !== undefined) root.mediumSolved = d.mediumSolved;
                    if (d.hardSolved !== undefined) root.hardSolved = d.hardSolved;
                    if (d.streak !== undefined) root.streak = d.streak;
                    if (d.bestStreak !== undefined) root.bestStreak = d.bestStreak;
                    if (d.solvedToday !== undefined) root.solvedToday = !!d.solvedToday;
                    if (d.daily) {
                        if (d.daily.title) root.dailyTitle = d.daily.title;
                        if (d.daily.difficulty) root.dailyDifficulty = d.daily.difficulty;
                        if (d.daily.url) root.dailyUrl = d.daily.url;
                    }
                } catch(e) {
                    console.log("Error parsing LeetCode stats JSON:", e);
                }
            }
        }

        onExited: {
            root.isLoading = false;
        }
    }

    function refreshData(force) {
        if (leetcodeProc.running) return;
        root.isLoading = true;
        let action = force ? "fetch" : "get";
        leetcodeProc.command = ["python3", Quickshell.shellPath("scripts/leetcode-stats.py"), action, root.username];
        leetcodeProc.running = true;
    }

    Component.onCompleted: refreshData(false)

    Timer {
        interval: 1800000
        repeat: true
        running: root.isLive
        onTriggered: {
            if (root.isLive) root.refreshData(true);
        }
    }

    function handleDragPress(item, mouse) {
        if (mouse.button !== Qt.LeftButton) return;
        let canvasPt = item.mapToItem(root.wrapper ? root.wrapper.parent : root.parent, mouse.x, mouse.y);
        item.startScreenX = canvasPt.x;
        item.startScreenY = canvasPt.y;
        item.isDragging = false;
    }

    function handleDragMove(item, mouse) {
        if (!item.pressed || (mouse.buttons & Qt.LeftButton) === 0) {
            if (item.isDragging) {
                item.isDragging = false;
                if (root.wrapper) root.wrapper.endDrag();
            }
            return;
        }
        let canvasPt = item.mapToItem(root.wrapper ? root.wrapper.parent : root.parent, mouse.x, mouse.y);
        let dx = canvasPt.x - item.startScreenX;
        let dy = canvasPt.y - item.startScreenY;
        if (!item.isDragging && Math.hypot(dx, dy) > 4) {
            item.isDragging = true;
            if (root.wrapper) root.wrapper.startDrag(mouse.x, mouse.y);
        }
        if (item.isDragging && root.wrapper) {
            root.wrapper.updateDrag(dx, dy);
        }
    }

    function handleDragEnd(item) {
        if (item.isDragging) {
            item.isDragging = false;
            if (root.wrapper) root.wrapper.endDrag();
        }
    }

    // Drag, right-click menu, and click-to-refresh MouseArea (Sonoma grid integration)
    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: isDragging ? Qt.ClosedHandCursor : (containsMouse ? Qt.PointingHandCursor : Qt.ArrowCursor)
        acceptedButtons: Qt.LeftButton

        property real startScreenX: 0
        property real startScreenY: 0
        property bool isDragging: false

        onPressed: (mouse) => root.handleDragPress(hoverArea, mouse)
        onPositionChanged: (mouse) => root.handleDragMove(hoverArea, mouse)
        onReleased: root.handleDragEnd(hoverArea)
        onCanceled: root.handleDragEnd(hoverArea)

        onClicked: (mouse) => {
            if (mouse.button !== Qt.LeftButton || isDragging) return;
            if (root.wrapper && root.wrapper.overlay && root.wrapper.overlay.showGridGuide) return;
            root.refreshData(true);
        }
    }

    // Subtle December snowfall behind LeetCode content (starts below header)
    Canvas {
        id: lcSnowCanvas
        anchors.fill: parent
        anchors.topMargin: root.isRetro ? 56 : 0
        visible: root.isChristmasSeason
        z: 0
        property var flakes: []

        function initFlakes() {
            let arr = [];
            for (let i = 0; i < 18; i++) {
                arr.push({
                    x: Math.random() * Math.max(1, width),
                    y: Math.random() * Math.max(1, height),
                    r: 0.8 + Math.random() * 1.4,
                    vy: 0.22 + Math.random() * 0.34,
                    vx: (Math.random() - 0.5) * 0.18,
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
            if (width <= 0 || height <= 0) return;

            let driftGrad = ctx.createLinearGradient(0, height - 10, 0, height);
            driftGrad.addColorStop(0.0, "rgba(235, 245, 255, 0.20)");
            driftGrad.addColorStop(1.0, "rgba(235, 245, 255, 0.03)");
            ctx.beginPath();
            ctx.moveTo(0, height);
            for (let x = 0; x <= width; x += 8) {
                let wy = height - 4.0 + Math.sin(x * 0.05) * 1.8 + Math.cos(x * 0.025) * 1.0;
                ctx.lineTo(x, wy);
            }
            ctx.lineTo(width, height);
            ctx.closePath();
            ctx.fillStyle = driftGrad;
            ctx.fill();

            for (let i = 0; i < flakes.length; i++) {
                let f = flakes[i];
                ctx.beginPath();
                ctx.arc(f.x, f.y, f.r * 2.0, 0, Math.PI * 2);
                ctx.fillStyle = "rgba(235, 245, 255, " + (f.alpha * 0.25) + ")";
                ctx.fill();
                ctx.beginPath();
                ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
                ctx.fillStyle = "rgba(235, 245, 255, " + f.alpha + ")";
                ctx.fill();
            }
        }

        Timer {
            interval: 120
            repeat: true
            running: root.isLive && root.isChristmasSeason && lcSnowCanvas.visible
            onTriggered: {
                if (lcSnowCanvas.flakes.length === 0) lcSnowCanvas.initFlakes();
                let list = lcSnowCanvas.flakes;
                for (let i = 0; i < list.length; i++) {
                    let f = list[i];
                    f.y += f.vy * 2.4;
                    f.x += f.vx * 2.4;
                    if (f.y > lcSnowCanvas.height + 4) {
                        f.y = -4;
                        f.x = Math.random() * lcSnowCanvas.width;
                    }
                    if (f.x < -4) f.x = lcSnowCanvas.width + 4;
                    if (f.x > lcSnowCanvas.width + 4) f.x = -4;
                }
                lcSnowCanvas.requestPaint();
            }
        }
    }

    // New Year golden glitter, in place of the snow
    GoldGlitter {
        anchors.fill: parent
        anchors.topMargin: root.isRetro ? 56 : 0
        visible: root.isNewYearSeason
        live: root.isLive && root.isNewYearSeason
        z: 0
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 13
        anchors.bottomMargin: 12
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 7

        // =====================================================================
        // HEADER: LeetCode Logo, Username & Solved-Today Status Pill
        // =====================================================================
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            spacing: 9

            // LeetCode Icon squircle (iOS 6 glossy app icon in Retro)
            Rectangle {
                Layout.preferredWidth: 38
                Layout.preferredHeight: 38
                radius: 10
                color: root.isRetro
                    ? "#78350f"
                    : (iconMa.containsMouse
                        ? (root.isChristmasSeason ? Qt.rgba(239/255, 68/255, 68/255, 0.20) : (root.isNewYearSeason ? Qt.rgba(245/255, 197/255, 66/255, 0.20) : Qt.rgba(255, 161, 22, 0.18)))
                        : (root.isChristmasSeason ? Qt.rgba(239/255, 68/255, 68/255, 0.10) : (root.isNewYearSeason ? Qt.rgba(245/255, 197/255, 66/255, 0.10) : Qt.rgba(255, 255, 255, 0.08))))
                border.color: iconMa.containsMouse
                    ? root.lcAmber
                    : (root.isRetro ? Qt.rgba(0, 0, 0, 0.55) : (root.isChristmasSeason ? Qt.rgba(239/255, 68/255, 68/255, 0.34) : (root.isNewYearSeason ? Qt.rgba(245/255, 197/255, 66/255, 0.34) : Qt.rgba(255, 255, 255, 0.16))))
                border.width: 1

                Rectangle {
                    visible: root.isRetro
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#78350f" }
                        GradientStop { position: 1.0; color: "#291507" }
                    }
                }

                Rectangle {
                    visible: root.isRetro
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.margins: 1.5
                    height: parent.height * 0.45
                    radius: 8.5
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.42) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                    }
                }

                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 140 } }

                Image {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    source: root.leetcodeSvg
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                // Vector Santa hat worn on top of the LeetCode logo in December
                Canvas {
                    visible: root.isChristmasSeason
                    width: 26
                    height: 22
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: 3
                    anchors.top: parent.top
                    anchors.topMargin: -5
                    rotation: 8
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);

                        ctx.beginPath();
                        ctx.moveTo(4.0, 14.5);
                        ctx.bezierCurveTo(4.5, 5.5, 11.5, 1.8, 17.5, 4.2);
                        ctx.bezierCurveTo(21.5, 5.8, 23.2, 8.8, 22.4, 11.8);
                        ctx.lineTo(19.2, 11.2);
                        ctx.bezierCurveTo(18.8, 9.2, 17.6, 8.6, 17.2, 14.5);
                        ctx.closePath();
                        ctx.fillStyle = "#dc2626";
                        ctx.fill();

                        ctx.beginPath();
                        ctx.moveTo(4.0, 14.5);
                        ctx.quadraticCurveTo(10.6, 11.8, 17.2, 14.5);
                        ctx.lineTo(17.2, 12.4);
                        ctx.quadraticCurveTo(10.6, 10.2, 4.2, 12.4);
                        ctx.closePath();
                        ctx.fillStyle = "#991b1b";
                        ctx.fill();

                        ctx.beginPath();
                        ctx.moveTo(7.2, 8.8);
                        ctx.quadraticCurveTo(10.2, 4.2, 14.8, 5.2);
                        ctx.quadraticCurveTo(11.4, 6.8, 8.8, 9.8);
                        ctx.closePath();
                        ctx.fillStyle = "#ef4444";
                        ctx.fill();

                        ctx.beginPath();
                        ctx.moveTo(3.2, 14.0);
                        ctx.quadraticCurveTo(10.6, 11.6, 18.0, 14.0);
                        ctx.bezierCurveTo(19.2, 14.4, 19.2, 18.0, 17.8, 18.4);
                        ctx.quadraticCurveTo(10.6, 16.4, 3.4, 18.4);
                        ctx.bezierCurveTo(2.0, 18.0, 2.0, 14.4, 3.2, 14.0);
                        ctx.closePath();
                        ctx.fillStyle = "#f8fafc";
                        ctx.fill();

                        ctx.beginPath();
                        ctx.moveTo(3.4, 18.4);
                        ctx.quadraticCurveTo(10.6, 16.4, 17.8, 18.4);
                        ctx.quadraticCurveTo(10.6, 17.3, 3.4, 18.4);
                        ctx.closePath();
                        ctx.fillStyle = "#cbd5e1";
                        ctx.fill();

                        ctx.beginPath();
                        ctx.arc(21.6, 12.2, 3.0, 0, Math.PI * 2);
                        ctx.fillStyle = "#cbd5e1";
                        ctx.fill();
                        ctx.beginPath();
                        ctx.arc(21.3, 11.8, 2.6, 0, Math.PI * 2);
                        ctx.fillStyle = "#ffffff";
                        ctx.fill();
                    }
                }

                MouseArea {
                    id: iconMa
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton
                    cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    property real startScreenX: 0
                    property real startScreenY: 0
                    property bool isDragging: false
                    onPressed: (mouse) => root.handleDragPress(iconMa, mouse)
                    onPositionChanged: (mouse) => root.handleDragMove(iconMa, mouse)
                    onReleased: root.handleDragEnd(iconMa)
                    onCanceled: root.handleDragEnd(iconMa)
                    onClicked: (mouse) => {
                        if (mouse.button !== Qt.LeftButton || isDragging) return;
                        Quickshell.execDetached(["xdg-open", "https://leetcode.com/u/" + root.username]);
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                RowLayout {
                    spacing: 5
                    Text {
                        text: "@" + root.username
                        color: root.widgetTheme === "retro" ? "#ffffff" : (root.isLight ? "#0f172a" : "#ffffff")
                        font.family: "sans-serif"
                        font.pixelSize: 12
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        visible: root.isLoading
                        Layout.preferredWidth: 6
                        Layout.preferredHeight: 6
                        radius: 3
                        color: root.lcAmber

                        SequentialAnimation on opacity {
                            running: root.isLoading
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.25; to: 1.0; duration: 400 }
                            NumberAnimation { from: 1.0; to: 0.25; duration: 400 }
                        }
                    }
                }

                Text {
                    text: root.streak > 0 ? (root.streak + "d streak") : (root.bestStreak > 0 ? ("0d · best " + root.bestStreak + "d") : "0d streak")
                    color: root.widgetTheme === "retro" ? Qt.rgba(1, 1, 1, 0.88) : (root.streak > 0 ? root.lcAmber : theme.textDim)
                    font.family: "sans-serif"
                    font.pixelSize: 10
                    font.bold: true
                }
            }
        }

        // Hairline Divider
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Qt.rgba(255, 255, 255, 0.07)
        }

        // =====================================================================
        // TOTAL SOLVED HERO ROW
        // =====================================================================
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            spacing: 6

            Text {
                text: String(root.totalSolved)
                color: root.isLight ? "#0f172a" : "#ffffff"
                font.family: "sans-serif"
                font.pixelSize: 24
                font.bold: true
            }

            Text {
                text: "solved"
                color: root.lcAmber
                font.family: "sans-serif"
                font.pixelSize: 11
                font.bold: true
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: 4
            }

            Item { Layout.fillWidth: true }

            Text {
                text: "LeetCode"
                color: root.isLight ? "#475569" : theme.textDim
                font.family: "sans-serif"
                font.pixelSize: 9
                font.bold: true
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: 4
            }
        }

        // =====================================================================
        // EASY / MEDIUM / HARD THREE SMALL COLUMNS (NO BARS)
        // =====================================================================
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            spacing: 6

            Repeater {
                model: [
                    { "label": "Easy", "count": root.easySolved, "col": root.easyCol },
                    { "label": "Medium", "count": root.mediumSolved, "col": root.medCol },
                    { "label": "Hard", "count": root.hardSolved, "col": root.hardCol }
                ]

                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: root.isRetro ? 6 : 8
                    color: root.isRetro
                        ? (root.isLight ? "#e2e8f0" : "#0b111a")
                        : (root.isLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(255, 255, 255, 0.04))
                    border.color: root.isRetro
                        ? (root.isLight ? "#94a3b8" : "#334155")
                        : (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(255, 255, 255, 0.08))
                    border.width: root.isRetro ? 1.2 : 1

                    Rectangle {
                        visible: root.isRetro
                        anchors.fill: parent
                        radius: parent.radius
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: root.isLight ? "#c4cddb" : "#090e15" }
                            GradientStop { position: 1.0; color: root.isLight ? "#dce3ec" : "#151f2d" }
                        }
                    }

                    // Bottom bevel highlight on recessed well (Retro)
                    Rectangle {
                        visible: root.isRetro
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottomMargin: -1
                        height: 1
                        color: root.isLight ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.12)
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 1

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: String(modelData.count)
                            color: modelData.col
                            font.family: "sans-serif"
                            font.pixelSize: 14
                            font.bold: true
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.label
                            color: root.isLight ? "#475569" : theme.textDim
                            font.family: "sans-serif"
                            font.pixelSize: 8
                            font.bold: true
                        }
                    }
                }
            }
        }

        // =====================================================================
        // DAILY PROBLEM CARD (click opens in browser)
        // =====================================================================
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 40
            radius: root.isRetro ? 7 : 9
            color: dailyMa.containsMouse
                ? Qt.rgba(255, 161, 22, 0.14)
                : (root.isRetro ? (root.isLight ? "#e2e8f0" : "#0b111a") : (root.isLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(255, 255, 255, 0.04)))
            border.color: dailyMa.containsMouse ? root.lcAmber : (root.isRetro ? (root.isLight ? "#94a3b8" : "#475569") : Qt.rgba(255, 161, 22, 0.25))
            border.width: root.isRetro ? 1.2 : 1

            Rectangle {
                visible: root.isRetro && !dailyMa.containsMouse
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.isLight ? "#c4cddb" : "#090e15" }
                    GradientStop { position: 1.0; color: root.isLight ? "#dce3ec" : "#151f2d" }
                }
            }

            Behavior on color { ColorAnimation { duration: 140 } }
            Behavior on border.color { ColorAnimation { duration: 140 } }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                anchors.topMargin: 6
                anchors.bottomMargin: 6
                spacing: 2

                Text {
                    text: "DAILY"
                    color: root.lcAmber
                    font.family: "sans-serif"
                    font.pixelSize: 7
                    font.bold: true
                    font.letterSpacing: 0.6
                }

                Text {
                    Layout.fillWidth: true
                    text: root.dailyTitle
                    color: root.isLight ? "#0f172a" : "#ffffff"
                    font.family: "sans-serif"
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                id: dailyMa
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                property real startScreenX: 0
                property real startScreenY: 0
                property bool isDragging: false
                onPressed: (mouse) => root.handleDragPress(dailyMa, mouse)
                onPositionChanged: (mouse) => root.handleDragMove(dailyMa, mouse)
                onReleased: root.handleDragEnd(dailyMa)
                onCanceled: root.handleDragEnd(dailyMa)
                onClicked: (mouse) => {
                    if (mouse.button !== Qt.LeftButton || isDragging) return;
                    Quickshell.execDetached(["xdg-open", root.dailyUrl]);
                }
            }
        }
    }
}
