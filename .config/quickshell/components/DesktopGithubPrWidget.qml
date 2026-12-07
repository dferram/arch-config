import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 448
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
        retroHeaderHeight: 48
        retroHeaderTop: "#3b5978"
        retroHeaderBot: "#1e324a"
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
    readonly property string githubSvg: Quickshell.shellPath("icons/github.svg")
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    property string username: "dferram"
    property int activeTab: 0 // 0 = PRs, 1 = Notifications / Activity
    property bool hasToken: false
    property int openPrCount: 0
    property int unreadCount: 0
    property var prsList: []
    property var notifsList: []
    property bool isLoading: false

    function stateColor(st) {
        switch ((st || "").toLowerCase()) {
            case "open": return "#30d158";
            case "merged": return "#bf5af2";
            case "draft": return theme.textMuted;
            case "closed": return "#ff453a";
            default: return theme.blueLight;
        }
    }

    Process {
        id: actProc
        command: ["python3", Quickshell.shellPath("scripts/github-activity.py"), "get", root.username]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.isLoading = false;
                let txt = text.trim();
                if (!txt || !txt.startsWith("{")) return;
                try {
                    let d = JSON.parse(txt);
                    if (d.username) root.username = d.username;
                    root.hasToken = !!d.hasToken;
                    if (d.openPrCount !== undefined) root.openPrCount = d.openPrCount;
                    if (d.unreadCount !== undefined) root.unreadCount = d.unreadCount;
                    if (Array.isArray(d.prs)) root.prsList = d.prs;
                    if (Array.isArray(d.notifications)) root.notifsList = d.notifications;
                } catch(e) {}
            }
        }
        onExited: root.isLoading = false
    }

    function refresh(force) {
        if (actProc.running) return;
        root.isLoading = true;
        actProc.command = ["python3", Quickshell.shellPath("scripts/github-activity.py"), force ? "fetch" : "get", root.username];
        actProc.running = true;
    }

    Component.onCompleted: refresh(false)

    Timer {
        interval: 300000
        repeat: true
        running: root.isLive
        onTriggered: root.refresh(true)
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
            root.refresh(true);
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 13
        anchors.bottomMargin: 12
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 8

        // Header + Tab Switcher (PRs | Alerts)
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            spacing: 8

            Rectangle {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                radius: 7
                color: root.isRetro ? "#1e293b" : (root.isLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(1, 1, 1, 0.08))
                border.color: root.isRetro ? Qt.rgba(0, 0, 0, 0.55) : (root.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.14))
                border.width: 1

                Rectangle {
                    visible: root.isRetro
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#475569" }
                        GradientStop { position: 1.0; color: "#0f172a" }
                    }
                }

                Image {
                    id: ghPrHeaderIcon
                    anchors.centerIn: parent
                    width: 15
                    height: 15
                    source: root.githubSvg
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                ColorOverlay {
                    anchors.fill: ghPrHeaderIcon
                    source: ghPrHeaderIcon
                    color: "#0f172a"
                    visible: !root.isRetro && root.isLight
                }

                Rectangle {
                    visible: root.isRetro
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.margins: 1
                    height: parent.height * 0.45
                    radius: 6
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.45) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["xdg-open", "https://github.com/pulls"])
                }
            }

            Column {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    text: "GitHub Inbox"
                    color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : theme.text)
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Bold
                }

                Text {
                    text: "@" + root.username + (root.isLoading ? " • syncing..." : "")
                    color: root.isRetro ? Qt.rgba(1, 1, 1, 0.85) : (root.isLight ? "#475569" : theme.textDim)
                    font.family: theme.fontFamily
                    font.pixelSize: 9
                }
            }

            // Tab 0: Pull Requests
            Rectangle {
                Layout.preferredHeight: 24
                Layout.preferredWidth: prTabTxt.implicitWidth + 16
                radius: root.isRetro ? 12 : 8
                color: root.activeTab === 0
                    ? Qt.rgba(48/255, 209/255, 88/255, 0.18)
                    : (root.isLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(1, 1, 1, 0.05))
                border.width: 1
                border.color: root.activeTab === 0
                    ? Qt.rgba(48/255, 209/255, 88/255, 0.50)
                    : (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.08))

                Rectangle {
                    visible: root.isRetro
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.topMargin: 1.5; anchors.leftMargin: 4; anchors.rightMargin: 4
                    height: parent.height * 0.44; radius: height / 2
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.isLight ? 0.65 : 0.32) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.03) }
                    }
                }

                Text {
                    id: prTabTxt
                    anchors.centerIn: parent
                    text: "PRs (" + root.prsList.length + ")"
                    color: root.activeTab === 0 ? "#16a34a" : (root.isLight ? "#475569" : (root.isRetro ? "#e2e8f0" : theme.textSub))
                    font.family: theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activeTab = 0
                }
            }

            // Tab 1: Notifications / Activity
            Rectangle {
                Layout.preferredHeight: 24
                Layout.preferredWidth: notifTabTxt.implicitWidth + 16
                radius: root.isRetro ? 12 : 8
                color: root.activeTab === 1
                    ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.20)
                    : (root.isLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(1, 1, 1, 0.05))
                border.width: 1
                border.color: root.activeTab === 1
                    ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.55)
                    : (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.08))

                Rectangle {
                    visible: root.isRetro
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.topMargin: 1.5; anchors.leftMargin: 4; anchors.rightMargin: 4
                    height: parent.height * 0.44; radius: height / 2
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.isLight ? 0.65 : 0.32) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.03) }
                    }
                }

                Text {
                    id: notifTabTxt
                    anchors.centerIn: parent
                    text: root.hasToken
                        ? ("Alerts (" + root.unreadCount + ")")
                        : ("Activity (" + root.notifsList.length + ")")
                    color: root.activeTab === 1 ? (root.isLight ? "#0f172a" : theme.blueLight) : (root.isLight ? "#475569" : (root.isRetro ? "#e2e8f0" : theme.textSub))
                    font.family: theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activeTab = 1
                }
            }
        }

        // Body List (PRs or Notifications/Activity)
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // PRs List
            ListView {
                anchors.fill: parent
                visible: root.activeTab === 0 && root.prsList.length > 0
                model: root.prsList
                spacing: 5
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: prRow
                    required property var modelData
                    width: ListView.view.width
                    height: 40
                    radius: root.isRetro ? 7 : 9
                    color: prRowMa.containsMouse
                        ? (root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.08))
                        : (root.isRetro ? (root.isLight ? "#e2e8f0" : "#0a1019") : (root.isLight ? Qt.rgba(0, 0, 0, 0.04) : Qt.rgba(1, 1, 1, 0.04)))
                    border.width: root.isRetro ? 1.2 : 1
                    border.color: prRowMa.containsMouse
                        ? (root.isLight ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(1, 1, 1, 0.16))
                        : (root.isRetro ? (root.isLight ? "#94a3b8" : "#334155") : (root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.07)))

                    readonly property color badgeCol: root.stateColor(prRow.modelData.state)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Rectangle {
                            Layout.preferredHeight: 18
                            Layout.preferredWidth: stLabel.implicitWidth + 10
                            radius: 5
                            color: Qt.rgba(prRow.badgeCol.r, prRow.badgeCol.g, prRow.badgeCol.b, 0.16)
                            border.width: 1
                            border.color: Qt.rgba(prRow.badgeCol.r, prRow.badgeCol.g, prRow.badgeCol.b, 0.38)

                            Text {
                                id: stLabel
                                anchors.centerIn: parent
                                text: (prRow.modelData.state || "open").toUpperCase()
                                color: prRow.badgeCol
                                font.family: theme.fontFamily
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: prRow.modelData.title || "Pull Request"
                                elide: Text.ElideRight
                                color: root.isLight ? "#0f172a" : theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }

                            Text {
                                Layout.fillWidth: true
                                text: (prRow.modelData.repo || "") + " #" + (prRow.modelData.number || 0)
                                elide: Text.ElideRight
                                color: root.isLight ? "#475569" : theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                            }
                        }

                        Text {
                            text: prRow.modelData.ago || ""
                            color: root.isLight ? "#64748b" : theme.textMuted
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        id: prRowMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["xdg-open", prRow.modelData.url || "https://github.com/pulls"])
                    }
                }
            }

            // PR Empty State
            Column {
                anchors.centerIn: parent
                spacing: 3
                visible: root.activeTab === 0 && root.prsList.length === 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.isLoading ? "Checking pull requests..." : "No active pull requests"
                    color: theme.textMuted
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.hasToken ? "All PRs caught up" : "Public PRs • click for GitHub"
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 9
                }
            }

            // Notifications / Activity List
            ListView {
                anchors.fill: parent
                visible: root.activeTab === 1 && root.notifsList.length > 0
                model: root.notifsList
                spacing: 5
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: nfRow
                    required property var modelData
                    width: ListView.view.width
                    height: 40
                    radius: root.isRetro ? 7 : 9
                    color: nfRowMa.containsMouse
                        ? (root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.08))
                        : (root.isRetro ? (root.isLight ? "#e2e8f0" : "#0a1019") : (root.isLight ? Qt.rgba(0, 0, 0, 0.04) : Qt.rgba(1, 1, 1, 0.04)))
                    border.width: root.isRetro ? 1.2 : 1
                    border.color: nfRowMa.containsMouse
                        ? (root.isLight ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(1, 1, 1, 0.16))
                        : (root.isRetro ? (root.isLight ? "#94a3b8" : "#334155") : (root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.07)))

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 7
                            Layout.preferredHeight: 7
                            radius: 4
                            color: nfRow.modelData.unread ? theme.blueLight : "#30d158"
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: nfRow.modelData.title || ""
                                elide: Text.ElideRight
                                color: root.isLight ? "#0f172a" : theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }

                            Text {
                                Layout.fillWidth: true
                                text: (nfRow.modelData.repo || "") + " • " + (nfRow.modelData.kind || "Event")
                                elide: Text.ElideRight
                                color: root.isLight ? "#475569" : theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                            }
                        }

                        Text {
                            text: nfRow.modelData.ago || ""
                            color: root.isLight ? "#64748b" : theme.textMuted
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        id: nfRowMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["xdg-open", nfRow.modelData.url || "https://github.com/notifications"])
                    }
                }
            }

            // Notifications Empty State
            Column {
                anchors.centerIn: parent
                spacing: 3
                visible: root.activeTab === 1 && root.notifsList.length === 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.isLoading ? "Syncing notifications..." : "Inbox zero"
                    color: theme.textMuted
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.hasToken ? "No unread GitHub notifications" : "Optional: save PAT to ~/.local/share/desktop-widgets/github_token"
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 9
                }
            }
        }
    }
}
