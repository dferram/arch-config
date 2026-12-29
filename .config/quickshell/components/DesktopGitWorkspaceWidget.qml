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
    property int dirtyCount: 0
    property int behindCount: 0
    property int aheadCount: 0
    property int totalBehind: 0
    property int totalAhead: 0
    property int totalCount: 0

    Process {
        id: gitProc
        command: ["python3", Quickshell.shellPath("scripts/dev-env-status.py"), "git"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt || !txt.startsWith("{")) return;
                try {
                    let d = JSON.parse(txt);
                    root.reposList = Array.isArray(d.repos) ? d.repos : [];
                    root.dirtyCount = d.dirtyCount || 0;
                    root.behindCount = d.behindCount || 0;
                    root.aheadCount = d.aheadCount || 0;
                    root.totalBehind = d.totalBehind || 0;
                    root.totalAhead = d.totalAhead || 0;
                    root.totalCount = d.totalCount || 0;
                } catch(e) {}
            }
        }
    }

    function refreshNow() {
        if (!gitProc.running) gitProc.running = true;
    }

    property string pullingPath: ""

    Process {
        id: pullProc
        onExited: {
            root.pullingPath = "";
            root.refreshNow();
        }
    }

    function pullRepo(path) {
        if (root.pullingPath !== "") return;
        root.pullingPath = path;
        // Own session: the widget is destroyed on workspace switch and the pull has to outlive it.
        pullProc.command = ["setsid", "--fork", "--wait", "python3", Quickshell.shellPath("scripts/dev-env-status.py"), "pull", path];
        pullProc.running = true;
    }

    Component.onCompleted: refreshNow()

    Timer {
        interval: 30000
        repeat: true
        running: root.isLive
        onTriggered: root.refreshNow()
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
            root.refreshNow();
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
                    GradientStop { position: 0.0; color: "#fb8463" }
                    GradientStop { position: 0.49; color: "#f05032" }
                    GradientStop { position: 0.50; color: "#e0452a" }
                    GradientStop { position: 1.0; color: "#c23a1f" }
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
                    text: "󰊢"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: "#ffffff"
                }
            }

            Text {
                visible: !root.isRetro
                text: "󰊢"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
                color: "#f05032"
            }

            Text {
                Layout.fillWidth: true
                text: "Git Repos"
                color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : theme.text)
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
            }
        }

        // Subtle column labels aligned with the 3 status boxes
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.isRetro ? 16 : 12

            Row {
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: root.isRetro ? 3 : 0
                spacing: 4

                Repeater {
                    model: ["Pull", "Push", "Dirty"]
                    delegate: Item {
                        required property string modelData
                        width: 20
                        height: 10

                        Text {
                            anchors.centerIn: parent
                            text: modelData
                            color: theme.textDim
                            opacity: 0.72
                            font.family: theme.fontFamily
                            font.pixelSize: 7
                            font.weight: Font.Medium
                        }
                    }
                }
            }
        }

        // Repos List (1 card per repo, 2 boxes inside: Pull & Push)
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: root.reposList
            spacing: 4
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            delegate: Rectangle {
                id: repoRow
                required property var modelData
                width: ListView.view.width
                height: 32
                radius: 8

                readonly property int behindVal: repoRow.modelData.behind || 0
                readonly property int aheadVal: repoRow.modelData.ahead || 0
                readonly property int dirtyVal: repoRow.modelData.dirty || 0
                readonly property bool isDirty: dirtyVal > 0
                readonly property bool isBehind: behindVal > 0
                readonly property bool isAhead: aheadVal > 0
                readonly property bool isPulling: root.pullingPath === modelData.path
                readonly property bool hasWeb: (modelData.web || "").startsWith("https://github.com/")
                readonly property bool rowHovered: repoRowMa.containsMouse || pullMa.containsMouse
                    || editorButton.hovered || githubButton.hovered
                readonly property int actionsSpace: rowHovered ? rowActions.width + 4 : 0

                color: repoRow.rowHovered
                    ? (root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.09))
                    : (isBehind ? Qt.rgba(163/255, 113/255, 247/255, 0.08)
                    : (isDirty ? Qt.rgba(210/255, 153/255, 34/255, 0.09)
                    : (isAhead ? Qt.rgba(88/255, 166/255, 255/255, 0.08)
                    : (root.isRetro ? (root.isLight ? "#e2e8f0" : "#0a1019") : (root.isLight ? Qt.rgba(0, 0, 0, 0.04) : Qt.rgba(1, 1, 1, 0.045))))))
                border.width: root.isRetro ? 1.2 : 1
                border.color: repoRow.rowHovered
                    ? Qt.rgba(88/255, 166/255, 255/255, 0.45)
                    : (isBehind ? Qt.rgba(163/255, 113/255, 247/255, 0.35)
                    : (isDirty ? Qt.rgba(210/255, 153/255, 34/255, 0.38)
                    : (isAhead ? Qt.rgba(88/255, 166/255, 255/255, 0.32)
                    : (root.isRetro ? (root.isLight ? "#94a3b8" : "#334155") : (root.isLight ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.07))))))

                MouseArea {
                    id: repoRowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["kitty", "--directory", repoRow.modelData.path])
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 9
                    anchors.rightMargin: 8
                    spacing: 6

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            Layout.rightMargin: repoRow.actionsSpace
                            text: repoRow.modelData.name || "repo"
                            elide: Text.ElideRight
                            color: root.isLight ? "#0f172a" : theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.rightMargin: repoRow.actionsSpace
                            text: repoRow.modelData.branch || "main"
                            elide: Text.ElideRight
                            color: root.isLight ? "#475569" : theme.textDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 8
                        }
                    }

                    // Three uniform boxes: Pull (Purple), Push (Blue), Dirty (Amber); Green ✓ when 0
                    Row {
                        id: statusBoxes
                        spacing: 4
                        Layout.alignment: Qt.AlignVCenter

                        // Pull box
                        Rectangle {
                            width: 20
                            height: 20
                            radius: 6
                            color: repoRow.isBehind
                                ? Qt.rgba(163/255, 113/255, 247/255, pullMa.containsMouse && !repoRow.isPulling ? 0.40 : 0.20)
                                : Qt.rgba(63/255, 185/255, 80/255, 0.14)
                            border.width: 1
                            border.color: repoRow.isBehind
                                ? Qt.rgba(163/255, 113/255, 247/255, 0.55)
                                : Qt.rgba(63/255, 185/255, 80/255, 0.35)

                            Text {
                                anchors.centerIn: parent
                                text: repoRow.isPulling ? "…" : (repoRow.isBehind ? (pullMa.containsMouse ? "↓" : repoRow.behindVal) : "✓")
                                color: repoRow.isBehind || repoRow.isPulling ? "#a371f7" : "#3fb950"
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                id: pullMa
                                anchors.fill: parent
                                enabled: repoRow.isPulling || (repoRow.isBehind && root.pullingPath === "")
                                hoverEnabled: true
                                cursorShape: repoRow.isPulling ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: {
                                    if (!repoRow.isPulling) root.pullRepo(repoRow.modelData.path);
                                }
                            }
                        }

                        // Push box
                        Rectangle {
                            width: 20
                            height: 20
                            radius: 6
                            color: repoRow.isAhead
                                ? Qt.rgba(88/255, 166/255, 255/255, 0.18)
                                : Qt.rgba(63/255, 185/255, 80/255, 0.14)
                            border.width: 1
                            border.color: repoRow.isAhead
                                ? Qt.rgba(88/255, 166/255, 255/255, 0.50)
                                : Qt.rgba(63/255, 185/255, 80/255, 0.35)

                            Text {
                                anchors.centerIn: parent
                                text: repoRow.isAhead ? repoRow.aheadVal : "✓"
                                color: repoRow.isAhead ? "#58a6ff" : "#3fb950"
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                        }

                        // Dirty box
                        Rectangle {
                            width: 20
                            height: 20
                            radius: 6
                            color: repoRow.isDirty
                                ? Qt.rgba(210/255, 153/255, 34/255, 0.20)
                                : Qt.rgba(63/255, 185/255, 80/255, 0.14)
                            border.width: 1
                            border.color: repoRow.isDirty
                                ? Qt.rgba(210/255, 153/255, 34/255, 0.55)
                                : Qt.rgba(63/255, 185/255, 80/255, 0.35)

                            Text {
                                anchors.centerIn: parent
                                text: repoRow.isDirty ? repoRow.dirtyVal : "✓"
                                color: repoRow.isDirty ? "#d29922" : "#3fb950"
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                        }
                    }
                }

                Row {
                    id: rowActions
                    anchors.right: parent.right
                    anchors.rightMargin: statusBoxes.width + 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    opacity: repoRow.rowHovered ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 120 } }

                    GitRowButton {
                        id: editorButton
                        isLight: root.isLight
                        glyph: "󰨞"
                        onClicked: Quickshell.execDetached(["devin-desktop", repoRow.modelData.path])
                    }

                    GitRowButton {
                        id: githubButton
                        isLight: root.isLight
                        glyph: "󰊤"
                        visible: repoRow.hasWeb
                        onClicked: Quickshell.execDetached(["xdg-open", repoRow.modelData.web])
                    }
                }
            }
        }
    }
}
