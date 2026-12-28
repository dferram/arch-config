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

    property var portsList: []
    property var containersList: []
    property bool dockerRunning: false
    property var selectedItem: null
    property string closingKey: ""
    property string actionError: ""

    function iconForKey(key, isDocker) {
        if (key === "docker") return "file://" + Quickshell.shellPath("icons/docker.svg");
        if (key === "postgresql") return "file://" + Quickshell.shellPath("icons/postgresql.svg");
        if (key === "node") return "file://" + Quickshell.shellPath("icons/node.svg");
        if (key === "ollama") return "file://" + Quickshell.shellPath("icons/ollama.svg");
        if (key === "vite") {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='%23a78bfa' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'><path d='M13 2 3 14h9l-1 8 10-12h-9l1-8z' fill='%23facc15' fill-opacity='0.22'/></svg>";
        }
        if (key === "python") {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='%2338bdf8' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><path d='M12 3c-3.5 0-4 1.5-4 3.5V9h5v1H6.5C4.5 10 3 11.5 3 14s1.5 4 3.5 4H8v-2.5c0-1.5 1-2.5 2.5-2.5h4c1.5 0 2.5-1 2.5-2.5V6.5C17 4.5 15.5 3 12 3z'/><circle cx='10.5' cy='6' r='0.8' fill='%23facc15' stroke='none'/><path d='M16 10v2.5c0 1.5-1 2.5-2.5 2.5h-4c-1.5 0-2.5 1-2.5 2.5v2c0 1.8 1.5 3 4.5 3s4.5-1.2 4.5-3.2V18h-4v-1h5.5c2 0 3.5-1.5 3.5-4s-1.5-4-3.5-4z' stroke='%23facc15'/></svg>";
        }
        if (key === "pgadmin") {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='%2360a5fa' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><ellipse cx='12' cy='5' rx='8' ry='3'/><path d='M4 5v6c0 1.66 3.58 3 8 3s8-1.34 8-3V5'/><path d='M4 11v6c0 1.66 3.58 3 8 3'/><circle cx='17.5' cy='17.5' r='2.5' stroke='%23facc15'/><path d='m21 21-1.5-1.5' stroke='%23facc15'/></svg>";
        }
        if (key === "sitl") {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='%2334d399' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><circle cx='6' cy='6' r='2.5'/><circle cx='18' cy='6' r='2.5'/><circle cx='6' cy='18' r='2.5'/><circle cx='18' cy='18' r='2.5'/><path d='M8 8l8 8M16 8l-8 8'/><rect x='10' y='10' width='4' height='4' rx='1' fill='%2334d399'/></svg>";
        }
        if (key === "redis") {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='%23f87171' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><path d='m12 2 9 4.5-9 4.5-9-4.5Z'/><path d='m3 12 9 4.5 9-4.5'/><path d='m3 17.5 9 4.5 9-4.5'/></svg>";
        }
        if (key === "mongodb") {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='%2334d399' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><path d='M12 22v-4'/><path d='M12 2C9 6 7 9.5 7 13a5 5 0 0 0 10 0c0-3.5-2-7-5-11Z' fill='%2334d399' fill-opacity='0.2'/></svg>";
        }
        if (key === "mysql") {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='%2338bdf8' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><ellipse cx='12' cy='5' rx='8' ry='3'/><path d='M4 5v14c0 1.66 3.58 3 8 3s8-1.34 8-3V5'/><path d='M4 12c0 1.66 3.58 3 8 3s8-1.34 8-3'/></svg>";
        }
        if (key === "web") {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='%2330d158' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><circle cx='12' cy='12' r='9'/><path d='M3 12h18'/><path d='M12 3a14 14 0 0 1 0 18 14 14 0 0 1 0-18Z'/></svg>";
        }
        if (isDocker) return "file://" + Quickshell.shellPath("icons/docker.svg");
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='%2394a3b8' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><rect x='3' y='4' width='18' height='6' rx='2'/><rect x='3' y='14' width='18' height='6' rx='2'/><circle cx='7' cy='7' r='1' fill='%2330d158' stroke='none'/><circle cx='7' cy='17' r='1' fill='%2330d158' stroke='none'/></svg>";
    }

    readonly property var combinedItems: {
        let arr = [];
        for (let i = 0; i < containersList.length; i++) {
            let c = containersList[i];
            arr.push({
                "itemKey": "docker:" + c.name,
                "kind": "docker",
                "title": c.name,
                "subtitle": c.image,
                "badge": "UP",
                "status": c.status || "",
                "ports": c.ports || "",
                "url": "",
                "isHttp": false,
                "icon": c.icon || "docker"
            });
        }
        for (let j = 0; j < portsList.length; j++) {
            let p = portsList[j];
            arr.push({
                "itemKey": "port:" + p.port,
                "kind": "port",
                "port": p.port,
                "title": ":" + p.port,
                "subtitle": p.process,
                "badge": p.isHttp ? "OPEN" : "TCP",
                "url": p.url,
                "isHttp": p.isHttp,
                "icon": p.icon || "port",
                "bind": p.bind || "*",
                "pid": p.pid || null,
                "pids": p.pids || [],
                "rawProcess": p.rawProcess || "",
                "cmdline": p.cmdline || "",
                "cwd": p.cwd || "",
                "isDocker": !!p.isDocker,
                "containerName": p.containerName || "",
                "containerImage": p.containerImage || ""
            });
        }
        return arr;
    }

    function syncSelectedItem() {
        if (!root.selectedItem) return;
        let key = root.selectedItem.itemKey;
        let items = root.combinedItems;
        for (let i = 0; i < items.length; i++) {
            if (items[i].itemKey === key) {
                root.selectedItem = items[i];
                return;
            }
        }
        root.selectedItem = null;
    }

    Process {
        id: devProc
        command: ["python3", Quickshell.shellPath("scripts/dev-env-status.py"), "ports"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt || !txt.startsWith("{")) return;
                try {
                    let d = JSON.parse(txt);
                    root.portsList = Array.isArray(d.ports) ? d.ports : [];
                    root.containersList = Array.isArray(d.containers) ? d.containers : [];
                    root.dockerRunning = !!d.dockerRunning;
                    root.syncSelectedItem();
                } catch(e) {}
            }
        }
    }

    Process {
        id: actionProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let targetKey = root.closingKey;
                root.closingKey = "";
                let txt = text.trim();
                try {
                    let d = JSON.parse(txt);
                    if (d.ok) {
                        root.actionError = "";
                        if (root.selectedItem && root.selectedItem.itemKey === targetKey) {
                            root.selectedItem = null;
                        }
                        root.refreshNow();
                    } else {
                        root.actionError = d.error || "Could not close";
                    }
                } catch(e) {
                    root.actionError = "Unexpected error";
                }
            }
        }
    }

    function closeItem(item) {
        if (!item || actionProc.running) return;
        root.actionError = "";
        root.closingKey = item.itemKey;
        if (item.kind === "port") {
            actionProc.command = ["python3", Quickshell.shellPath("scripts/dev-env-status.py"), "kill-port", String(item.port)];
        } else {
            actionProc.command = ["python3", Quickshell.shellPath("scripts/dev-env-status.py"), "stop-container", item.title];
        }
        actionProc.running = true;
    }

    function refreshNow() {
        if (!devProc.running) devProc.running = true;
    }

    Component.onCompleted: refreshNow()

    Timer {
        interval: 10000
        repeat: true
        running: root.isLive
        onTriggered: root.refreshNow()
    }

    // Drag and click-to-refresh MouseArea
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
                    text: "󰒍"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: "#ffffff"
                }
            }

            Text {
                visible: !root.isRetro
                text: "󰒍"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
                color: root.combinedItems.length > 0 ? "#30d158" : theme.textMuted
            }

            Text {
                Layout.fillWidth: true
                text: "Dev Ports"
                color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : theme.text)
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
            }

            Rectangle {
                visible: root.dockerRunning
                Layout.preferredHeight: 18
                Layout.preferredWidth: dockTxt.implicitWidth + 10
                radius: 6
                color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.16)
                border.width: 1
                border.color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.35)

                Text {
                    id: dockTxt
                    anchors.centerIn: parent
                    text: "Docker"
                    color: theme.blueLight
                    font.family: theme.fontFamily
                    font.pixelSize: 8
                    font.weight: Font.Bold
                }
            }
        }

        // Empty state
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.combinedItems.length === 0

            Column {
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "󰒍"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 22
                    color: Qt.rgba(1, 1, 1, 0.22)
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "No local servers"
                    color: theme.textMuted
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.dockerRunning ? "Docker online • 0 ports" : "Ports 3000-9999 & Docker"
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 9
                }
            }
        }

        // Active Ports & Containers List
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.combinedItems.length > 0 && root.selectedItem === null
            model: root.combinedItems
            spacing: 5
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            delegate: Rectangle {
                id: itemRow
                required property var modelData
                width: ListView.view.width
                height: 36
                radius: 9
                color: rowMa.containsMouse
                    ? (root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.08))
                    : (root.isLight ? Qt.rgba(0, 0, 0, 0.04) : Qt.rgba(1, 1, 1, 0.045))
                border.width: 1
                border.color: rowMa.containsMouse
                    ? Qt.rgba(48/255, 209/255, 88/255, 0.40)
                    : (root.isLight ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.07))

                MouseArea {
                    id: rowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.actionError = "";
                        root.selectedItem = itemRow.modelData;
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 9
                    anchors.rightMargin: 9
                    spacing: 6

                    Item {
                        Layout.preferredWidth: root.isRetro ? 24 : 16
                        Layout.preferredHeight: root.isRetro ? 24 : 16

                        Rectangle {
                            visible: root.isRetro
                            anchors.fill: parent
                            radius: 6
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#475569" }
                                GradientStop { position: 1.0; color: "#1e293b" }
                            }
                            border.width: 1
                            border.color: Qt.rgba(0, 0, 0, 0.45)
                        }

                        Image {
                            id: portItemIcon
                            anchors.centerIn: parent
                            width: root.isRetro ? 15 : 16
                            height: root.isRetro ? 15 : 16
                            sourceSize: Qt.size(32, 32)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            source: root.iconForKey(itemRow.modelData.icon, itemRow.modelData.kind === "docker")

                            ColorOverlay {
                                anchors.fill: parent
                                source: parent
                                color: "#0f172a"
                                visible: !root.isRetro && root.isLight && itemRow.modelData.icon === "ollama"
                            }
                        }

                        Rectangle {
                            visible: root.isRetro
                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                            anchors.margins: 1
                            height: parent.height * 0.45
                            radius: 5
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.40) }
                                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                            }
                        }
                    }

                    Text {
                        text: itemRow.modelData.title
                        color: root.isLight ? "#0f172a" : theme.text
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    Text {
                        Layout.fillWidth: true
                        text: itemRow.modelData.subtitle
                        elide: Text.ElideRight
                        color: root.isLight ? "#475569" : theme.textDim
                        font.family: theme.fontFamily
                        font.pixelSize: 9
                    }

                    Text {
                        text: itemRow.modelData.badge
                        color: itemRow.modelData.isHttp ? "#30d158" : theme.textMuted
                        font.family: theme.fontFamily
                        font.pixelSize: 8
                        font.weight: Font.Bold
                    }
                }
            }
        }

        // Port / Container Details View
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.selectedItem !== null
            spacing: 6

            readonly property var item: root.selectedItem || ({})
            readonly property bool isClosing: root.selectedItem && root.closingKey === root.selectedItem.itemKey

            // Detail Header
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 24
                spacing: 6

                Rectangle {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    radius: 7
                    color: backMa.containsMouse
                        ? (root.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.12))
                        : (root.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.05))

                    Text {
                        anchors.centerIn: parent
                        text: "󰁍"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        color: root.isLight ? "#0f172a" : theme.text
                    }

                    MouseArea {
                        id: backMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.actionError = "";
                            root.selectedItem = null;
                        }
                    }
                }

                Image {
                    id: selPortIcon
                    Layout.preferredWidth: 15
                    Layout.preferredHeight: 15
                    sourceSize: Qt.size(30, 30)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    source: root.selectedItem ? root.iconForKey(root.selectedItem.icon, root.selectedItem.kind === "docker") : ""

                    ColorOverlay {
                        anchors.fill: parent
                        source: parent
                        color: "#0f172a"
                        visible: root.isLight && root.selectedItem && root.selectedItem.icon === "ollama"
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.selectedItem ? root.selectedItem.title : ""
                    elide: Text.ElideRight
                    color: root.isLight ? "#0f172a" : theme.text
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }

                Text {
                    text: root.selectedItem ? root.selectedItem.badge : ""
                    color: (root.selectedItem && root.selectedItem.isHttp) ? "#30d158" : theme.textMuted
                    font.family: theme.fontFamily
                    font.pixelSize: 8
                    font.weight: Font.Bold
                }
            }

            // Scrollable Metadata
            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: detailsCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: detailsCol
                    width: parent.width
                    spacing: 4

                    Repeater {
                        model: {
                            let s = root.selectedItem;
                            if (!s) return [];
                            let rows = [];
                            if (s.kind === "port") {
                                rows.push({ "k": "Service", "v": s.subtitle || "—" });
                                rows.push({ "k": "Bind", "v": (s.bind || "*") + ":" + s.port });
                                let pidStr = s.pid ? (s.rawProcess ? s.rawProcess + " (" + s.pid + ")" : String(s.pid)) : "—";
                                rows.push({ "k": "Process", "v": pidStr });
                                if (s.isDocker && s.containerName) {
                                    rows.push({ "k": "Docker", "v": s.containerName + (s.containerImage ? " · " + s.containerImage : "") });
                                }
                                if (s.cwd) rows.push({ "k": "Dir", "v": s.cwd });
                                if (s.cmdline) rows.push({ "k": "Cmd", "v": s.cmdline });
                            } else {
                                rows.push({ "k": "Image", "v": s.subtitle || "—" });
                                if (s.status) rows.push({ "k": "Status", "v": s.status });
                                if (s.ports) rows.push({ "k": "Ports", "v": s.ports });
                            }
                            return rows;
                        }

                        delegate: RowLayout {
                            required property var modelData
                            width: detailsCol.width
                            spacing: 6

                            Text {
                                Layout.preferredWidth: 48
                                Layout.alignment: Qt.AlignTop
                                text: modelData.k
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.v
                                color: theme.text
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 9
                                wrapMode: Text.WrapAnywhere
                            }
                        }
                    }
                }
            }

            // Inline error if kill/stop failed
            Text {
                Layout.fillWidth: true
                visible: root.actionError !== ""
                text: root.actionError
                color: "#ff453a"
                font.family: theme.fontFamily
                font.pixelSize: 9
                elide: Text.ElideRight
            }

            // Action Buttons
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                spacing: 6

                Rectangle {
                    visible: !!(root.selectedItem && root.selectedItem.isHttp && root.selectedItem.url)
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    radius: 8
                    color: openMa.containsMouse ? Qt.rgba(48/255, 209/255, 88/255, 0.25) : Qt.rgba(48/255, 209/255, 88/255, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(48/255, 209/255, 88/255, 0.45)

                    Text {
                        anchors.centerIn: parent
                        text: "Open"
                        color: "#30d158"
                        font.family: theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: openMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.selectedItem && root.selectedItem.url) {
                                Quickshell.execDetached(["xdg-open", root.selectedItem.url]);
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    radius: 8
                    color: killMa.containsMouse ? Qt.rgba(255/255, 69/255, 58/255, 0.30) : Qt.rgba(255/255, 69/255, 58/255, 0.16)
                    border.width: 1
                    border.color: Qt.rgba(255/255, 69/255, 58/255, 0.50)

                    Text {
                        anchors.centerIn: parent
                        text: {
                            if (root.selectedItem && root.closingKey === root.selectedItem.itemKey) return "Closing…";
                            return (root.selectedItem && root.selectedItem.kind === "docker") ? "Stop" : "Close";
                        }
                        color: "#ff453a"
                        font.family: theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: killMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.selectedItem) root.closeItem(root.selectedItem);
                        }
                    }
                }
            }
        }
    }
}
