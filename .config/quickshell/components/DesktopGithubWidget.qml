import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "../theme"

Rectangle {
    id: root

    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 480
    implicitHeight: 230

    radius: 20
    // Glass | Dynamic (Wallpaper Color) | Retro (Mac OS X Dashboard)
    color: widgetTheme === "glass" ? (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass) : "transparent"
    border.color: widgetTheme === "glass" ? (isLight ? Qt.rgba(1, 1, 1, 0.72) : theme.borderSubtle) : "transparent"
    border.width: widgetTheme === "glass" ? 1 : 0
    clip: true

    property string widgetTheme: "dynamic"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
    readonly property bool isRetro: widgetTheme === "retro"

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
    readonly property string githubSvg: Quickshell.shellPath("icons/github.svg")
    readonly property bool isChristmasSeason: Season.isChristmas
    readonly property bool isNewYearSeason: Season.isNewYear

    // State
    property string username: "dferram"
    property int currentYear: 2026
    property string displayName: "Fernando Ramírez"
    property int totalContributions: 0
    property int currentMonthCount: 0
    property string currentMonthName: Qt.formatDate(new Date(), "MMM").toUpperCase()
    property var monthlyTotals: []
    property int maxMonthTotal: 1
    property var monthsData: []
    property var daysData: []
    property int totalCols: 53
    property string lastUpdated: ""
    property bool isLoading: false

    // Hover state for interactive inspection
    property var hoveredDay: null
    property var hoveredMonth: null
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    function recomputeInsights(days) {
        if (!days || days.length === 0) return;
        const mNames = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        let mSums = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        let mHasPast = [false, false, false, false, false, false, false, false, false, false, false, false];
        let curMonth = new Date().getMonth() + 1;

        for (let i = 0; i < days.length; i++) {
            let d = days[i];
            if (d.isFuture) continue;
            if (d.isToday) {
                curMonth = d.month || curMonth;
            }
            let mi = (d.month || 1) - 1;
            if (mi >= 0 && mi < 12) {
                mSums[mi] += (d.count || 0);
                mHasPast[mi] = true;
            }
        }

        let maxM = 1;
        let mArr = [];
        for (let m = 0; m < 12; m++) {
            if (mSums[m] > maxM) maxM = mSums[m];
            mArr.push({
                name: mNames[m],
                total: mSums[m],
                isCurrent: (m + 1) === curMonth,
                isFuture: !mHasPast[m]
            });
        }

        root.currentMonthCount = mSums[Math.max(0, curMonth - 1)] || 0;
        root.currentMonthName = mNames[Math.max(0, curMonth - 1)].toUpperCase();
        root.maxMonthTotal = maxM;
        root.monthlyTotals = mArr;
    }

    // Cascade entrance wave animation
    property real animPhase: 0.0

    NumberAnimation {
        id: cascadeAnim
        target: root
        property: "animPhase"
        from: 0.0
        to: 56.0
        duration: 900
        easing.type: Easing.OutCubic
    }

    // Gentle Christmas tree lights twinkle phase & position shift (single shared driver)
    property real twinklePhase: 0.0
    property int lightStep: 0
    property int _twinkleTicks: 0

    Timer {
        id: twinkleAnim
        interval: 220
        repeat: true
        running: root.isLive && (root.isChristmasSeason || root.isNewYearSeason)
        onTriggered: {
            root.twinklePhase = (root.twinklePhase + (Math.PI * 2) * (220 / 4200)) % (Math.PI * 2);
            root._twinkleTicks = (root._twinkleTicks + 1) % 7;
            if (root._twinkleTicks === 0) root.lightStep = (root.lightStep + 1) % 12;
        }
    }

    // Authentic GitHub Dark Mode Contribution Shades (fresh evergreen pine + ruby red & warm gold ornaments)
    readonly property color colLevel0: Qt.rgba(1, 1, 1, 0.05)
    readonly property color colLevel1: root.isChristmasSeason ? "#144524" : (root.isNewYearSeason ? Season.goldDim : "#0e4429")
    readonly property color colLevel2: root.isChristmasSeason ? "#1d6b34" : (root.isNewYearSeason ? "#8a6914" : "#006d32")
    readonly property color colLevel3: root.isChristmasSeason ? "#2a9147" : (root.isNewYearSeason ? "#c9971c" : "#26a641")
    readonly property color colLevel4: root.isChristmasSeason ? "#b91c1c" : (root.isNewYearSeason ? Season.gold : "#39d353")
    readonly property color colFuture: Qt.rgba(1, 1, 1, 0.02)
    readonly property color accentMain: root.isChristmasSeason ? "#22c55e" : (root.isNewYearSeason ? Season.gold : "#30d158")
    readonly property color accentFestiveRed: "#b91c1c"
    readonly property color accentFestiveRedSoft: "#dc2626"

    function getColorForLevel(level, isFuture) {
        if (isFuture) return root.colFuture;
        switch (level) {
            case 1: return root.colLevel1;
            case 2: return root.colLevel2;
            case 3: return root.colLevel3;
            case 4: return root.colLevel4;
            default: return root.colLevel0;
        }
    }

    // Refresh process
    Process {
        id: githubProc
        command: ["python3", Quickshell.shellPath("scripts/github-contributions.py"), "get", root.username, String(root.currentYear)]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.isLoading = false;
                let txt = text.trim();
                if (!txt || !txt.startsWith("{")) return;
                try {
                    let d = JSON.parse(txt);
                    if (d.username) root.username = d.username;
                    if (d.name) root.displayName = d.name;
                    if (d.total !== undefined) root.totalContributions = d.total;
                    if (d.months) root.monthsData = d.months;
                    if (d.totalCols) root.totalCols = d.totalCols;
                    if (d.updatedAt) root.lastUpdated = d.updatedAt;
                    if (d.days && d.days.length > 0) {
                        root.daysData = d.days;
                        root.recomputeInsights(d.days);
                        root.animPhase = 0.0;
                        cascadeAnim.restart();
                    }
                } catch(e) {
                    console.log("Error parsing GitHub contributions JSON:", e);
                }
            }
        }

        onExited: {
            root.isLoading = false;
        }
    }

    function refreshData(force) {
        root.isLoading = true;
        let action = force ? "fetch" : "get";
        githubProc.command = ["python3", Quickshell.shellPath("scripts/github-contributions.py"), action, root.username, String(root.currentYear)];
        githubProc.running = true;
    }

    Component.onCompleted: {
        refreshData(false);
    }

    Timer {
        interval: 1800000
        repeat: true
        running: root.isLive
        onTriggered: {
            if (root.isLive) root.refreshData(true);
        }
    }

    WidgetThemeBackdrop {
        widgetTheme: root.widgetTheme
        widgetColorMode: root.widgetColorMode
        retroHeaderHeight: 62
        retroHeaderTop: root.isChristmasSeason ? "#1e3a2f" : (root.isNewYearSeason ? "#4a3a14" : "#3b5978")
        retroHeaderBot: root.isChristmasSeason ? "#10211a" : (root.isNewYearSeason ? "#2a200a" : "#1e324a")
    }

    // Gentle December snowfall over solid glass background (non-interactive, behind content)
    Item {
        id: christmasBackdrop
        anchors.fill: parent
        visible: root.isChristmasSeason
        z: 0

        // Falling snowflakes
        Canvas {
            id: snowCanvas
            anchors.fill: parent
            property var flakes: []

            function initFlakes() {
                let arr = [];
                for (let i = 0; i < 36; i++) {
                    arr.push({
                        x: Math.random() * Math.max(1, width),
                        y: Math.random() * Math.max(1, height),
                        r: 0.8 + Math.random() * 1.6,
                        vy: 0.24 + Math.random() * 0.38,
                        vx: (Math.random() - 0.5) * 0.20,
                        alpha: 0.16 + Math.random() * 0.28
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
                interval: 120
                repeat: true
                running: root.isLive && root.isChristmasSeason && snowCanvas.visible
                onTriggered: {
                    if (snowCanvas.flakes.length === 0) snowCanvas.initFlakes();
                    let list = snowCanvas.flakes;
                    for (let i = 0; i < list.length; i++) {
                        let f = list[i];
                        f.y += f.vy * 2.4;
                        f.x += f.vx * 2.4;
                        if (f.y > snowCanvas.height + 4) {
                            f.y = -4;
                            f.x = Math.random() * snowCanvas.width;
                        }
                        if (f.x < -4) f.x = snowCanvas.width + 4;
                        if (f.x > snowCanvas.width + 4) f.x = -4;
                    }
                    snowCanvas.requestPaint();
                }
            }
        }
    }

    // New Year golden glitter, in place of the snow
    GoldGlitter {
        anchors.fill: parent
        visible: root.isNewYearSeason
        live: root.isLive && root.isNewYearSeason
        z: 0
    }

    // Drag, right-click menu, and click-to-refresh MouseArea
    MouseArea {
        id: bgMouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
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
            root.refreshData(true);
        }
    }

    // Content container filling the card with balanced margins
    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 13
        anchors.bottomMargin: 12
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 8

        // =====================================================================
        // HEADER: GitHub Logo, User & Two Elegant Stat Tiles (NO EMOJIS)
        // =====================================================================
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            spacing: 10

            // GitHub Icon squircle (iOS 6 glossy app icon in Retro)
            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: 10
                color: root.isRetro
                    ? "#1e293b"
                    : (root.isLight
                        ? (root.isChristmasSeason ? Qt.rgba(0.94, 0.27, 0.27, 0.12) : (root.isNewYearSeason ? Qt.rgba(245/255, 197/255, 66/255, 0.12) : Qt.rgba(0, 0, 0, 0.05)))
                        : (root.isChristmasSeason ? Qt.rgba(0.94, 0.27, 0.27, 0.10) : (root.isNewYearSeason ? Qt.rgba(245/255, 197/255, 66/255, 0.10) : Qt.rgba(255, 255, 255, 0.08))))
                border.color: root.isRetro
                    ? Qt.rgba(0, 0, 0, 0.55)
                    : (root.isLight
                        ? (root.isChristmasSeason ? Qt.rgba(0.94, 0.27, 0.27, 0.32) : (root.isNewYearSeason ? Qt.rgba(245/255, 197/255, 66/255, 0.32) : Qt.rgba(0, 0, 0, 0.12)))
                        : (root.isChristmasSeason ? Qt.rgba(0.94, 0.27, 0.27, 0.32) : (root.isNewYearSeason ? Qt.rgba(245/255, 197/255, 66/255, 0.32) : Qt.rgba(255, 255, 255, 0.16))))
                border.width: 1

                Rectangle {
                    visible: root.isRetro
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#475569" }
                        GradientStop { position: 1.0; color: "#0f172a" }
                    }
                }

                Image {
                    id: ghHeaderIcon
                    anchors.centerIn: parent
                    width: 22
                    height: 22
                    source: root.githubSvg
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                ColorOverlay {
                    anchors.fill: ghHeaderIcon
                    source: ghHeaderIcon
                    color: "#0f172a"
                    visible: !root.isRetro && root.isLight
                }

                // iOS 6 glossy top cap in Retro
                Rectangle {
                    visible: root.isRetro
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.margins: 1.5
                    height: parent.height * 0.45
                    radius: 8.5
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.45) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                    }
                }

                // Detailed vector Santa hat worn on top of the GitHub logo in December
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

                        // 1. Red hat body with drooping tip to the right
                        ctx.beginPath();
                        ctx.moveTo(4.0, 14.5);
                        ctx.bezierCurveTo(4.5, 5.5, 11.5, 1.8, 17.5, 4.2);
                        ctx.bezierCurveTo(21.5, 5.8, 23.2, 8.8, 22.4, 11.8);
                        ctx.lineTo(19.2, 11.2);
                        ctx.bezierCurveTo(18.8, 9.2, 17.6, 8.6, 17.2, 14.5);
                        ctx.closePath();
                        ctx.fillStyle = "#dc2626";
                        ctx.fill();

                        // Darker red fold/shadow above the brim
                        ctx.beginPath();
                        ctx.moveTo(4.0, 14.5);
                        ctx.quadraticCurveTo(10.6, 11.8, 17.2, 14.5);
                        ctx.lineTo(17.2, 12.4);
                        ctx.quadraticCurveTo(10.6, 10.2, 4.2, 12.4);
                        ctx.closePath();
                        ctx.fillStyle = "#991b1b";
                        ctx.fill();

                        // Brighter red highlight on the dome
                        ctx.beginPath();
                        ctx.moveTo(7.2, 8.8);
                        ctx.quadraticCurveTo(10.2, 4.2, 14.8, 5.2);
                        ctx.quadraticCurveTo(11.4, 6.8, 8.8, 9.8);
                        ctx.closePath();
                        ctx.fillStyle = "#ef4444";
                        ctx.fill();

                        // 2. Thick curved white fur brim (base + shadow + highlight)
                        ctx.beginPath();
                        ctx.moveTo(3.2, 14.0);
                        ctx.quadraticCurveTo(10.6, 11.6, 18.0, 14.0);
                        ctx.bezierCurveTo(19.2, 14.4, 19.2, 18.0, 17.8, 18.4);
                        ctx.quadraticCurveTo(10.6, 16.4, 3.4, 18.4);
                        ctx.bezierCurveTo(2.0, 18.0, 2.0, 14.4, 3.2, 14.0);
                        ctx.closePath();
                        ctx.fillStyle = "#f8fafc";
                        ctx.fill();

                        // Soft shadow along bottom of white brim
                        ctx.beginPath();
                        ctx.moveTo(3.4, 18.4);
                        ctx.quadraticCurveTo(10.6, 16.4, 17.8, 18.4);
                        ctx.quadraticCurveTo(10.6, 17.3, 3.4, 18.4);
                        ctx.closePath();
                        ctx.fillStyle = "#cbd5e1";
                        ctx.fill();

                        // 3. White pom-pom at the drooping tip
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
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["xdg-open", "https://github.com/" + root.username])
                }
            }

            // User Info & Large Commit Count
            ColumnLayout {
                spacing: 2

                RowLayout {
                    spacing: 6
                    Text {
                        text: "@" + root.username
                        color: root.widgetTheme === "retro" ? "#ffffff" : (root.isLight ? "#0f172a" : "#ffffff")
                        font.family: "sans-serif"
                        font.pixelSize: 14
                        font.bold: true
                    }

                    Rectangle {
                        Layout.preferredHeight: 16
                        Layout.preferredWidth: yearBadgeText.implicitWidth + 10
                        radius: 4
                        color: root.isRetro ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(255, 255, 255, 0.10)

                        Text {
                            id: yearBadgeText
                            anchors.centerIn: parent
                            text: String(root.currentYear)
                            color: "#ffffff"
                            font.family: "sans-serif"
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }

                    // Subtle sync indicator while refreshing
                    Rectangle {
                        visible: root.isLoading
                        Layout.preferredWidth: 6
                        Layout.preferredHeight: 6
                        radius: 3
                        color: root.accentMain

                        SequentialAnimation on opacity {
                            running: root.isLive && root.isLoading
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.25; to: 1.0; duration: 400 }
                            NumberAnimation { from: 1.0; to: 0.25; duration: 400 }
                        }
                    }
                }

                Text {
                    text: root.totalContributions.toLocaleString() + " contributions"
                    color: Qt.rgba(1, 1, 1, 0.92)
                    font.family: "sans-serif"
                    font.pixelSize: 12
                    font.bold: true
                }
            }

            // Explicit spacer to push month pill to the right edge
            Item {
                Layout.fillWidth: true
            }

            // Current Month Contributions pill
            Rectangle {
                Layout.preferredWidth: 74
                Layout.preferredHeight: 40
                radius: root.isRetro ? 7 : 9
                color: root.isRetro ? (root.isLight ? "#e2e8f0" : "#0b111a") : Qt.rgba(255, 255, 255, 0.05)
                border.color: root.isRetro
                    ? (root.isLight ? "#94a3b8" : "#475569")
                    : (root.isChristmasSeason ? Qt.rgba(239, 68, 68, 0.42) : (root.isNewYearSeason ? Qt.rgba(245/255, 197/255, 66/255, 0.42) : Qt.rgba(255, 255, 255, 0.16)))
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

                Column {
                    anchors.centerIn: parent
                    spacing: 1

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: String(root.currentMonthCount)
                        color: root.isLight && root.isRetro ? "#0f172a" : "#ffffff"
                        font.family: "sans-serif"
                        font.pixelSize: 15
                        font.bold: true
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.currentMonthName
                        color: root.isLight ? "#475569" : (root.isRetro ? "#cbd5e1" : theme.textDim)
                        font.family: "sans-serif"
                        font.pixelSize: 8
                        font.bold: true
                    }
                }
            }
        }

        // Elegant Hairline Divider
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(255, 255, 255, 0.07)
        }

        // =====================================================================
        // GREEN WALL MATRIX: PERFECT 1:1 SQUARES (NEVER STRETCHED)
        // =====================================================================
        Item {
            id: matrixArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 72

            readonly property real dayLabelWidth: 10
            readonly property real labelSpacing: 4
            readonly property real headerH: 15
            readonly property real availableWidth: Math.max(100, matrixArea.width - dayLabelWidth - labelSpacing)
            readonly property real availableHeight: Math.max(40, matrixArea.height - headerH)
            readonly property int numCols: Math.max(53, root.totalCols)
            readonly property real cellGap: 1.5
            // Pure 1:1 Square Size: as large as width & height allow
            readonly property real widthCell: (availableWidth - (numCols - 1) * cellGap) / numCols
            readonly property real heightCell: (availableHeight - 6 * cellGap) / 7
            readonly property real cellSize: Math.max(4.0, Math.min(widthCell, heightCell))
            readonly property real totalGridW: numCols * cellSize + (numCols - 1) * cellGap
            readonly property real totalGridH: 7 * cellSize + 6 * cellGap
            readonly property real startX: dayLabelWidth + labelSpacing + Math.max(0, (availableWidth - totalGridW) / 2)
            readonly property real startY: Math.max(0, (matrixArea.height - (headerH + totalGridH)) / 2)

            // Month Labels Header
            Item {
                id: monthHeadersContainer
                x: matrixArea.startX
                y: matrixArea.startY
                width: matrixArea.totalGridW
                height: 12

                Repeater {
                    model: root.monthsData
                    delegate: Text {
                        required property var modelData
                        x: modelData.col * (matrixArea.cellSize + matrixArea.cellGap)
                        y: 0
                        text: modelData.name
                        color: root.isLight ? "#475569" : theme.textDim
                        font.family: "sans-serif"
                        font.pixelSize: 9
                        font.bold: true
                    }
                }
            }

            // Weekday Labels ("M", "W", "F")
            Item {
                id: dayLabelsContainer
                x: 0
                y: matrixArea.startY + matrixArea.headerH
                width: matrixArea.dayLabelWidth
                height: matrixArea.totalGridH

                Repeater {
                    model: [
                        { "name": "M", "row": 1 },
                        { "name": "W", "row": 3 },
                        { "name": "F", "row": 5 }
                    ]
                    delegate: Text {
                        required property var modelData
                        x: 0
                        y: modelData.row * (matrixArea.cellSize + matrixArea.cellGap) + (matrixArea.cellSize - 8) / 2
                        text: modelData.name
                        color: root.isLight ? "#475569" : theme.textDim
                        font.family: "sans-serif"
                        font.pixelSize: 8
                        font.bold: true
                    }
                }
            }

            // 53x7 Grid of Contributions (1:1 SQUARES)
            Item {
                id: daysContainer
                x: matrixArea.startX
                y: matrixArea.startY + matrixArea.headerH
                width: matrixArea.totalGridW
                height: matrixArea.totalGridH

                Repeater {
                    model: root.daysData

                    delegate: Item {
                        id: cellItem
                        required property var modelData

                        readonly property int col: modelData.col
                        readonly property int row: modelData.row
                        readonly property int level: modelData.level
                        readonly property int count: modelData.count
                        readonly property bool isToday: !!modelData.isToday
                        readonly property bool isFuture: !!modelData.isFuture
                        readonly property string dayDate: modelData.date
                        readonly property string dayLabel: modelData.label

                        x: col * (matrixArea.cellSize + matrixArea.cellGap)
                        y: row * (matrixArea.cellSize + matrixArea.cellGap)
                        // Exact square dimensions
                        width: matrixArea.cellSize
                        height: matrixArea.cellSize

                        // Cascade entrance wave animation
                        readonly property real cellProgress: Math.max(0.0, Math.min(1.0, (root.animPhase - col) / 2.0))
                        opacity: cellProgress
                        scale: 0.3 + 0.7 * cellProgress

                        z: cellMouseArea.containsMouse ? 20 : (isToday ? 10 : 1)

                        // 1:1 Square
                        Rectangle {
                            id: square
                            anchors.centerIn: parent
                            width: cellMouseArea.containsMouse ? parent.width + 3 : parent.width
                            height: cellMouseArea.containsMouse ? parent.height + 3 : parent.height
                            radius: 1.4

                            readonly property bool isActiveDot: (root.isChristmasSeason || root.isNewYearSeason) && !cellItem.isFuture && cellItem.level >= 1
                            readonly property int ornamentSeed: (cellItem.col * 7 + cellItem.row * 11 + root.lightStep * 5) % 12
                            readonly property bool isGoldOrnament: isActiveDot && (
                                (cellItem.level === 4 && (ornamentSeed === 0 || ornamentSeed === 3 || ornamentSeed === 6 || ornamentSeed === 9)) ||
                                (cellItem.level === 3 && ((cellItem.col * 5 + cellItem.row * 13 + root.lightStep * 3) % 11 === 0))
                            )
                            readonly property bool isRedOrnament: isActiveDot && (
                                (cellItem.level === 4 && !isGoldOrnament) ||
                                (cellItem.level === 3 && !isGoldOrnament && ((cellItem.col * 11 + cellItem.row * 7 + root.lightStep * 5) % 13 === 0))
                            )
                            readonly property bool isOrnament: isGoldOrnament || isRedOrnament
                            readonly property real twinkleWave: isActiveDot
                                ? Math.max(0.0, Math.sin(root.twinklePhase + ((cellItem.col * 13 + cellItem.row * 29) % 19) * 0.33))
                                : 0.0
                            readonly property real lightIntensity: isOrnament
                                ? Math.pow(twinkleWave, 2) * 0.68
                                : (isActiveDot ? Math.pow(twinkleWave, 6) * 0.55 : 0.0)

                            // New Year reuses both ornament slots with champagne, warm white and gold bulbs
                            color: isGoldOrnament
                                ? (root.isNewYearSeason ? Season.goldBright : "#facc15")
                                : (isRedOrnament
                                    ? (root.isNewYearSeason ? (ornamentSeed % 2 === 0 ? "#fff4d6" : Season.gold) : root.colLevel4)
                                    : root.getColorForLevel(cellItem.level, cellItem.isFuture))
                            opacity: isOrnament ? (0.88 + 0.12 * twinkleWave) : 1.0
                            border.width: (cellMouseArea.containsMouse || cellItem.isToday) ? 1.2 : (square.lightIntensity > 0.25 ? 0.7 : (cellItem.isFuture ? 0.6 : (root.isRetro ? 0.5 : 0)))
                            border.color: cellMouseArea.containsMouse
                                ? "#ffffff"
                                : (cellItem.isToday
                                    ? root.accentMain
                                    : (square.lightIntensity > 0.25
                                        ? Qt.rgba(1.0, 0.95, 0.78, square.lightIntensity * 0.85)
                                        : (cellItem.isFuture ? Qt.rgba(255, 255, 255, 0.05) : (root.isRetro ? Qt.rgba(0, 0, 0, 0.35) : "transparent"))))

                            // Tactile 3D top bevel highlight on tiles in Retro
                            Rectangle {
                                visible: root.isRetro && cellItem.level > 0
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 1.5
                                color: Qt.rgba(1, 1, 1, 0.32)
                            }

                            // Warm Christmas light filament sparkle on the contribution dot
                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: root.isNewYearSeason
                                    ? (square.isGoldOrnament ? "#fffaf0" : (square.isOrnament ? "#fff4d6" : Season.goldBright))
                                    : (square.isGoldOrnament ? "#fef9c3" : (square.isOrnament ? "#fde047" : "#fde68a"))
                                visible: square.isActiveDot && square.lightIntensity > 0.05
                                opacity: square.lightIntensity * (square.isOrnament ? 0.42 : 0.36)
                            }

                            Behavior on width { NumberAnimation { duration: 90 } }
                            Behavior on height { NumberAnimation { duration: 90 } }
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }

                        MouseArea {
                            id: cellMouseArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor

                            onEntered: {
                                root.hoveredDay = {
                                    "date": cellItem.dayDate,
                                    "count": cellItem.count,
                                    "level": cellItem.level,
                                    "label": cellItem.dayLabel,
                                    "isFuture": cellItem.isFuture
                                };
                            }

                            onExited: {
                                if (root.hoveredDay && root.hoveredDay.date === cellItem.dayDate) {
                                    root.hoveredDay = null;
                                }
                            }

                            onClicked: {
                                root.refreshData(true);
                            }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // FOOTER: Live Hover Details (only when hovering) & Green Color Scale
        // =====================================================================
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 16
            spacing: 8

            // Hover-only inspection text (empty by default so only green scale shows)
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 16

                RowLayout {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    visible: !!root.hoveredDay

                    Rectangle {
                        Layout.preferredWidth: 4
                        Layout.preferredHeight: 4
                        radius: 2
                        color: (root.hoveredDay && root.hoveredDay.count === 0) ? theme.textDim : "#ffffff"
                    }

                    Text {
                        text: {
                            if (root.hoveredDay) {
                                if (root.hoveredDay.isFuture) {
                                    return root.hoveredDay.label + " • Upcoming";
                                }
                                let c = root.hoveredDay.count;
                                return root.hoveredDay.label + " • " + (c === 0 ? "No contributions" : (c + (c === 1 ? " contribution" : " contributions")));
                            }
                            return "";
                        }
                        color: root.isLight ? "#0f172a" : "#ffffff"
                        font.family: "sans-serif"
                        font.pixelSize: 10
                        font.bold: true
                    }
                }
            }

            // Legend scale (1:1 mini squares)
            Row {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                spacing: 3.5

                Text {
                    text: "Less"
                    color: root.isLight ? "#475569" : theme.textDim
                    font.family: "sans-serif"
                    font.pixelSize: 9
                    anchors.verticalCenter: parent.verticalCenter
                }

                Repeater {
                    model: [0, 1, 2, 3, 4]
                    delegate: Rectangle {
                        width: 7.5
                        height: 7.5
                        radius: 1.5
                        color: root.getColorForLevel(modelData, false)
                        border.width: modelData === 0 ? 0.6 : 0
                        border.color: root.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(255, 255, 255, 0.08)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    text: "More"
                    color: root.isLight ? "#475569" : theme.textDim
                    font.family: "sans-serif"
                    font.pixelSize: 9
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }
}
