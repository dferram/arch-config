import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"
import "CiStateStore.js" as Store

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

    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
    readonly property bool isRetro: widgetTheme === "retro"

    WidgetThemeBackdrop {
        widgetTheme: root.widgetTheme
        widgetColorMode: root.widgetColorMode
        retroHeaderHeight: 38
        retroHeaderTop: "#334155"
        retroHeaderBot: "#1e293b"
    }

    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    property var reposList: []
    property int failingCount: 0
    property int runningCount: 0
    property string errorText: ""
    property bool loaded: false
    property bool stale: false
    readonly property int cancelledCount: reposList.filter(r => r.state === "cancelled").length
    readonly property string headerGlyph: "󰛤"

    function stateGlyph(state) {
        return { "failure": "󰅙", "running": "󰓦", "success": "󰗠" }[state] || "󰜺";
    }

    function stateColor(state) {
        if (state === "failure") return theme.red;
        if (state === "running") return theme.yellow;
        if (state === "cancelled") return Qt.alpha(theme.textDim, 0.6);
        return theme.textDim;
    }

    function notifyNewFailures(repos) {
        for (let r of repos) {
            let before = Store.lastState[r.repo];
            if (r.state === "failure" && before !== undefined && before !== "failure") {
                Quickshell.execDetached(["notify-send", "-a", "CI", "-t", "6000", "-i", Paths.shellIcons + "github.svg",
                                         "CI failed: " + r.name, r.workflow + " on " + r.branch]);
            }
            Store.lastState[r.repo] = r.state;
        }
    }

    function applyStatus(text) {
        let txt = text.trim();
        if (!txt || !txt.startsWith("{")) return;
        try {
            let d = JSON.parse(txt);
            let repos = Array.isArray(d.repos) ? d.repos : [];
            if (!d.stale) root.notifyNewFailures(repos);
            root.reposList = repos;
            root.failingCount = d.failing || 0;
            root.runningCount = d.running || 0;
            root.errorText = d.error || "";
            root.stale = !!d.stale;
            root.loaded = true;
        } catch(e) {}
    }

    Process {
        id: ciProc
        command: ["python3", Quickshell.shellPath("scripts/ci-status.py"), "get"]
        running: false
        stdout: StdioCollector { onStreamFinished: root.applyStatus(text) }
    }

    Process {
        id: forceProc
        command: ["python3", Quickshell.shellPath("scripts/ci-status.py"), "get", "--force"]
        stdout: StdioCollector { onStreamFinished: root.applyStatus(text) }
    }

    function refreshNow() {
        if (!ciProc.running) ciProc.running = true;
    }

    function forceRefresh() {
        if (!forceProc.running) forceProc.running = true;
    }

    Component.onCompleted: refreshNow()

    Timer {
        interval: 300000
        repeat: true
        running: root.isLive
        onTriggered: root.refreshNow()
    }

    // Drag, and click-on-header-to-refresh MouseArea
    WidgetDragArea {
        id: bgMouseArea

        onTapped: (mouse) => {
            if (mouse.y > 38) return;
            root.forceRefresh();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: root.isRetro ? 9 : 13
        anchors.bottomMargin: 12
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: root.isRetro ? 8 : 4

        // Header
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            spacing: 6

            // iOS 6 glossy app-icon squircle (Retro)
            Rectangle {
                visible: root.isRetro
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                radius: 6
                gradient: Gradient {
                    GradientStop {
                        position: 0.0
                        color: root.failingCount > 0 ? "#ff6b5e"
                            : (root.runningCount > 0 ? "#f7c948" : (root.isLight ? "#6e93c2" : "#5a6b82"))
                    }
                    GradientStop {
                        position: 1.0
                        color: root.failingCount > 0 ? "#c9302c"
                            : (root.runningCount > 0 ? "#c98a12" : (root.isLight ? "#4c70a1" : "#33415a"))
                    }
                }
                border.color: Qt.rgba(0, 0, 0, 0.55)
                border.width: 1

                Rectangle {
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.margins: 1.5
                    height: parent.height * 0.45
                    radius: 5
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.42) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: root.headerGlyph
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: "#ffffff"
                }
            }

            Text {
                visible: !root.isRetro
                text: root.headerGlyph
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
                color: theme.text
            }

            Text {
                Layout.fillWidth: true
                text: "CI"
                color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : theme.text)
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
            }

            Text {
                visible: root.reposList.length > 0
                text: root.failingCount > 0 ? root.failingCount + " failing"
                    : (root.runningCount > 0 ? root.runningCount + " running"
                    : (root.cancelledCount > 0 ? root.cancelledCount + " cancelled" : "All passing"))
                color: root.isRetro && root.isLight ? "#ffffff"
                    : (root.failingCount > 0 ? theme.red
                    : (root.runningCount > 0 ? theme.yellow
                    : (root.isRetro ? Qt.rgba(1, 1, 1, 0.85) : theme.textDim)))
                font.family: theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }

            Text {
                visible: root.stale && root.reposList.length > 0
                Layout.leftMargin: -6
                text: " · offline"
                color: root.isRetro ? Qt.rgba(1, 1, 1, 0.85) : theme.textDim
                font.family: theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }
        }

        // Empty state
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.reposList.length === 0

            Text {
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: !root.loaded ? "Checking runs…" : (root.errorText || "No workflow runs")
                color: theme.textDim
                font.family: theme.fontFamily
                font.pixelSize: 11
            }
        }

        // Latest run per repo
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: root.isRetro ? 5 : 0
            visible: root.reposList.length > 0
            model: root.reposList
            spacing: 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            delegate: Item {
                id: repoRow
                required property var modelData
                required property int index
                readonly property bool onDefaultBranch: ["main", "master"].includes(modelData.branch)
                width: ListView.view.width
                height: Math.max(34, Math.min(40, ListView.view.height / root.reposList.length))

                Rectangle {
                    width: parent.width
                    height: 1
                    visible: repoRow.index > 0
                    color: root.isRetro ? (root.isLight ? "#e2e6ec" : "#233042")
                                        : (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : theme.borderSubtle)
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: 2
                    anchors.bottomMargin: 1
                    radius: 6
                    visible: repoRowMa.containsMouse
                    color: root.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.08)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 2
                    anchors.rightMargin: 2
                    spacing: 8

                    Text {
                        id: stateIcon
                        Layout.preferredWidth: 14
                        horizontalAlignment: Text.AlignHCenter
                        text: root.stateGlyph(repoRow.modelData.state)
                        color: root.stateColor(repoRow.modelData.state)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 14

                        RotationAnimation on rotation {
                            running: root.isLive && repoRow.modelData.state === "running"
                            from: 0
                            to: 360
                            duration: 1600
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) stateIcon.rotation = 0
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: repoRow.modelData.name || "repo"
                                elide: Text.ElideRight
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }

                            // Recent runs of the shown workflow, newest on the right; failures stand taller
                            Row {
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 2

                                Repeater {
                                    model: repoRow.modelData.history || []

                                    Item {
                                        id: tick
                                        required property string modelData
                                        width: 3
                                        height: 10

                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            width: parent.width
                                            height: tick.modelData === "failure" ? 10 : 5
                                            radius: 1
                                            color: root.stateColor(tick.modelData)
                                            opacity: tick.modelData === "failure" || tick.modelData === "running" ? 1 : 0.6
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: (repoRow.onDefaultBranch || !repoRow.modelData.branch ? "" : repoRow.modelData.branch + " · ") + repoRow.modelData.workflow
                                elide: Text.ElideRight
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                            }

                            Text {
                                text: repoRow.modelData.ago || ""
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.features: { "tnum": 1 }
                            }
                        }
                    }
                }

                MouseArea {
                    id: repoRowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if ((repoRow.modelData.url || "").startsWith("https://github.com/")) Quickshell.execDetached(["xdg-open", repoRow.modelData.url])
                }
            }
        }
    }
}
