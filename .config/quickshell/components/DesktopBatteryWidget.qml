import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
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

    // Dynamic color matching Apple battery levels and wallpaper accents
    property color gaugeColor: {
        if (isCharging) return theme.green != "" ? theme.green : "#30d158";
        if (currentPercent <= 10) return theme.red != "" ? theme.red : "#ff453a";
        if (currentPercent <= 20) return theme.yellow != "" ? theme.yellow : "#ffd60a";
        return theme.green != "" ? theme.green : "#30d158";
    }

    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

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

    Column {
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
                source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><path d='M13.5 2L5 13h6l-1.5 9L19 11h-6l.5-9z' fill='%23ffffff' stroke='%2316181d' stroke-width='2.2' stroke-linejoin='round'/></svg>"
            }

            // Center Laptop Icon
            Image {
                anchors.centerIn: parent
                width: Math.round(ringContainer.width * 0.44)
                height: width
                sourceSize: Qt.size(64, 64)
                fillMode: Image.PreserveAspectFit
                smooth: true
                source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none'><rect x='4' y='5' width='16' height='11' rx='1.5' fill='%23ffffff' fill-opacity='0.22' stroke='%23ffffff' stroke-width='1.9'/><path d='M2 17.5h20' stroke='%23ffffff' stroke-width='2.2' stroke-linecap='round'/><rect x='10.5' y='6.4' width='3' height='0.9' rx='0.45' fill='%23ffffff'/></svg>"
            }
        }

        // Bold Percentage below ring (macOS Sonoma Battery Widget style)
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.currentPercent + "%"
            color: "#ffffff"
            font.family: theme.fontFamily
            font.pixelSize: Math.max(18, Math.round(Math.min(root.width, root.height) * 0.145))
            font.weight: Font.Bold
        }
    }
}
