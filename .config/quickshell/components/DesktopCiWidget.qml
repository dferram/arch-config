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

    property var reposList: []
    property int failingCount: 0
    property int runningCount: 0
    property string errorText: ""
    property bool loaded: false
    property bool stale: false
    readonly property int cancelledCount: reposList.filter(r => r.state === "cancelled").length
    readonly property string headerGlyph: failingCount > 0 ? "󰅖" : (runningCount > 0 ? "󰑐" : "󰄬")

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
    MouseArea {
        id: bgMouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        acceptedButtons: Qt.LeftButton

        property real startScreenX: 0
        property real startScreenY: 0
        property bool isDragging: false
        property bool wasDragging: false

        onPressed: (mouse) => {
            if (mouse.button !== Qt.LeftButton) return;
            let canvasPt = mapToItem(root.wrapper ? root.wrapper.parent : root.parent, mouse.x, mouse.y);
            startScreenX = canvasPt.x;
            startScreenY = canvasPt.y;
            isDragging = false;
            wasDragging = false;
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
                wasDragging = true;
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
            if (mouse.button !== Qt.LeftButton || wasDragging || mouse.y > 38) return;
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
                color: root.failingCount > 0 ? theme.red : (root.runningCount > 0 ? theme.yellow : theme.textMuted)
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
            Layout.topMargin: root.isRetro ? 5 : 4
            visible: root.reposList.length > 0
            model: root.reposList
            spacing: 4
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            delegate: Rectangle {
                id: repoRow
                required property var modelData
                width: ListView.view.width
                height: 32
                radius: 8

                color: repoRowMa.containsMouse
                    ? (root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.09))
                    : (root.isRetro ? (root.isLight ? "#e2e8f0" : "#0a1019") : (root.isLight ? Qt.rgba(0, 0, 0, 0.04) : Qt.rgba(1, 1, 1, 0.045)))
                border.width: root.isRetro ? 1.2 : 1
                border.color: repoRowMa.containsMouse
                    ? (root.isRetro ? (root.isLight ? "#64748b" : "#475569") : theme.border)
                    : (root.isRetro ? (root.isLight ? "#94a3b8" : "#334155") : (root.isLight ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.07)))

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 9
                    anchors.rightMargin: 8
                    spacing: 6

                    Rectangle {
                        id: dot
                        Layout.preferredWidth: 8
                        Layout.preferredHeight: 8
                        radius: 4
                        color: root.stateColor(repoRow.modelData.state)

                        SequentialAnimation on opacity {
                            running: root.isLive && repoRow.modelData.state === "running"
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) dot.opacity = 1
                            NumberAnimation { to: 0.3; duration: 900; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: repoRow.modelData.name || "repo"
                            elide: Text.ElideRight
                            color: root.isLight ? "#0f172a" : theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: [repoRow.modelData.branch, repoRow.modelData.workflow].filter(Boolean).join(" · ")
                            elide: Text.ElideRight
                            color: root.isLight ? "#475569" : theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    Text {
                        text: repoRow.modelData.ago || ""
                        color: root.isLight ? "#475569" : theme.textDim
                        font.family: theme.fontFamily
                        font.pixelSize: 9
                        font.features: { "tnum": 1 }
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
