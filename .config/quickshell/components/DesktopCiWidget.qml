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

    function stateGlyph(state) {
        return { "failure": "󰅖", "success": "󰄬" }[state] || "󰍴";
    }

    function stateColor(state) {
        return { "failure": theme.red, "running": theme.yellow, "success": theme.green }[state] || theme.textDim;
    }

    // "Backend Container (Build and Smoke Test)" -> "Backend Container"
    function shortWorkflow(name) {
        return name.replace(/\s*(\(.*|\s[—–-]\s.*)$/, "").replace(/\s+CI\/CD$/, "") || name;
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
        onRunningChanged: if (!running) root.loaded = true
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

    // Held for a moment, so a fast answer still shows that the click worked
    readonly property bool refreshing: forceProc.running || refreshHold.running
    Timer { id: refreshHold; interval: 700 }

    function forceRefresh() {
        if (forceProc.running) return;
        refreshHold.restart();
        forceProc.running = true;
    }

    Component.onCompleted: refreshNow()

    // Follows a run closely until it ends
    Timer {
        interval: root.runningCount > 0 ? 30000 : 300000
        repeat: true
        running: root.isLive
        onTriggered: root.runningCount > 0 ? (forceProc.running = true) : root.refreshNow()
    }

    // Drag, and click-on-header-to-refresh MouseArea
    WidgetDragArea {
        id: bgMouseArea
        idleCursor: mouseY <= 38 ? Qt.PointingHandCursor : Qt.OpenHandCursor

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

            // White squircle behind the logo, which is blue like the Retro header
            Rectangle {
                Layout.preferredWidth: root.isRetro ? 22 : 16
                Layout.preferredHeight: root.isRetro ? 22 : 16
                radius: 6
                color: root.isRetro ? "#ffffff" : "transparent"
                border.color: Qt.rgba(0, 0, 0, 0.45)
                border.width: root.isRetro ? 1 : 0

                Image {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: Paths.shellIcons + "github-actions.svg"
                    sourceSize: Qt.size(48, 48)
                    fillMode: Image.PreserveAspectFit
                }
            }

            Text {
                Layout.fillWidth: true
                text: "CI/CD"
                color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : theme.text)
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
            }

            BusyRing {
                Layout.preferredWidth: 11
                Layout.preferredHeight: 11
                visible: root.refreshing
                running: root.isLive
                lineWidth: 1.5
                color: root.isRetro ? "#ffffff" : theme.textMuted
            }

            Text {
                visible: root.refreshing
                text: "Updating"
                color: root.isRetro ? "#ffffff" : theme.textMuted
                font.family: theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }

            Text {
                visible: root.reposList.length > 0 && !root.refreshing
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
                visible: root.stale && root.reposList.length > 0 && !root.refreshing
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
            enabled: root.loaded
            opacity: root.loaded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }

            Text {
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: root.errorText || "No workflow runs"
                color: theme.textDim
                font.family: theme.fontFamily
                font.pixelSize: 11
            }
        }

        // Latest run per repo
        ListView {
            enabled: root.loaded
            opacity: root.loaded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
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
                    spacing: 9

                    Rectangle {
                        readonly property color tint: root.stateColor(repoRow.modelData.state)
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                        radius: 7
                        color: Qt.alpha(tint, 0.16)
                        border.width: 1
                        border.color: Qt.alpha(tint, 0.42)

                        Text {
                            anchors.centerIn: parent
                            visible: repoRow.modelData.state !== "running"
                            text: root.stateGlyph(repoRow.modelData.state)
                            color: parent.tint
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                        }

                        BusyRing {
                            anchors.centerIn: parent
                            visible: repoRow.modelData.state === "running"
                            running: root.isLive
                            color: parent.tint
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

                            // Last runs of the shown workflow as a pipeline, newest on the right
                            Row {
                                Layout.alignment: Qt.AlignVCenter

                                Repeater {
                                    model: (repoRow.modelData.history || []).slice(-5)

                                    Row {
                                        id: node
                                        required property string modelData
                                        required property int index
                                        readonly property color tint: root.stateColor(modelData)

                                        Rectangle {
                                            visible: node.index > 0
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 4
                                            height: 1
                                            color: Qt.alpha(theme.textDim, 0.5)
                                        }
                                        Rectangle {
                                            id: dot
                                            anchors.verticalCenter: parent.verticalCenter
                                            SequentialAnimation on opacity {
                                                running: root.isLive && node.modelData === "running"
                                                loops: Animation.Infinite
                                                onRunningChanged: if (!running) dot.opacity = 1
                                                NumberAnimation { to: 0.25; duration: 700; easing.type: Easing.InOutSine }
                                                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                                            }
                                            width: 6
                                            height: 6
                                            radius: 3
                                            color: node.modelData === "success" ? "transparent" : node.tint
                                            border.width: 1.2
                                            border.color: node.tint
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
                                text: (repoRow.onDefaultBranch || !repoRow.modelData.branch ? "" : repoRow.modelData.branch + " · ") + root.shortWorkflow(repoRow.modelData.workflow || "")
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

    WidgetSkeleton {
        active: !root.loaded
        isLight: root.isLight
        isRetro: root.isRetro
        isLive: root.isLive
        variant: "rows"
        anchors.fill: parent
        anchors.topMargin: root.isRetro ? 44 : 39
        anchors.bottomMargin: 12
        anchors.leftMargin: 14
        anchors.rightMargin: 14
    }
}
