import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 216
    implicitHeight: 208

    radius: 20
    color: widgetTheme === "glass" ? (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass) : "transparent"
    border.color: widgetTheme === "glass" ? (isLight ? Qt.rgba(1, 1, 1, 0.72) : theme.borderSubtle) : "transparent"
    border.width: widgetTheme === "glass" ? 1 : 0
    clip: true

    property string widgetTheme: "dynamic"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
    readonly property bool isRetro: widgetTheme === "retro"

    WidgetThemeBackdrop {
        widgetTheme: root.widgetTheme
        widgetColorMode: root.widgetColorMode
        retroHeaderHeight: 40
        retroHeaderTop: "#2a3b57"
        retroHeaderBot: "#16233a"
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
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    property bool online: false
    property var quota: null
    property var pools: []
    property string planName: ""
    property string creditsLine: ""

    function pctColor(pct) {
        if (pct > 50) return "#30d158";
        if (pct > 25) return "#ff9f0a";
        return "#ff453a";
    }

    function resetEta(isoStr) {
        if (!isoStr) return "";
        let diff = Date.parse(isoStr) - Date.now();
        if (isNaN(diff) || diff <= 0) return "now";
        let mins = Math.floor(diff / 60000);
        let days = Math.floor(mins / 1440);
        let hrs = Math.floor((mins % 1440) / 60);
        if (days > 0) return days + "d" + hrs + "h";
        if (hrs > 0) return hrs + "h" + (mins % 60) + "m";
        return (mins % 60) + "m";
    }

    Process {
        id: quotaProc
        command: ["curl", "-s", "--max-time", "2", "http://127.0.0.1:4777/api/state"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt || !txt.startsWith("{")) { root.online = false; return; }
                try {
                    let d = JSON.parse(txt);
                    root.online = !!d.ok;
                    let q = d.modelQuota;
                    root.quota = q;
                    root.pools = (q && q.pools) ? q.pools : [];
                    root.planName = (q && q.planName) ? q.planName : "";
                    let credits = [];
                    if (q && q.promptCredits !== null && q.promptCredits !== undefined) credits.push(q.promptCredits + " prompts");
                    if (q && q.flowCredits !== null && q.flowCredits !== undefined) credits.push(q.flowCredits + " flow");
                    root.creditsLine = credits.join(" · ");
                } catch(e) { root.online = false; }
            }
        }
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.isLive
        onTriggered: if (!quotaProc.running) quotaProc.running = true;
    }

    function refreshNow() { if (!quotaProc.running) quotaProc.running = true; }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        property real startScreenX: 0
        property real startScreenY: 0
        property bool isDragging: false

        onPressed: (mouse) => {
            let canvasPt = mapToItem(root.wrapper ? root.wrapper.parent : root.parent, mouse.x, mouse.y);
            startScreenX = canvasPt.x;
            startScreenY = canvasPt.y;
            isDragging = false;
        }
        onPositionChanged: (mouse) => {
            if (!pressed || (mouse.buttons & Qt.LeftButton) === 0) {
                if (isDragging) { isDragging = false; if (root.wrapper) root.wrapper.endDrag(); }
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
        onReleased: { if (isDragging) { isDragging = false; if (root.wrapper) root.wrapper.endDrag(); } }
        onCanceled: { if (isDragging) { isDragging = false; if (root.wrapper) root.wrapper.endDrag(); } }
        onClicked: (mouse) => { if (!isDragging) root.refreshNow(); }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 13
        anchors.bottomMargin: 12
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            spacing: 6

            Image {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                source: "file:///home/ferram/.local/share/icons/deck.png"
                sourceSize: Qt.size(32, 32)
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            Text {
                Layout.fillWidth: true
                text: "Agent Quota"
                color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : theme.text)
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
            }

            Text {
                visible: root.creditsLine !== ""
                text: root.creditsLine
                color: root.isLight ? "#475569" : theme.textDim
                font.family: theme.fontFamily
                font.pixelSize: 9
            }
        }

        Text {
            Layout.fillWidth: true
            visible: root.online && (root.planName !== "")
            text: root.planName
            color: root.isLight ? "#475569" : theme.textDim
            font.family: theme.fontFamily
            font.pixelSize: 10
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !root.online || root.pools.length === 0

            Column {
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "󰓅"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 22
                    color: Qt.rgba(1, 1, 1, 0.22)
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: !root.online ? "deck offline" : "No quota data"
                    color: theme.textMuted
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: !root.online ? "open deck to sync" : "waiting for quota sync"
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 9
                }
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.online && root.pools.length > 0
            model: root.pools
            spacing: 7
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            delegate: Column {
                required property var modelData
                width: ListView.view.width
                spacing: 3

                RowLayout {
                    width: parent.width
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: modelData.label || "Pool"
                        elide: Text.ElideRight
                        color: root.isLight ? "#0f172a" : theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }

                    Text {
                        visible: !!modelData.resetTime
                        text: "↻ " + root.resetEta(modelData.resetTime)
                        color: root.isLight ? "#475569" : theme.textDim
                        font.family: theme.fontFamily
                        font.pixelSize: 9
                    }

                    Text {
                        text: (modelData.remainingPct !== undefined ? modelData.remainingPct : 0) + "%"
                        color: root.pctColor(modelData.remainingPct || 0)
                        font.family: theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 6
                    radius: 3
                    color: root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.10)

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(100, modelData.remainingPct || 0)) / 100
                        height: parent.height
                        radius: 3
                        color: root.pctColor(modelData.remainingPct || 0)
                    }
                }
            }
        }
    }
}
