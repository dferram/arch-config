import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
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
    // Glass (Obsidian) | Dynamic (Wallpaper Color) | Retro (drawn by RetroWidgetChrome)
    color: widgetTheme === "dynamic"
        ? Qt.rgba(Math.min(1, theme.blue.r * 0.50 + 0.10), Math.min(1, theme.blue.g * 0.50 + 0.10), Math.min(1, theme.blue.b * 0.50 + 0.10), 0.58)
        : (widgetTheme === "retro" ? "transparent" : (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass))
    border.color: widgetTheme === "dynamic"
        ? Qt.rgba(theme.blueLight.r, theme.blueLight.g, theme.blueLight.b, 0.50)
        : (widgetTheme === "retro" ? (isLight ? "#94a3b8" : "#64748b") : (isLight ? Qt.rgba(1, 1, 1, 0.72) : theme.borderSubtle))
    border.width: widgetTheme === "retro" ? 0 : 1
    clip: true

    // Battery telemetry
    property int fallbackPercent: 100
    property string fallbackStatus: "Discharging"
    property real powerNow: 0.0

    property real currentPercent: {
        if (UPower.displayDevice && UPower.displayDevice.ready && UPower.displayDevice.percentage > 0) {
            return Math.round(UPower.displayDevice.percentage * 100);
        }
        return fallbackPercent;
    }

    property bool isCharging: {
        if (UPower.displayDevice && UPower.displayDevice.ready) {
            let s = UPower.displayDevice.state;
            return s === 1 || s === 4 || s === 5 || (!UPower.onBattery && currentPercent < 100);
        }
        return fallbackStatus.toLowerCase().indexOf("charging") !== -1;
    }

    readonly property string retroStatusLine: {
        const dev = UPower.displayDevice;
        const ready = dev && dev.ready;
        const hm = (s) => { const m = Math.round(s / 60); return Math.floor(m / 60) + ":" + String(m % 60).padStart(2, "0"); };
        let s;
        if (root.isCharging) s = (ready && dev.timeToFull > 0) ? hm(dev.timeToFull) + " to full" : (root.currentPercent >= 100 ? "Charged" : "Charging");
        else s = (ready && dev.timeToEmpty > 0) ? hm(dev.timeToEmpty) + " left" : "On battery";
        if (root.powerNow > 0) s += " \u00b7 " + root.powerNow.toFixed(1) + " W";
        return s;
    }

    // Dynamic color matching Apple battery levels and wallpaper accents
    property color gaugeColor: {
        if (isCharging) return theme.green != "" ? theme.green : "#30d158";
        if (currentPercent <= 10) return theme.red != "" ? theme.red : "#ff453a";
        if (currentPercent <= 20) return theme.yellow != "" ? theme.yellow : "#ffd60a";
        return theme.green != "" ? theme.green : "#30d158";
    }

    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true
    property string widgetTheme: "dynamic"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"

    // 0 = Classic, 1 = iOS 6, 2 = Minimal
    property int batteryViewMode: 0
    readonly property var viewNames: ["Classic", "iOS 6", "Minimal"]
    readonly property string viewCachePath: Quickshell.env("HOME") + "/.cache/quickshell-battery-view"

    Process {
        id: loadBatViewProc
        command: ["cat", root.viewCachePath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let v = parseInt(text.trim(), 10);
                if (!isNaN(v) && v >= 0 && v <= 2) root.batteryViewMode = v;
            }
        }
    }

    function cycleViewMode() {
        root.batteryViewMode = (root.batteryViewMode + 1) % 3;
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + root.batteryViewMode + "' > '" + root.viewCachePath + "'"]);
        styleBadgeTimer.restart();
        styleBadge.opacity = 1.0;
    }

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

    // Drag MouseArea (no click-to-hide/cycle; global style controlled from Super+Shift+W)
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
            root.cycleViewMode();
            if (!sysfsProc.running) sysfsProc.running = true;
        }
    }

    // Telemetry process from quickshell battery-details.py
    Process {
        id: sysfsProc
        command: ["python3", Quickshell.shellPath("scripts/battery-details.py")]
        running: root.isLive
        stdout: StdioCollector {
            onTextChanged: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    if (d.capacity !== undefined && d.capacity > 0) root.fallbackPercent = d.capacity;
                    if (d.status) root.fallbackStatus = d.status;
                    if (d.power_now_w !== undefined) root.powerNow = d.power_now_w;
                } catch(e) {}
            }
        }
    }

    Timer {
        interval: 10000
        repeat: true
        running: root.isLive
        onTriggered: {
            if (root.isLive) sysfsProc.running = true;
        }
    }

    onIsLiveChanged: {
        if (isLive && !sysfsProc.running) {
            sysfsProc.running = true;
        }
    }

    // Retro card: shared chrome (header only for the classic style)
    RetroWidgetChrome {
        visible: root.widgetTheme === "retro"
        isLight: root.isLight
        headerHeight: root.batteryViewMode === 0 ? 34 : 0
    }

    // =========================================================================
    // STYLE 0: macOS Sonoma Ring Gauge (Dynamic)
    // =========================================================================
    Column {
        visible: root.batteryViewMode === 0 && root.widgetTheme !== "retro"
        anchors.centerIn: parent
        spacing: Math.max(6, Math.round(Math.min(root.width, root.height) * 0.055))

        readonly property real ringSize: Math.max(76, Math.min(root.width, root.height) * 0.56)

        // Circular Apple Ring Gauge
        Item {
            id: ringContainer
            width: parent.ringSize
            height: parent.ringSize
            anchors.horizontalCenter: parent.horizontalCenter

            Canvas {
                id: gaugeCanvas
                anchors.fill: parent
                antialiasing: true

                property real animPercent: root.currentPercent
                property bool charging: root.isCharging
                property color ringCol: root.gaugeColor

                Behavior on animPercent {
                    NumberAnimation { duration: 600; easing.type: Easing.OutCubic }
                }

                onAnimPercentChanged: requestPaint()
                onChargingChanged: requestPaint()
                onRingColChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();

                    let centerX = width / 2;
                    let centerY = height / 2;
                    let lineWidth = Math.max(7, Math.round(width * 0.095));
                    let radius = (width - lineWidth - 4) / 2;

                    // Background Track
                    ctx.beginPath();
                    ctx.arc(centerX, centerY, radius, 0, 2 * Math.PI);
                    ctx.strokeStyle = "rgba(255, 255, 255, 0.14)";
                    ctx.lineWidth = lineWidth;
                    ctx.lineCap = "round";
                    ctx.stroke();

                    // Progress Arc (leaves a subtle top notch when charging for the bolt)
                    let gapRad = charging ? 0.16 : 0.0;
                    let startAngle = -0.5 * Math.PI + gapRad;
                    let maxSpan = 2 * Math.PI - (gapRad * 2);
                    let pct = Math.max(0, Math.min(100, animPercent)) / 100.0;
                    let endAngle = startAngle + (pct * maxSpan);

                    if (pct > 0.005) {
                        ctx.beginPath();
                        ctx.arc(centerX, centerY, radius, startAngle, endAngle);
                        ctx.strokeStyle = ringCol.toString();
                        ctx.lineWidth = lineWidth;
                        ctx.lineCap = "round";
                        ctx.stroke();
                    }
                }
            }

            // Apple Charging Bolt at top 12 o'clock of the ring
            Image {
                visible: root.isCharging
                anchors.horizontalCenter: parent.horizontalCenter
                y: -2
                width: Math.max(16, Math.round(ringContainer.width * 0.21))
                height: width
                sourceSize: Qt.size(48, 48)
                smooth: true
                source: root.isLight
                    ? "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><path d='M13.5 2L5 13h6l-1.5 9L19 11h-6l.5-9z' fill='%230f172a' stroke='%23f8fafc' stroke-width='2.2' stroke-linejoin='round'/></svg>"
                    : "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><path d='M13.5 2L5 13h6l-1.5 9L19 11h-6l.5-9z' fill='%23ffffff' stroke='%2316181d' stroke-width='2.2' stroke-linejoin='round'/></svg>"
            }

            // Center Laptop Icon
            Image {
                anchors.centerIn: parent
                width: Math.round(ringContainer.width * 0.44)
                height: width
                sourceSize: Qt.size(64, 64)
                fillMode: Image.PreserveAspectFit
                smooth: true
                source: root.isLight
                    ? "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none'><rect x='4' y='5' width='16' height='11' rx='1.5' fill='%230f172a' fill-opacity='0.14' stroke='%230f172a' stroke-width='1.9'/><path d='M2 17.5h20' stroke='%230f172a' stroke-width='2.2' stroke-linecap='round'/><rect x='10.5' y='6.4' width='3' height='0.9' rx='0.45' fill='%230f172a'/></svg>"
                    : "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none'><rect x='4' y='5' width='16' height='11' rx='1.5' fill='%23ffffff' fill-opacity='0.22' stroke='%23ffffff' stroke-width='1.9'/><path d='M2 17.5h20' stroke='%23ffffff' stroke-width='2.2' stroke-linecap='round'/><rect x='10.5' y='6.4' width='3' height='0.9' rx='0.45' fill='%23ffffff'/></svg>"
            }
        }

        // Bold Percentage below ring (macOS Sonoma Battery Widget style)
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.currentPercent + "%"
            color: root.isLight ? "#0f172a" : "#ffffff"
            font.family: theme.fontFamily
            font.pixelSize: Math.max(18, Math.round(Math.min(root.width, root.height) * 0.145))
            font.weight: Font.Bold
        }
    }

    // =========================================================================
    // STYLE 2: Retro iOS 6 Card + Aqua Gel Meter
    // =========================================================================
    Item {
        visible: root.batteryViewMode === 0 && root.widgetTheme === "retro"
        anchors.fill: parent

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round((34 - height) / 2)
            text: "Battery"
            color: "#ffffff"
            font.family: theme.fontFamily
            font.pixelSize: 14
            font.weight: Font.Bold
            style: Text.Sunken
            styleColor: Qt.rgba(0, 0, 0, 0.5)
        }

        Item {
            anchors.fill: parent
            anchors.topMargin: 45
            anchors.leftMargin: 13
            anchors.rightMargin: 13
            anchors.bottomMargin: 13

            // Recessed Backlit LCD Percentage Window
            Rectangle {
                id: lcdWindow
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: gelBar.top
                anchors.bottomMargin: 10
                radius: 10
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.isLight ? "#e2e8f0" : "#111923" }
                    GradientStop { position: 1.0; color: root.isLight ? "#cfd8e4" : "#1e293b" }
                }
                border.width: 1.5
                border.color: root.isLight ? "#94a3b8" : "#475569"

                // Inner top recessed shadow
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 1
                    height: 3
                    radius: 8
                    color: root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(0, 0, 0, 0.45)
                }

                // Bottom white bevel highlight on housing
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottomMargin: -2
                    height: 1
                    color: root.isLight ? Qt.rgba(1, 1, 1, 0.65) : Qt.rgba(1, 1, 1, 0.14)
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 2

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 5

                        Image {
                            visible: root.isCharging
                            width: 14
                            height: 14
                            sourceSize: Qt.size(28, 28)
                            anchors.verticalCenter: parent.verticalCenter
                            source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><path fill='" + (root.isLight ? "%23d97706" : "%23fde047") + "' d='M13 2 4 14h6l-1 8 9-12h-6z'/></svg>"
                        }

                        Text {
                            text: root.currentPercent + "%"
                            color: root.isLight
                                ? (root.currentPercent <= 20 ? "#dc2626" : "#0f172a")
                                : (root.currentPercent <= 20 ? "#fca5a5" : "#bbf7d0")
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Math.max(24, Math.round(Math.min(root.width, root.height) * 0.19))
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.retroStatusLine
                        color: root.isLight ? "#475569" : "#a9cdb8"
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        font.features: { "tnum": 1 }
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, lcdWindow.width - 16)
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }

            // Classic Mac OS X Glossy Aqua Gel Pill Bar
            Rectangle {
                id: gelBar
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 16
                radius: 8
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.isLight ? "#94a3b8" : "#0c1118" }
                    GradientStop { position: 0.4; color: root.isLight ? "#cbd5e1" : "#141b25" }
                    GradientStop { position: 1.0; color: root.isLight ? "#e2e8f0" : "#1c2532" }
                }
                border.width: 1
                border.color: root.isLight ? "#475569" : "#334155"

                Rectangle {
                    id: aquaGelFill
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 2
                    width: Math.max(12, (parent.width - 4) * Math.max(0, Math.min(1, root.currentPercent / 100)))
                    radius: 6
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: root.currentPercent <= 15 ? "#f87171" : (root.currentPercent <= 30 ? "#fde047" : "#4ade80") }
                        GradientStop { position: 0.48; color: root.currentPercent <= 15 ? "#dc2626" : (root.currentPercent <= 30 ? "#eab308" : "#16a34a") }
                        GradientStop { position: 1.0; color: root.currentPercent <= 15 ? "#991b1b" : (root.currentPercent <= 30 ? "#ca8a04" : "#22c55e") }
                    }
                    Behavior on width { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

                    // Signature Aqua top glossy shine
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: 1.5
                        anchors.leftMargin: 3
                        anchors.rightMargin: 3
                        height: parent.height * 0.42
                        radius: 4
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.85) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.15) }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // VIEW MODE 1: Classic iOS 6 Glossy 3D Battery
    // =========================================================================
    Item {
        visible: root.batteryViewMode === 1
        anchors.fill: parent
        anchors.margins: 14

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 10

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.currentPercent + "%"
                color: root.isLight ? "#0f172a" : "#ffffff"
                font.family: theme.fontFamily
                font.pixelSize: Math.max(26, Math.round(Math.min(root.width, root.height) * 0.21))
                font.weight: Font.Black
                lineHeight: 0.9
            }

            // Glossy Horizontal 3D Battery Cell
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 3

                Rectangle {
                    width: Math.min(118, Math.max(84, root.width - 42))
                    height: 36
                    radius: 8
                    color: root.isLight ? "#e2e8f0" : "#0b111a"
                    border.width: 1.5
                    border.color: root.isLight ? "#94a3b8" : "#64748b"
                    clip: true

                    // Liquid colored charge fill
                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.margins: 3
                        width: Math.max(8, Math.round((parent.width - 6) * Math.max(0, Math.min(100, root.currentPercent)) / 100.0))
                        radius: 5
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.lighter(root.gaugeColor, 1.25) }
                            GradientStop { position: 0.5; color: root.gaugeColor }
                            GradientStop { position: 1.0; color: Qt.darker(root.gaugeColor, 1.30) }
                        }
                    }

                    // Top glass reflection across the entire battery tube
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 2
                        height: parent.height * 0.44
                        radius: 6
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.58) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.06) }
                        }
                    }
                }

                // Metallic positive terminal cap
                Rectangle {
                    width: 5
                    height: 14
                    radius: 2.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.isLight ? "#94a3b8" : "#64748b"
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: iosBatStatusTxt.implicitWidth + 14
                height: 18
                radius: 9
                color: Qt.rgba(root.gaugeColor.r, root.gaugeColor.g, root.gaugeColor.b, 0.16)
                border.width: 1
                border.color: Qt.rgba(root.gaugeColor.r, root.gaugeColor.g, root.gaugeColor.b, 0.40)

                Text {
                    id: iosBatStatusTxt
                    anchors.centerIn: parent
                    text: root.isCharging ? "⚡ CHARGING" : "ON BATTERY"
                    color: root.isLight ? "#0f172a" : root.gaugeColor
                    font.family: theme.fontFamily
                    font.pixelSize: 8
                    font.weight: Font.Bold
                    font.letterSpacing: 0.6
                }
            }
        }
    }

    // =========================================================================
    // VIEW MODE 2: Minimal Apple Sonoma Typographic + Live Wattage
    // =========================================================================
    Item {
        visible: root.batteryViewMode === 2
        anchors.fill: parent
        anchors.margins: 14

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 4

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 5

                Text {
                    text: root.isCharging ? "CHARGING" : "BATTERY"
                    color: root.isLight ? "#475569" : theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 9
                    font.weight: Font.Bold
                    font.letterSpacing: 1.0
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.currentPercent + "%"
                color: root.isLight ? "#0f172a" : "#ffffff"
                font.family: theme.fontFamily
                font.pixelSize: Math.max(36, Math.round(Math.min(root.width, root.height) * 0.28))
                font.weight: Font.Black
                lineHeight: 0.9
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.powerNow > 0 ? (root.powerNow.toFixed(1) + " W") : (root.isCharging ? "AC Power" : "Discharging")
                color: root.isLight ? "#475569" : theme.textSub
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }
        }
    }

    // Brief Style Indicator Pill when cycling modes
    Rectangle {
        id: styleBadge
        z: 20
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        width: styleBadgeTxt.implicitWidth + 14
        height: 18
        radius: 9
        color: Qt.rgba(0, 0, 0, 0.75)
        border.color: Qt.rgba(1, 1, 1, 0.18)
        border.width: 1
        opacity: 0.0
        visible: opacity > 0.01

        Behavior on opacity { NumberAnimation { duration: 180 } }

        Text {
            id: styleBadgeTxt
            anchors.centerIn: parent
            text: root.viewNames[root.batteryViewMode]
            color: "#ffffff"
            font.family: theme.fontFamily
            font.pixelSize: 9
            font.weight: Font.Bold
        }

        Timer {
            id: styleBadgeTimer
            interval: 1100
            onTriggered: styleBadge.opacity = 0.0
        }
    }
}
