import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 216
    implicitHeight: 207
    width: implicitWidth
    height: implicitHeight

    radius: widgetTheme === "retro" ? 20 : theme.radius
    color: widgetTheme === "glass" ? (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass) : "transparent"
    border.color: widgetTheme === "glass" ? (isLight ? Qt.rgba(1, 1, 1, 0.72) : (hoverArea.containsMouse ? theme.border : theme.borderSubtle)) : "transparent"
    border.width: widgetTheme === "glass" ? 1 : 0
    clip: true

    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
    readonly property bool isRetro: widgetTheme === "retro"
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    WidgetThemeBackdrop {
        widgetTheme: root.widgetTheme
        widgetColorMode: root.widgetColorMode
        retroHeaderHeight: 0
        retroHeaderTop: "#1e293b"
        retroHeaderBot: "#0f172a"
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

    // Astronomical Moon Phase calculation (synodic month = 29.53058867 days)
    property real moonAgeDays: 0.0
    property real moonIllum: 0.5
    property string moonPhaseName: "Waxing Gibbous"
    property string sunriseStr: "07:02"
    property string sunsetStr: "18:04"
    property int aqiVal: 28
    property real uvVal: 4.2

    function computeMoon() {
        let now = new Date();
        // Known new moon: 2000-01-06 18:14 UTC
        let ref = Date.UTC(2000, 0, 6, 18, 14, 0);
        let synodic = 29.53058867;
        let days = (now.getTime() - ref) / 86400000.0;
        let age = ((days % synodic) + synodic) % synodic;
        let frac = age / synodic;
        let illum = 0.5 * (1.0 - Math.cos(frac * Math.PI * 2.0));
        root.moonAgeDays = age;
        root.moonIllum = illum;

        if (age < 1.84566) root.moonPhaseName = "New Moon";
        else if (age < 5.53699) root.moonPhaseName = "Waxing Crescent";
        else if (age < 9.22831) root.moonPhaseName = "First Quarter";
        else if (age < 12.91963) root.moonPhaseName = "Waxing Gibbous";
        else if (age < 16.61096) root.moonPhaseName = "Full Moon";
        else if (age < 20.30228) root.moonPhaseName = "Waning Gibbous";
        else if (age < 23.99361) root.moonPhaseName = "Last Quarter";
        else if (age < 27.68493) root.moonPhaseName = "Waning Crescent";
        else root.moonPhaseName = "New Moon";
        moonCanvas.requestPaint();
    }

    Process {
        id: astroProc
        command: [
            "python3", "-c",
            "import json, urllib.request\n" +
            "w = json.loads(urllib.request.urlopen('https://api.open-meteo.com/v1/forecast?latitude=20.5888&longitude=-100.3899&daily=sunrise,sunset,uv_index_max&timezone=auto&forecast_days=1', timeout=4).read())\n" +
            "a = json.loads(urllib.request.urlopen('https://air-quality-api.open-meteo.com/v1/air-quality?latitude=20.5888&longitude=-100.3899&current=us_aqi,uv_index', timeout=4).read())\n" +
            "print(json.dumps({'sunrise': w['daily']['sunrise'][0][-5:], 'sunset': w['daily']['sunset'][0][-5:], 'uv': a['current'].get('uv_index', w['daily']['uv_index_max'][0]), 'aqi': a['current'].get('us_aqi', 25)}))"
        ]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text.trim());
                    if (d.sunrise) root.sunriseStr = d.sunrise;
                    if (d.sunset) root.sunsetStr = d.sunset;
                    if (d.aqi !== undefined) root.aqiVal = Math.round(d.aqi);
                    if (d.uv !== undefined) root.uvVal = Number(d.uv).toFixed(1);
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 1800000
        running: root.isLive
        repeat: true
        onTriggered: {
            root.computeMoon();
            if (!astroProc.running) astroProc.running = true;
        }
    }

    Component.onCompleted: computeMoon()

    readonly property color aqiColor: aqiVal <= 50 ? "#22c55e" : (aqiVal <= 100 ? "#facc15" : "#ef4444")

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        property real startX: 0
        property real startY: 0
        property bool isDragging: false
        onPressed: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                let w = root.wrapper || root.findWrapper();
                if (w && w.overlay && w.overlay.openContextMenu) w.overlay.openContextMenu(w);
                return;
            }
            let w = root.wrapper || root.findWrapper();
            let target = (w && w.parent) ? w.parent : null;
            if (target) {
                let pt = hoverArea.mapToItem(target, mouse.x, mouse.y);
                startX = pt.x; startY = pt.y;
            } else { startX = mouse.x; startY = mouse.y; }
            isDragging = false;
        }
        onPositionChanged: (mouse) => {
            if (!pressed || (mouse.buttons & Qt.LeftButton) === 0) {
                if (isDragging) { isDragging = false; let w = root.wrapper || root.findWrapper(); if (w) w.endDrag(); }
                return;
            }
            let w = root.wrapper || root.findWrapper();
            let target = (w && w.parent) ? w.parent : null;
            let cx = mouse.x, cy = mouse.y;
            if (target) { let pt = hoverArea.mapToItem(target, mouse.x, mouse.y); cx = pt.x; cy = pt.y; }
            let dx = cx - startX, dy = cy - startY;
            if (!isDragging && Math.hypot(dx, dy) > 5) { isDragging = true; if (w) w.startDrag(mouse.x, mouse.y); }
            if (isDragging && w) w.updateDrag(dx, dy);
        }
        onReleased: {
            if (isDragging) { let w = root.wrapper || root.findWrapper(); if (w) w.endDrag(); isDragging = false; }
        }
        onClicked: (mouse) => {
            if (mouse.button !== Qt.LeftButton || isDragging) return;
            if (!astroProc.running) astroProc.running = true;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        // Clean Moon Disc + Illumination % + Phase Name
        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 12

            Canvas {
                id: moonCanvas
                Layout.preferredWidth: 96
                Layout.preferredHeight: 96
                Layout.alignment: Qt.AlignVCenter
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    let cx = width * 0.5;
                    let cy = height * 0.5;
                    let r = 40;

                    // Soft lunar halo
                    let glow = ctx.createRadialGradient(cx, cy, r * 0.8, cx, cy, r * 1.22);
                    glow.addColorStop(0.0, "rgba(253, 224, 71, 0.18)");
                    glow.addColorStop(1.0, "rgba(253, 224, 71, 0.0)");
                    ctx.fillStyle = glow;
                    ctx.beginPath();
                    ctx.arc(cx, cy, r * 1.22, 0, Math.PI * 2);
                    ctx.fill();

                    // Unlit lunar disc
                    ctx.fillStyle = root.isLight ? "#64748b" : "#1e293b";
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                    ctx.fill();

                    // Lit portion via phase angle (scanline polygon — 100% compatible with QML Context2D)
                    let frac = (root.moonAgeDays / 29.53058867);
                    let waxing = frac <= 0.5;
                    let k = Math.cos(frac * Math.PI * 2.0); // +1 new, 0 quarter, -1 full

                    ctx.save();
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                    ctx.clip();

                    ctx.fillStyle = "#fef3c7";
                    ctx.beginPath();
                    let steps = 48;
                    if (waxing) {
                        for (let i = 0; i <= steps; i++) {
                            let y = -r + (2 * r * i) / steps;
                            let dx = Math.sqrt(Math.max(0, r * r - y * y));
                            let x = cx + dx;
                            if (i === 0) ctx.moveTo(x, cy + y);
                            else ctx.lineTo(x, cy + y);
                        }
                        for (let i = steps; i >= 0; i--) {
                            let y = -r + (2 * r * i) / steps;
                            let dx = Math.sqrt(Math.max(0, r * r - y * y));
                            let x = cx + k * dx;
                            ctx.lineTo(x, cy + y);
                        }
                    } else {
                        for (let i = 0; i <= steps; i++) {
                            let y = -r + (2 * r * i) / steps;
                            let dx = Math.sqrt(Math.max(0, r * r - y * y));
                            let x = cx - dx;
                            if (i === 0) ctx.moveTo(x, cy + y);
                            else ctx.lineTo(x, cy + y);
                        }
                        for (let i = steps; i >= 0; i--) {
                            let y = -r + (2 * r * i) / steps;
                            let dx = Math.sqrt(Math.max(0, r * r - y * y));
                            let x = cx - k * dx;
                            ctx.lineTo(x, cy + y);
                        }
                    }
                    ctx.closePath();
                    ctx.fill();

                    // Subtle craters on lit face
                    ctx.fillStyle = "rgba(180, 155, 95, 0.20)";
                    ctx.beginPath(); ctx.arc(cx - 11, cy - 9, 6.0, 0, Math.PI * 2); ctx.fill();
                    ctx.beginPath(); ctx.arc(cx + 12, cy + 7, 7.5, 0, Math.PI * 2); ctx.fill();
                    ctx.beginPath(); ctx.arc(cx - 3, cy + 15, 4.5, 0, Math.PI * 2); ctx.fill();
                    ctx.restore();
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                Text {
                    text: Math.round(root.moonIllum * 100) + "%"
                    color: root.isLight ? "#0f172a" : "#ffffff"
                    font.family: theme.fontFamily
                    font.pixelSize: 28
                    font.bold: true
                }

                Text {
                    text: root.moonPhaseName
                    color: root.isLight ? "#334155" : theme.textSub
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
