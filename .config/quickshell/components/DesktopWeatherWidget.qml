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

    radius: 20
    // Glass | Dynamic (Wallpaper Color) | Retro (Mac OS X Dashboard Blue Sky)
    color: widgetTheme === "glass" ? (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass) : "transparent"
    border.color: widgetTheme === "glass" ? (isLight ? Qt.rgba(1, 1, 1, 0.72) : theme.borderSubtle) : "transparent"
    border.width: widgetTheme === "glass" ? 1 : 0
    clip: true

    property string widgetTheme: "dynamic"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"

    WidgetThemeBackdrop {
        widgetTheme: root.widgetTheme
        widgetColorMode: root.widgetColorMode
        retroHeaderHeight: 42
        retroHeaderTop: "#3b82f6"
        retroHeaderBot: "#1d4ed8"
    }

    readonly property var wrapper: (root.parent && root.parent.parent && root.parent.parent.startDrag) ? root.parent.parent : null

    property string currentTemp: "--"
    property string currentDesc: "Loading..."
    property string currentCity: "Local Weather"
    property string currentHumidity: "--%"
    property string currentWind: "-- km/h"
    property string weatherIcon: "󰖐"
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true
    property double lastFetchMs: 0

    function mapWeatherIcon(desc) {
        let d = (desc || "").toLowerCase();
        if (d.includes("sunny") || d.includes("clear")) return "󰖙";
        if (d.includes("partly cloudy")) return "󰖕";
        if (d.includes("cloud") || d.includes("overcast")) return "󰖐";
        if (d.includes("rain") || d.includes("shower") || d.includes("drizzle")) return "󰖖";
        if (d.includes("thunder") || d.includes("storm")) return "󰖓";
        if (d.includes("snow") || d.includes("flurr") || d.includes("ice")) return "󰙾";
        if (d.includes("fog") || d.includes("mist") || d.includes("haze")) return "󰖑";
        return "󰖐";
    }

    function retroWeatherSvg(desc) {
        let d = (desc || "").toLowerCase();
        if (d.includes("sunny") || d.includes("clear")) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'><g stroke='%23fbbf24' stroke-width='3.5' stroke-linecap='round'><line x1='32' y1='4' x2='32' y2='12'/><line x1='32' y1='52' x2='32' y2='60'/><line x1='4' y1='32' x2='12' y2='32'/><line x1='52' y1='32' x2='60' y2='32'/><line x1='12' y1='12' x2='18' y2='18'/><line x1='46' y1='46' x2='52' y2='52'/><line x1='52' y1='12' x2='46' y2='18'/><line x1='18' y1='46' x2='12' y2='52'/></g><circle cx='32' cy='32' r='16' fill='%23f59e0b' stroke='%23d97706' stroke-width='1.5'/><circle cx='30' cy='30' r='12' fill='%23fbbf24'/><circle cx='27' cy='26' r='6' fill='%23fef08a'/></svg>";
        }
        if (d.includes("partly cloudy")) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'><circle cx='24' cy='24' r='12' fill='%23f59e0b' stroke='%23d97706' stroke-width='1.2'/><circle cx='22' cy='22' r='8' fill='%23fde047'/><path d='M22 46h26a9 9 0 0 0 1-17.9A12 12 0 0 0 26 26a10 10 0 0 0-4 20z' fill='%23e2e8f0' stroke='%2394a3b8' stroke-width='1.5'/><path d='M23 42h24a7 7 0 0 0 1-13.9A10 10 0 0 0 27 27a8 8 0 0 0-4 15z' fill='%23ffffff'/></svg>";
        }
        if (d.includes("thunder") || d.includes("storm")) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'><path d='M18 40h28a9 9 0 0 0 1-17.9A12 12 0 0 0 23 20a10 10 0 0 0-5 20z' fill='%2364748b' stroke='%23475569' stroke-width='1.5'/><polygon points='33,36 25,49 31,49 28,59 39,45 33,45' fill='%23facc15' stroke='%23ca8a04' stroke-width='1'/></svg>";
        }
        if (d.includes("rain") || d.includes("shower") || d.includes("drizzle")) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'><path d='M18 39h28a9 9 0 0 0 1-17.9A12 12 0 0 0 23 19a10 10 0 0 0-5 20z' fill='%23cbd5e1' stroke='%2394a3b8' stroke-width='1.5'/><g stroke='%2338bdf8' stroke-width='3' stroke-linecap='round'><line x1='22' y1='45' x2='19' y2='54'/><line x1='32' y1='45' x2='29' y2='56'/><line x1='42' y1='45' x2='39' y2='54'/></g></svg>";
        }
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'><path d='M18 44h28a9 9 0 0 0 1-17.9A12 12 0 0 0 23 24a10 10 0 0 0-5 20z' fill='%23e2e8f0' stroke='%2394a3b8' stroke-width='1.5'/><path d='M19 40h26a7 7 0 0 0 1-13.9A10 10 0 0 0 24 25a8 8 0 0 0-5 15z' fill='%23ffffff'/></svg>";
    }

    // 0 = Classic, 1 = Split, 2 = Minimal
    property int weatherViewMode: 0
    readonly property var viewNames: ["Classic", "Split", "Minimal"]
    readonly property string viewCachePath: Quickshell.env("HOME") + "/.cache/quickshell-weather-view"

    Process {
        id: loadWeatherViewProc
        command: ["cat", root.viewCachePath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let v = parseInt(text.trim(), 10);
                if (!isNaN(v) && v >= 0 && v <= 2) root.weatherViewMode = v;
            }
        }
    }

    function refreshNow() {
        if (!weatherProc.running) weatherProc.running = true;
    }

    function cycleViewMode() {
        root.weatherViewMode = (root.weatherViewMode + 1) % 3;
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + root.weatherViewMode + "' > '" + root.viewCachePath + "'"]);
        styleBadgeTimer.restart();
        styleBadge.opacity = 1.0;
    }

    Process {
        id: weatherProc
        command: ["python3", Quickshell.shellPath("scripts/weather-fetch.py")]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.lastFetchMs = Date.now();
                let txt = text.trim();
                if (txt.length > 0 && txt.startsWith("{")) {
                    try {
                        let data = JSON.parse(txt);
                        if (data.current_condition && data.current_condition.length > 0) {
                            let cur = data.current_condition[0];
                            root.currentTemp = cur.temp_C ? (cur.temp_C + "°") : "--°";
                            let dStr = (cur.weatherDesc && cur.weatherDesc[0]) ? cur.weatherDesc[0].value.trim() : "Clear";
                            root.currentDesc = dStr;
                            root.weatherIcon = root.mapWeatherIcon(dStr);
                            root.currentHumidity = (cur.humidity || "0") + "%";
                            root.currentWind = (cur.windspeedKmph || "0") + " km/h";
                        }
                        if (data.nearest_area && data.nearest_area.length > 0) {
                            let area = data.nearest_area[0];
                            let cName = (area.areaName && area.areaName[0]) ? area.areaName[0].value : "";
                            if (!cName && area.region && area.region[0]) cName = area.region[0].value;
                            if (cName) root.currentCity = cName;
                        }
                    } catch(e) {}
                }
            }
        }
    }

    // Refresh every 20 minutes (only when mounted and visible)
    Timer {
        interval: 1200000
        repeat: true
        running: root.isLive
        onTriggered: {
            if (root.isLive && !weatherProc.running) weatherProc.running = true;
        }
    }

    Component.onCompleted: {
        if (!weatherProc.running) weatherProc.running = true;
    }

    onIsLiveChanged: {
        if (isLive && !weatherProc.running && (Date.now() - root.lastFetchMs > 900000)) {
            weatherProc.running = true;
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 6

        // Top Header: City & Weather Icon
        Item {
            width: parent.width
            height: 24

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text {
                    text: "󰖐"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 13
                    color: theme.blueLight != "" ? theme.blueLight : theme.blue
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: root.currentCity
                    color: root.widgetTheme === "retro" ? "#ffffff" : (root.isLight ? "#0f172a" : theme.textSub)
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    width: root.width - 70
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 20
                radius: 10
                color: refreshHover.containsMouse ? theme.surfaceActive : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "󰑐"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    color: weatherProc.running ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : (root.widgetTheme === "retro" ? "#ffffff" : (root.isLight ? "#475569" : theme.textDim))
                    rotation: weatherProc.running ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: 400 } }
                }

                MouseArea {
                    id: refreshHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!weatherProc.running) weatherProc.running = true;
                    }
                }
            }
        }

        // Center: Click-to-cycle Weather Styles (0: Classic Icon+Temp, 1: Split, 2: Minimal)
        Item {
            width: parent.width
            height: parent.height - 42

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.cycleViewMode()
            }

            // Style 0: Classic (Big Weather Icon above 23° + Condition)
            Column {
                visible: root.weatherViewMode === 0
                anchors.centerIn: parent
                spacing: 3

                Image {
                    visible: root.widgetTheme === "retro"
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 56
                    height: 56
                    sourceSize: Qt.size(112, 112)
                    source: root.retroWeatherSvg(root.currentDesc)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                Text {
                    visible: root.widgetTheme !== "retro"
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.weatherIcon
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 48
                    color: theme.blueLight != "" ? theme.blueLight : theme.blue
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.currentTemp
                    color: root.isLight ? "#0f172a" : theme.text
                    font.family: theme.fontFamily
                    font.pixelSize: 32
                    font.weight: Font.Black
                    lineHeight: 0.92
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.currentDesc
                    color: root.isLight ? "#475569" : theme.textSub
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    width: root.width - 28
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            // Style 1: Split (Icon Left + Temp/Cond Right + Humidity/Wind Pills)
            Column {
                visible: root.weatherViewMode === 1
                anchors.centerIn: parent
                width: parent.width
                spacing: 10

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12

                    Image {
                        visible: root.widgetTheme === "retro"
                        width: 44
                        height: 44
                        sourceSize: Qt.size(88, 88)
                        source: root.retroWeatherSvg(root.currentDesc)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: root.widgetTheme !== "retro"
                        text: root.weatherIcon
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 38
                        color: theme.blueLight != "" ? theme.blueLight : theme.blue
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0

                        Text {
                            text: root.currentTemp
                            color: root.isLight ? "#0f172a" : theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 30
                            font.weight: Font.Black
                            lineHeight: 0.9
                        }

                        Text {
                            text: root.currentDesc
                            color: root.isLight ? "#475569" : theme.textSub
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                            width: Math.max(50, root.width - 96)
                        }
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10

                    Text {
                        text: "󰖌 " + root.currentHumidity
                        color: root.isLight ? "#475569" : "#38bdf8"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    Text {
                        text: "󰖝 " + root.currentWind
                        color: root.isLight ? "#475569" : "#a0db6a"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }
                }
            }

            // Style 2: Minimal Hero (Giant Temperature + Inline Icon Badge)
            Column {
                visible: root.weatherViewMode === 2
                anchors.centerIn: parent
                spacing: 4

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6

                    Image {
                        visible: root.widgetTheme === "retro"
                        width: 26
                        height: 26
                        sourceSize: Qt.size(52, 52)
                        source: root.retroWeatherSvg(root.currentDesc)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: root.widgetTheme !== "retro"
                        text: root.weatherIcon
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 22
                        color: theme.blueLight != "" ? theme.blueLight : theme.blue
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: root.currentDesc
                        color: root.isLight ? "#475569" : theme.textSub
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.currentTemp
                    color: root.isLight ? "#0f172a" : "#ffffff"
                    font.family: theme.fontFamily
                    font.pixelSize: 44
                    font.weight: Font.Black
                    lineHeight: 0.9
                }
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
            text: root.viewNames[root.weatherViewMode]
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
