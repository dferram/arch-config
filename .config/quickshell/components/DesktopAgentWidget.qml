import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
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
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    property var agents: []
    property var listRows: []
    property bool available: false
    property var selectedAgent: null
    property bool actionBusy: false
    property string actionError: ""

    readonly property int totalCount: {
        let sum = 0;
        for (let i = 0; i < agents.length; i++) {
            sum += (agents[i].count || 1);
        }
        return sum;
    }

    readonly property bool hasAttention: {
        for (let i = 0; i < agents.length; i++) {
            let st = (agents[i].state || "").toLowerCase();
            if (st.indexOf("wait") !== -1 || st.indexOf("approv") !== -1 || st.indexOf("input") !== -1) {
                return true;
            }
        }
        return false;
    }

    function iconFor(agent) {
        if (!agent) return "";
        if (agent.name === "Devin") return Paths.icons + "devin-desktop.png";
        if (agent.icon) return "file://" + Quickshell.env("HOME") + "/.local/share/icons/" + (agent.icon === "claude.png" ? Season.claudeIcon : agent.icon);
        return "";
    }

    function fmtTokens(n) {
        n = Number(n) || 0;
        if (n >= 1000000) return (n / 1000000).toFixed(1) + "M";
        if (n >= 1000) return Math.round(n / 1000) + "k";
        return String(n);
    }

    function isWhiteIcon(agent) {
        if (!agent || !agent.icon) return false;
        let s = agent.icon.toLowerCase();
        return s.indexOf("codex") !== -1 || s.indexOf("copilot") !== -1 || s.indexOf("ollama") !== -1;
    }

    function stateColor(stateStr) {
        let st = (stateStr || "").toLowerCase();
        if (st.indexOf("wait") !== -1 || st.indexOf("approv") !== -1 || st.indexOf("input") !== -1) {
            return "#ff9f0a";
        }
        if (st.indexOf("work") !== -1 || st.indexOf("run") !== -1 || st.indexOf("exec") !== -1 || st.indexOf("think") !== -1) {
            return "#30d158";
        }
        if (st.indexOf("done") !== -1 || st.indexOf("finish") !== -1 || st.indexOf("complete") !== -1) {
            return "#bf5af2";
        }
        if (st.indexOf("open") !== -1 || st.indexOf("idle") !== -1 || st.indexOf("ready") !== -1) {
            return theme.blueLight;
        }
        return theme.textDim;
    }

    // Flattens agents into display rows: deck panes grouped under colored
    // section headers (first-seen order); non-deck sessions get a "Standalone"
    // header when any deck groups exist, flat list otherwise.
    function buildListRows(list) {
        let groups = {}, order = [], ungrouped = [];
        for (let i = 0; i < list.length; i++) {
            let a = list[i];
            if (a.deck) {
                let g = a.groupLabel || "Isolated";
                if (!groups[g]) { groups[g] = { color: a.groupColor || "#8e8e93", items: [] }; order.push(g); }
                groups[g].items.push(a);
            } else {
                ungrouped.push(a);
            }
        }
        let rows = [];
        for (let gi = 0; gi < order.length; gi++) {
            let g = order[gi], grp = groups[g];
            rows.push({ header: true, label: g, color: grp.color, n: grp.items.length });
            for (let i = 0; i < grp.items.length; i++) rows.push(grp.items[i]);
        }
        if (ungrouped.length && order.length) {
            rows.push({ header: true, label: "Standalone", color: "#64748b", n: ungrouped.length });
        }
        for (let i = 0; i < ungrouped.length; i++) rows.push(ungrouped[i]);
        return rows;
    }

    function agentKey(a) {
        if (!a) return "";
        if (a.deck) return "deck:" + (a.deckPort || "") + ":" + (a.paneId || a.name || "");
        return (a.name || "") + ":" + (a.source || "") + ":" + (a.pid || "");
    }

    function syncSelectedAgent() {
        if (!root.selectedAgent) return;
        let k = agentKey(root.selectedAgent);
        for (let i = 0; i < root.agents.length; i++) {
            if (agentKey(root.agents[i]) === k) {
                root.selectedAgent = root.agents[i];
                return;
            }
        }
        root.selectedAgent = null;
    }

    Process {
        id: agentProc
        command: ["python3", Quickshell.shellPath("scripts/agent-status.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt || !txt.startsWith("{")) return;
                try {
                    let d = JSON.parse(txt);
                    root.available = !!d.available;
                    root.agents = Array.isArray(d.agents) ? d.agents : [];
                    root.listRows = root.buildListRows(root.agents);
                    root.syncSelectedAgent();
                } catch(e) {}
            }
        }
    }

    Process {
        id: actionProc
        running: false
        property string pendingAction: ""
        stdout: StdioCollector {
            onStreamFinished: {
                root.actionBusy = false;
                let act = actionProc.pendingAction;
                actionProc.pendingAction = "";
                try {
                    let d = JSON.parse(text.trim());
                    if (d.ok) {
                        root.actionError = "";
                        if (act === "kill" || act === "close-deck-pane") {
                            root.selectedAgent = null;
                            root.refreshNow();
                        }
                    } else {
                        root.actionError = d.error || "Action failed";
                    }
                } catch(e) {
                    root.actionError = "Unexpected error";
                }
            }
        }
    }

    function focusAgent(a) {
        if (!a) return;
        if (a.deck) runAgentAction("focus-deck", (a.paneId || "deck") + ":" + (a.deckPort || ""));
        else if (a.browser) runAgentAction("focus-browser", a.browser);
        else if (a.pid) runAgentAction("focus", a.pid);
    }

    function runAgentAction(act, arg) {
        if (!arg || actionProc.running) return;
        root.actionError = "";
        root.actionBusy = true;
        actionProc.pendingAction = act;
        actionProc.command = ["python3", Quickshell.shellPath("scripts/agent-status.py"), act, String(arg)];
        actionProc.running = true;
    }

    function refreshNow() {
        if (!agentProc.running) {
            agentProc.running = true;
        }
    }

    Timer {
        interval: 10000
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
        anchors.topMargin: root.isRetro ? 8 : 13
        anchors.bottomMargin: 12
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 8

        // Header
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            Layout.bottomMargin: root.isRetro ? 5 : 0
            spacing: 6

            // iOS 6 glossy app-icon squircle (Retro)
            Rectangle {
                visible: root.isRetro
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                radius: 6
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#84a6d1" }
                    GradientStop { position: 0.49; color: "#5b83b6" }
                    GradientStop { position: 0.50; color: "#4870a6" }
                    GradientStop { position: 1.0; color: "#3f6599" }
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
                    text: "󰚩"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: "#ffffff"
                }
            }

            Text {
                visible: !root.isRetro
                text: "󰚩"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
                color: root.agents.length > 0 ? theme.blueLight : theme.textMuted
            }

            Text {
                Layout.fillWidth: true
                text: "Agents"
                color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : theme.text)
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
            }
        }

        // Empty State
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.agents.length === 0

            Column {
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "󰚩"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 22
                    color: Qt.rgba(1, 1, 1, 0.22)
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.available ? "No active agents" : "Agent status idle"
                    color: theme.textMuted
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "CLI & IDE sessions"
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 9
                }
            }
        }

        // Active Agents List
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.agents.length > 0 && root.selectedAgent === null
            model: root.listRows
            spacing: 5
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: rowWrap
                required property var modelData
                width: ListView.view.width
                height: modelData.header ? 22 : (((modelData.deck && modelData.lastLine) || modelData.runningSubs > 0) ? 56 : 44)

                // Deck group section header — colored label + fading rule + count chip
                RowLayout {
                    id: grpHeader
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 5
                    visible: !!modelData.header
                    spacing: 7

                    readonly property color grpColor: modelData.color ? modelData.color : theme.textDim

                    Text {
                        text: (modelData.label || "").toUpperCase()
                        color: grpHeader.grpColor
                        font.family: theme.fontFamily
                        font.pixelSize: 8
                        font.weight: Font.Bold
                        font.letterSpacing: 1.6
                        elide: Text.ElideRight
                        Layout.maximumWidth: implicitWidth
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        Layout.alignment: Qt.AlignVCenter
                        radius: 1
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Qt.rgba(grpHeader.grpColor.r, grpHeader.grpColor.g, grpHeader.grpColor.b, 0.50) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: grpCntTxt.implicitWidth + 10
                        Layout.preferredHeight: 13
                        Layout.alignment: Qt.AlignVCenter
                        radius: 6
                        color: Qt.rgba(grpHeader.grpColor.r, grpHeader.grpColor.g, grpHeader.grpColor.b, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(grpHeader.grpColor.r, grpHeader.grpColor.g, grpHeader.grpColor.b, 0.38)

                        Text {
                            id: grpCntTxt
                            anchors.centerIn: parent
                            text: String(modelData.n || "")
                            color: grpHeader.grpColor
                            font.family: theme.fontFamily
                            font.pixelSize: 7
                            font.weight: Font.Bold
                        }
                    }
                }

                Rectangle {
                id: agentRow
                anchors.fill: parent
                visible: !modelData.header
                radius: root.isRetro ? 8 : 10
                color: agentRowMa.containsMouse
                    ? (root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.08))
                    : (root.isRetro ? (root.isLight ? "#e2e8f0" : "#0a1019") : (root.isLight ? Qt.rgba(0, 0, 0, 0.04) : Qt.rgba(1, 1, 1, 0.045)))
                border.width: root.isRetro ? 1.2 : 1
                border.color: agentRowMa.containsMouse
                    ? Qt.rgba(agentRow.stColor.r, agentRow.stColor.g, agentRow.stColor.b, 0.45)
                    : (root.isRetro ? (root.isLight ? "#94a3b8" : "#334155") : (root.isLight ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.07)))

                readonly property color stColor: root.stateColor(modelData.state)

                MouseArea {
                    id: agentRowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.actionError = "";
                        root.focusAgent(modelData);
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 7

                    // deck group color chip
                    Rectangle {
                        visible: !!modelData.groupColor
                        Layout.preferredWidth: 4
                        Layout.preferredHeight: 26
                        radius: 2
                        color: modelData.groupColor || "transparent"
                    }

                    // Icon + Retro iOS 6 Glossy App Squircle + optional terminal badge
                    Item {
                        Layout.preferredWidth: root.isRetro ? 28 : 24
                        Layout.preferredHeight: root.isRetro ? 28 : 24

                        Rectangle {
                            id: agSquircle
                            visible: root.isRetro
                            anchors.fill: parent
                            radius: 7
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#232f3f" }
                                GradientStop { position: 1.0; color: "#0d141d" }
                            }
                            border.width: 1
                            border.color: Qt.rgba(0, 0, 0, 0.35)

                            // iOS 6 inner top specular rim
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 1
                                radius: 6
                                color: "transparent"
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.35)
                            }
                        }

                        Image {
                            id: agImg
                            anchors.centerIn: parent
                            width: root.isRetro ? 18 : 20
                            height: root.isRetro ? 18 : 20
                            source: root.iconFor(modelData)
                            sourceSize: Qt.size(48, 48)
                            fillMode: Image.PreserveAspectFit
                            smooth: true

                            ColorOverlay {
                                anchors.fill: parent
                                source: parent
                                color: "#0f172a"
                                visible: !root.isRetro && root.isLight && root.isWhiteIcon(modelData)
                            }
                        }

                        // iOS 6 curved top gloss overlay over the icon squircle
                        Rectangle {
                            visible: root.isRetro
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 1
                            height: parent.height * 0.46
                            radius: 6
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.45) }
                                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: agImg.source.toString() === "" || agImg.status === Image.Error
                            text: "AI"
                            color: theme.blueLight
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Rectangle {
                            visible: modelData.source === "Terminal" || modelData.source === "Editor terminal"
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            width: 13
                            height: 12
                            radius: 3
                            color: "#0a0c14"
                            border.width: 0

                            Image {
                                anchors.centerIn: parent
                                width: 11
                                height: 11
                                source: Paths.icons + "kitty.svg"
                                sourceSize: Qt.size(22, 22)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }
                        }

                        Rectangle {
                            visible: !!modelData.deck
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            width: 13
                            height: 12
                            radius: 3
                            color: "#0a0c14"
                            border.width: 0

                            Image {
                                anchors.centerIn: parent
                                width: 11
                                height: 11
                                source: Paths.icons + "deck.png"
                                sourceSize: Qt.size(22, 22)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }
                        }

                        Rectangle {
                            visible: modelData.source === "Browser"
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            width: 10
                            height: 8
                            radius: 2
                            color: "#0a0c14"
                            border.color: theme.blueLight
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "󰖟"
                                color: theme.blueLight
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 6
                            }
                        }
                    }

                    // Name & source
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: modelData.name + (modelData.count > 1 ? (" ×" + modelData.count) : "")
                            elide: Text.ElideRight
                            color: root.isLight ? "#0f172a" : theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: (modelData.project || modelData.cwd) || (modelData.source || "Session")
                            elide: Text.ElideRight
                            color: root.isLight ? "#475569" : theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: !!(modelData.deck && modelData.lastLine)
                            text: "❯ " + (modelData.lastLine || "")
                            elide: Text.ElideRight
                            color: root.isLight ? "#64748b" : theme.textDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 8
                        }
                    }

                    ColumnLayout {
                        spacing: 3
                        Layout.alignment: Qt.AlignVCenter

                        // State tag
                        Rectangle {
                            Layout.preferredHeight: 17
                            Layout.preferredWidth: stateTxt.implicitWidth + 12
                            Layout.alignment: Qt.AlignHCenter
                        radius: 6
                        color: root.isRetro ? "transparent" : Qt.rgba(agentRow.stColor.r, agentRow.stColor.g, agentRow.stColor.b, 0.14)
                        border.width: 1
                        border.color: root.isRetro ? Qt.darker(agentRow.stColor, 1.4) : Qt.rgba(agentRow.stColor.r, agentRow.stColor.g, agentRow.stColor.b, 0.30)

                        Gradient {
                            id: stTagGrad
                            GradientStop { position: 0.0; color: Qt.lighter(agentRow.stColor, 1.18) }
                            GradientStop { position: 0.49; color: agentRow.stColor }
                            GradientStop { position: 0.50; color: Qt.darker(agentRow.stColor, 1.1) }
                            GradientStop { position: 1.0; color: Qt.darker(agentRow.stColor, 1.28) }
                        }

                        // Gradient in its own item: clearing a gradient on a translucent Rectangle leaves a hole after a live theme switch
                        Rectangle {
                            visible: root.isRetro
                            anchors.fill: parent
                            radius: parent.radius
                            gradient: stTagGrad
                            border.width: parent.border.width
                            border.color: parent.border.color
                        }

                        Rectangle {
                            visible: root.isRetro
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 1.2
                            height: Math.max(2, parent.height * 0.45)
                            radius: 3
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.45) }
                                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                            }
                        }

                            Text {
                                id: stateTxt
                                anchors.centerIn: parent
                                text: modelData.state || "Active"
                                color: root.isRetro ? "#ffffff" : agentRow.stColor
                                font.family: theme.fontFamily
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }

                        // Subagent badge — total spawned, matching devin's "Subagents N" tab
                        Rectangle {
                            visible: (modelData.subagentCount || 0) > 0
                            Layout.preferredHeight: 14
                            Layout.preferredWidth: subBadgeTxt.implicitWidth + 12
                            Layout.alignment: Qt.AlignHCenter
                            radius: 5
                            color: Qt.rgba(theme.blueLight.r, theme.blueLight.g, theme.blueLight.b, (modelData.runningSubs || 0) > 0 ? 0.28 : 0.16)
                            border.width: 1
                            border.color: Qt.rgba(theme.blueLight.r, theme.blueLight.g, theme.blueLight.b, (modelData.runningSubs || 0) > 0 ? 0.7 : 0.5)

                            Text {
                                id: subBadgeTxt
                                anchors.centerIn: parent
                                text: "\uf0e8 " + (modelData.subagentCount || 0)
                                color: theme.blueLight
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }
                    }

                    // Session details — wide hit zone on the row's right edge
                    Rectangle {
                        Layout.fillHeight: true
                        Layout.preferredWidth: 18
                        Layout.topMargin: 5
                        Layout.bottomMargin: 5
                        radius: 5
                        color: chevMa.containsMouse
                            ? (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.10))
                            : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "󰅂"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 13
                            color: chevMa.containsMouse ? theme.blueLight : theme.textDim
                        }

                        MouseArea {
                            id: chevMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.actionError = "";
                                root.selectedAgent = modelData;
                            }
                        }
                    }
                }
            }
        }
        }

        // Agent Session Detail View
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.selectedAgent !== null
            spacing: 6

            readonly property color selStColor: root.selectedAgent ? root.stateColor(root.selectedAgent.state) : theme.textDim

            // Detail Header
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                spacing: 7

                Rectangle {
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    radius: 7
                    color: backMa.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.07)

                    Text {
                        anchors.centerIn: parent
                        text: "󰁍"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        color: theme.text
                    }

                    MouseArea {
                        id: backMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.actionError = "";
                            root.selectedAgent = null;
                        }
                    }
                }

                // Agent icon tile
                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: 9
                    color: Qt.rgba(1, 1, 1, 0.055)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.09)

                    Image {
                        anchors.centerIn: parent
                        width: 21
                        height: 21
                        source: root.selectedAgent ? root.iconFor(root.selectedAgent) : ""
                        sourceSize: Qt.size(42, 42)
                        fillMode: Image.PreserveAspectFit
                        smooth: true

                        ColorOverlay {
                            anchors.fill: parent
                            source: parent
                            color: "#0f172a"
                            visible: root.isLight && root.isWhiteIcon(root.selectedAgent)
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: root.selectedAgent ? root.selectedAgent.name : ""
                        elide: Text.ElideRight
                        color: theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.selectedAgent ? ((root.selectedAgent.project || root.selectedAgent.cwd) || (root.selectedAgent.source || "Session")) : ""
                        elide: Text.ElideRight
                        color: theme.textDim
                        font.family: theme.fontFamily
                        font.pixelSize: 8
                    }
                }

                // State pill
                Rectangle {
                    Layout.preferredHeight: 16
                    Layout.preferredWidth: detStateTxt.implicitWidth + 11
                    radius: 8
                    color: Qt.rgba(parent.parent.selStColor.r, parent.parent.selStColor.g, parent.parent.selStColor.b, 0.16)
                    border.width: 1
                    border.color: Qt.rgba(parent.parent.selStColor.r, parent.parent.selStColor.g, parent.parent.selStColor.b, 0.38)

                    Text {
                        id: detStateTxt
                        anchors.centerIn: parent
                        text: root.selectedAgent ? (root.selectedAgent.state || "Active") : ""
                        color: parent.parent.parent.selStColor
                        font.family: theme.fontFamily
                        font.pixelSize: 8
                        font.weight: Font.Bold
                        font.letterSpacing: 0.5
                    }
                }
            }

            // Stat tiles
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: {
                        let s = root.selectedAgent;
                        if (!s) return [];
                        return [
                            { "k": "UPTIME", "v": s.uptime || "—" },
                            { "k": "RAM",    "v": (s.memMb !== undefined && s.memMb > 0) ? (Math.round(s.memMb) + " MB") : "—" },
                            { "k": "PID",    "v": s.pid ? String(s.pid) : "—" },
                            { "k": "TOKENS", "v": s.tokensIn ? (root.fmtTokens(s.tokensIn) + "/" + root.fmtTokens(s.tokensOut)) : "—" }
                        ];
                    }

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.05)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.07)

                        Column {
                            anchors.centerIn: parent
                            spacing: 1

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.v
                                color: theme.text
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.k
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 6
                                font.weight: Font.Bold
                                font.letterSpacing: 1.1
                            }
                        }
                    }
                }
            }

            // Info card + last output (scrollable)
            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: detailInnerCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: detailInnerCol
                    width: parent.width
                    spacing: 6

                    Rectangle {
                        width: parent.width
                        height: infoCol.implicitHeight + 14
                        radius: 10
                        color: Qt.rgba(1, 1, 1, 0.045)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.06)

                        Column {
                            id: infoCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            anchors.topMargin: 7
                            spacing: 7

                            Repeater {
                                model: {
                                    let s = root.selectedAgent;
                                    if (!s) return [];
                                    let rows = [];
                                    if (s.cwd) rows.push({ "i": "\uf07b", "k": "DIR", "v": s.cwd });
                                    rows.push({ "i": "\uf120", "k": "SOURCE", "v": s.source || "Session" });
                                    if (s.deck) {
                                        rows.push({ "i": "󰚩", "k": "AGENT", "v": (s.deckAgent || "shell") + "  ·  pane " + (s.paneNum || "?") + "  ·  :" + (s.deckPort || 4777) });
                                        rows.push({ "i": "\uf0c0", "k": "GROUP", "v": s.groupLabel || "Isolated" });
                                        if (s.branch) rows.push({ "i": "\uf126", "k": "BRANCH", "v": s.branch });
                                        if (s.tokensIn > 0 || s.turns > 0) rows.push({ "i": "\uf201", "k": "TOKENS", "v": root.fmtTokens(s.tokensIn) + " in · " + root.fmtTokens(s.tokensOut) + " out · " + (s.turns || 0) + " turns" });
                                        if (s.queueLength > 0) rows.push({ "i": "\uf0ca", "k": "QUEUE", "v": String(s.queueLength) + " pending" });
                                    }
                                    if (s.subagentCount > 0) {
                                        let subt = s.subagentCount + (s.runningSubs > 0 ? (" · " + s.runningSubs + " running") : " done");
                                        let names = (s.subagentList || []).slice(0, 3).map(function (e) { return e.t; }).join(", ");
                                        rows.push({ "i": "\uf0e8", "k": "SUBS", "v": names ? (subt + " — " + names + (s.subagentCount > 3 ? ",…" : "")) : subt });
                                    }
                                    if (s.deck) {
                                        if (s.bgJobs && s.bgJobs.length > 0) rows.push({ "i": "\uf085", "k": "JOBS", "v": s.bgJobs.join(", ") });
                                        if (s.attention) rows.push({ "i": "\uf0f3", "k": "ALERT", "v": "Needs attention" });
                                    }
                                    return rows;
                                }

                                delegate: RowLayout {
                                    required property var modelData
                                    width: infoCol.width
                                    spacing: 8

                                    Text {
                                        Layout.preferredWidth: 13
                                        text: modelData.i
                                        color: theme.textDim
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        horizontalAlignment: Text.AlignHCenter
                                    }

                                    Text {
                                        Layout.preferredWidth: 48
                                        text: modelData.k
                                        color: theme.textDim
                                        font.family: theme.fontFamily
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                        font.letterSpacing: 0.9
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.v
                                        color: theme.text
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }

                    // Mini terminal peek — last pane output
                    Rectangle {
                        visible: !!(root.selectedAgent && root.selectedAgent.deck && root.selectedAgent.lastLine)
                        width: parent.width
                        height: 28
                        radius: 8
                        color: "#07090f"
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6

                            Text {
                                text: "❯"
                                color: "#8bd49c"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 9
                            }
                            Text {
                                width: parent.width - 20
                                text: root.selectedAgent ? (root.selectedAgent.lastLine || "") : ""
                                color: "#93b88f"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: root.actionError !== ""
                text: root.actionError
                color: "#ff453a"
                font.family: theme.fontFamily
                font.pixelSize: 9
                elide: Text.ElideRight
            }

            // Action Buttons: Focus & Close
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    visible: !(root.selectedAgent && root.selectedAgent.browser)
                    radius: 8
                    color: closeMa.containsMouse ? Qt.rgba(255/255, 69/255, 58/255, 0.30) : Qt.rgba(255/255, 69/255, 58/255, 0.16)
                    border.width: 1
                    border.color: Qt.rgba(255/255, 69/255, 58/255, 0.50)

                    Text {
                        anchors.centerIn: parent
                        text: root.actionBusy ? "…" : "Close"
                        color: "#ff453a"
                        font.family: theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: closeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.selectedAgent && root.selectedAgent.deck && root.selectedAgent.paneId) {
                                root.runAgentAction("close-deck-pane", root.selectedAgent.paneId + ":" + (root.selectedAgent.deckPort || 4777));
                            } else if (root.selectedAgent && root.selectedAgent.pid) {
                                root.runAgentAction("kill", root.selectedAgent.pid);
                            }
                        }
                    }
                }
            }
        }
    }
}
