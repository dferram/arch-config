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
        retroHeaderHeight: 38
        retroHeaderTop: "#2a3b57"
        retroHeaderBot: "#16233a"
        retroRivets: "none"
    }

    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    property var providers: []
    property bool loaded: false

    function pctColor(pct) {
        if (pct > 50) return theme.green;
        if (pct > 25) return theme.peach;
        return theme.red;
    }

    function logoSource(id) {
        if (id === "claude") return "file://" + Quickshell.shellPath("icons/" + Season.claudeIcon);
        let file = { "devin": "devin-desktop.png", "codex": "codex.svg", "antigravity": "antigravity.png" }[id];
        return file ? Paths.icons + file : "";
    }

    function resetEta(isoStr) {
        if (!isoStr) return "";
        let diff = Date.parse(isoStr) - Date.now();
        if (isNaN(diff) || diff <= 0) return "now";
        let mins = Math.floor(diff / 60000);
        let days = Math.floor(mins / 1440);
        let hrs = Math.floor((mins % 1440) / 60);
        if (days > 9) return days + "d";
        if (days > 0) return days + "d" + hrs + "h";
        if (hrs > 0) return hrs + "h" + (mins % 60) + "m";
        return (mins % 60) + "m";
    }

    function applyQuota(text) {
        let txt = text.trim();
        if (!txt || !txt.startsWith("{")) return;
        try {
            let q = JSON.parse(txt).modelQuota;
            root.providers = (q && q.providers) ? q.providers : [];
        } catch(e) {}
    }

    Process {
        id: quotaProc
        onRunningChanged: if (!running) root.loaded = true
        command: ["python3", Quickshell.shellPath("scripts/ai-quota.py")]
        running: true
        stdout: StdioCollector { onStreamFinished: root.applyQuota(text) }
    }

    Process {
        id: forceProc
        command: ["python3", Quickshell.shellPath("scripts/ai-quota.py"), "--force"]
        stdout: StdioCollector { onStreamFinished: root.applyQuota(text) }
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.isLive
        onTriggered: if (!quotaProc.running) quotaProc.running = true;
    }

    function refreshNow() { if (!forceProc.running) forceProc.running = true; }

    WidgetDragArea {
        hoverEnabled: false
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        onTapped: (mouse) => root.refreshNow()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: root.isRetro ? 8 : 10
        anchors.bottomMargin: 6
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: root.isRetro ? 9 : 5

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            Layout.bottomMargin: root.isRetro ? 2 : 0
            spacing: 6

            Text {
                text: "󰓅"
                color: root.isRetro ? "#ffffff" : theme.text
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 14
            }

            Text {
                Layout.fillWidth: true
                text: "AI Usage"
                color: root.isRetro ? "#ffffff" : theme.text
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
            }

            Repeater {
                model: root.providers.length > 0 ? ["Session", "Week"] : []

                Text {
                    required property string modelData
                    Layout.preferredWidth: 44
                    Layout.topMargin: 3
                    horizontalAlignment: Text.AlignRight
                    text: modelData
                    color: root.isRetro ? Qt.rgba(1, 1, 1, 0.85) : theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 9
                    font.weight: Font.DemiBold
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.providers.length === 0
            enabled: root.loaded
            opacity: root.loaded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }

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
                    text: "No quota data"
                    color: theme.textMuted
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Could not run ai-quota.py"
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 9
                }
            }
        }

        ListView {
            enabled: root.loaded
            opacity: root.loaded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.providers.length > 0
            model: root.providers
            spacing: 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            delegate: Item {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width
                height: Math.max(30, Math.min(38, ListView.view.height / root.providers.length))

                Rectangle {
                    width: parent.width
                    height: 1
                    visible: row.index > 0
                    color: root.isRetro ? (root.isLight ? "#e2e6ec" : "#233042")
                                        : (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : theme.borderSubtle)
                }

                RowLayout {
                    anchors.fill: parent
                    spacing: 6

                    Image {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        Layout.alignment: Qt.AlignVCenter
                        source: root.logoSource(row.modelData.id)
                        sourceSize: Qt.size(32, 32)
                        fillMode: Image.PreserveAspectFit
                        opacity: row.modelData.short || row.modelData.week ? 1 : 0.45
                    }

                    Column {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 0

                        Text {
                            width: parent.width
                            text: row.modelData.name
                            elide: Text.ElideRight
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        Text {
                            width: parent.width
                            visible: row.modelData.sub !== ""
                            text: row.modelData.sub
                            elide: Text.ElideRight
                            color: theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                        }
                    }

                    Repeater {
                        model: [row.modelData.short, row.modelData.week]

                        Column {
                            id: cell
                            required property var modelData
                            Layout.preferredWidth: 44
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 0

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignRight
                                text: !cell.modelData ? "–" : (cell.modelData.text !== undefined ? cell.modelData.text : cell.modelData.pct + "%")
                                color: !cell.modelData ? theme.textDim : (cell.modelData.text !== undefined ? theme.green : root.pctColor(cell.modelData.pct))
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: cell.modelData ? Font.Bold : Font.Normal
                                font.features: { "tnum": 1 }
                                opacity: cell.modelData && cell.modelData.stale ? 0.45 : 1
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignRight
                                visible: !!(cell.modelData && cell.modelData.reset)
                                text: cell.modelData && cell.modelData.reset ? root.resetEta(cell.modelData.reset) : ""
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.features: { "tnum": 1 }
                            }
                        }
                    }
                }
            }
        }
    }

    WidgetSkeleton {
        active: !root.loaded
        isLight: root.isLight
        isRetro: root.isRetro
        isLive: root.isLive
        variant: "table"
        rowHeight: 36
        anchors.fill: parent
        anchors.topMargin: root.isRetro ? 41 : 37
        anchors.bottomMargin: 6
        anchors.leftMargin: 14
        anchors.rightMargin: 14
    }
}
