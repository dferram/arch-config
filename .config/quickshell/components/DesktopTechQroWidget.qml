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
    implicitHeight: 207
    width: implicitWidth
    height: implicitHeight

    radius: widgetTheme === "retro" ? 20 : theme.radius
    color: widgetTheme === "glass" ? (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass) : "transparent"
    border.color: widgetTheme === "glass" ? (isLight ? Qt.rgba(1, 1, 1, 0.72) : (hoverArea.containsMouse ? theme.border : theme.borderSubtle)) : "transparent"
    border.width: widgetTheme === "glass" ? 1 : 0
    clip: true

    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
    readonly property bool isRetro: widgetTheme === "retro"
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    WidgetThemeBackdrop {
        widgetTheme: root.widgetTheme
        widgetColorMode: root.widgetColorMode
        retroHeaderHeight: 38
        retroHeaderTop: root.activeTab === 0 ? "#243b55" : "#9a3412"
        retroHeaderBot: root.activeTab === 0 ? "#141e30" : "#431407"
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

    // 0 = Eventos (QRO & CDMX) shown first by default, 1 = Hacker News
    property int activeTab: 0
    property var eventsList: []
    property var hnList: []
    property bool loading: false

    readonly property var currentItems: activeTab === 0 ? eventsList : hnList
    readonly property var heroItem: currentItems.length > 0 ? currentItems[0] : null
    readonly property var restItems: currentItems.length > 1 ? currentItems.slice(1, 10) : []

    function iconPathFor(item) {
        if (!item) return "file://" + Quickshell.shellPath("icons/community-default.svg");
        let k = item.icon || "community-default.svg";
        return "file://" + Quickshell.shellPath("icons/" + k);
    }

    function isWhiteMonoIcon(item) {
        if (!item || !item.icon) return false;
        return item.icon === "github.svg" || item.icon === "code.svg";
    }

    function squircleColors(item) {
        let k = (item && item.icon) ? item.icon : "";
        if (k.indexOf("gdg") !== -1 || k.indexOf("google") !== -1) return { top: "#3b82f6", bot: "#1d4ed8" };
        if (k.indexOf("fof") !== -1) return { top: "#a855f7", bot: "#6b21a8" };
        if (k.indexOf("claude") !== -1) return { top: "#fb923c", bot: "#9a3412" };
        if (k.indexOf("chatgpt") !== -1) return { top: "#34d399", bot: "#065f46" };
        if (k.indexOf("github") !== -1) return { top: "#475569", bot: "#0f172a" };
        if (k.indexOf("docker") !== -1) return { top: "#38bdf8", bot: "#0369a1" };
        if (k.indexOf("node") !== -1) return { top: "#4ade80", bot: "#15803d" };
        if (k.indexOf("code") !== -1) return { top: "#818cf8", bot: "#4338ca" };
        if (root.activeTab === 1) return { top: "#fb923c", bot: "#c2410c" };
        if (item && item.city === "CDMX") return { top: "#38bdf8", bot: "#1d4ed8" };
        return { top: "#34d399", bot: "#047857" };
    }

    Process {
        id: feedProc
        command: ["python3", Quickshell.shellPath("scripts/tech-qro-feed.py")]
        running: true
        onRunningChanged: if (running) root.loading = true
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    let d = JSON.parse(text.trim());
                    if (d.events && Array.isArray(d.events)) root.eventsList = d.events;
                    else if (d.qro && Array.isArray(d.qro)) root.eventsList = d.qro;
                    if (d.hn && Array.isArray(d.hn)) root.hnList = d.hn;
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 900000
        running: root.isLive
        repeat: true
        onTriggered: if (!feedProc.running) feedProc.running = true
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        property real startX: 0
        property real startY: 0
        property bool isDragging: false
        onPressed: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                let w = root.wrapper || root.findWrapper();
                if (w && w.overlay && w.overlay.openContextMenu) w.overlay.openContextMenu(w);
                return;
            }
            let w = root.wrapper || root.findWrapper();
            let target = (w && w.parent) ? w.parent : null;
            if (target) {
                let pt = hoverArea.mapToItem(target, mouse.x, mouse.y);
                startX = pt.x; startY = pt.y;
            } else { startX = mouse.x; startY = mouse.y; }
            isDragging = false;
        }
        onPositionChanged: (mouse) => {
            if (!pressed || (mouse.buttons & Qt.LeftButton) === 0) {
                if (isDragging) { isDragging = false; let w = root.wrapper || root.findWrapper(); if (w) w.endDrag(); }
                return;
            }
            let w = root.wrapper || root.findWrapper();
            let target = (w && w.parent) ? w.parent : null;
            let cx = mouse.x, cy = mouse.y;
            if (target) { let pt = hoverArea.mapToItem(target, mouse.x, mouse.y); cx = pt.x; cy = pt.y; }
            let dx = cx - startX, dy = cy - startY;
            if (!isDragging && Math.hypot(dx, dy) > 5) { isDragging = true; if (w) w.startDrag(mouse.x, mouse.y); }
            if (isDragging && w) w.updateDrag(dx, dy);
        }
        onReleased: {
            if (isDragging) { let w = root.wrapper || root.findWrapper(); if (w) w.endDrag(); isDragging = false; }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 13
        anchors.rightMargin: 13
        anchors.topMargin: root.isRetro ? 6 : 11
        anchors.bottomMargin: 11
        spacing: root.isRetro ? 10 : 8

        // Header Row (centered vertically inside the 38px Retro header bar)
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            spacing: 8

            // iOS 6 Glossy Header Squircle Logo
            Rectangle {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                Layout.alignment: Qt.AlignVCenter
                radius: 6
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.activeTab === 0 ? "#38bdf8" : "#fb923c" }
                    GradientStop { position: 1.0; color: root.activeTab === 0 ? "#1d4ed8" : "#c2410c" }
                }
                border.width: 1
                border.color: Qt.rgba(0, 0, 0, 0.40)

                Image {
                    anchors.centerIn: parent
                    width: 15
                    height: 15
                    sourceSize: Qt.size(32, 32)
                    source: "file://" + Quickshell.shellPath(root.activeTab === 0 ? "icons/code.svg" : "icons/github.svg")
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                Rectangle {
                    visible: root.isRetro
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.margins: 1
                    height: parent.height * 0.46
                    radius: 5
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.48) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                    }
                }
            }

            Text {
                text: root.activeTab === 0 ? "Tech Events · QRO & CDMX" : "Hacker News"
                color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : "#ffffff")
                font.family: theme.fontFamily
                font.pixelSize: 12
                font.bold: true
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                elide: Text.ElideRight
            }

            // 3D Aqua / Liquid Glass Segmented Tab Switch (Eventos first!)
            Row {
                spacing: 4
                Layout.alignment: Qt.AlignVCenter

                Repeater {
                    model: [
                        { "idx": 0, "lbl": "Events" },
                        { "idx": 1, "lbl": "HN Top" }
                    ]
                    delegate: Rectangle {
                        id: tabPill
                        required property var modelData
                        readonly property bool sel: root.activeTab === modelData.idx
                        width: tabLbl.implicitWidth + 14
                        height: 22
                        radius: root.isRetro ? 11 : 7
                        color: "transparent"
                        border.width: 1
                        border.color: sel
                            ? (root.activeTab === 0 ? "#38bdf8" : "#fb923c")
                            : (root.isRetro ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(1, 1, 1, 0.14))

                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            gradient: Gradient {
                                GradientStop {
                                    position: 0.0
                                    color: tabPill.sel
                                        ? (root.activeTab === 0 ? "#0ea5e9" : "#fb923c")
                                        : (root.isRetro ? "#334155" : (root.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.08)))
                                }
                                GradientStop {
                                    position: 1.0
                                    color: tabPill.sel
                                        ? (root.activeTab === 0 ? "#0369a1" : "#c2410c")
                                        : (root.isRetro ? "#1e293b" : (root.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.06)))
                                }
                            }
                        }

                        // Aqua glossy top cap in Retro
                        Rectangle {
                            visible: root.isRetro
                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                            anchors.topMargin: 1; anchors.leftMargin: 2; anchors.rightMargin: 2
                            height: parent.height * 0.45
                            radius: height * 0.5
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.42) }
                                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.03) }
                            }
                        }

                        Text {
                            id: tabLbl
                            anchors.centerIn: parent
                            text: modelData.lbl
                            color: sel ? "#ffffff" : (root.isRetro ? "#e2e8f0" : (root.isLight ? "#334155" : theme.textSub))
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.bold: sel
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeTab = modelData.idx
                        }
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                Layout.alignment: Qt.AlignVCenter
                radius: root.isRetro ? 11 : 6
                color: refMa.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : (root.isRetro ? "#1e293b" : Qt.rgba(1, 1, 1, 0.08))
                border.width: root.isRetro ? 1 : 0
                border.color: Qt.rgba(1, 1, 1, 0.22)

                Text {
                    anchors.centerIn: parent
                    text: "󰑐"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : "#ffffff")
                }
                MouseArea {
                    id: refMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (!feedProc.running) feedProc.running = true
                }
            }
        }

        // Featured #1 Event / Story Hero Card with Glossy Logo Squircle
        Rectangle {
            id: heroBox
            visible: !!root.heroItem
            Layout.fillWidth: true
            Layout.preferredHeight: 58
            radius: root.isRetro ? 8 : 10
            color: "transparent"
            border.width: root.isRetro ? 1.2 : 1
            border.color: root.isRetro
                ? (root.isLight ? "#64748b" : "#475569")
                : (root.activeTab === 0 ? Qt.rgba(56/255, 189/255, 248/255, 0.40) : Qt.rgba(249/255, 115/255, 22/255, 0.40))
            clip: true

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    GradientStop {
                        position: 0.0
                        color: root.isRetro
                            ? (root.isLight ? "#e2e8f0" : "#1e293b")
                            : (root.activeTab === 0 ? Qt.rgba(14/255, 165/255, 233/255, root.isLight ? 0.14 : 0.20) : Qt.rgba(249/255, 115/255, 22/255, root.isLight ? 0.14 : 0.20))
                    }
                    GradientStop {
                        position: 1.0
                        color: root.isRetro
                            ? (root.isLight ? "#cbd5e1" : "#0f172a")
                            : (root.isLight ? Qt.rgba(0, 0, 0, 0.04) : Qt.rgba(0, 0, 0, 0.26))
                    }
                }
            }

            // Retro CRT-well depth: inner top shadow + bottom bevel light
            Rectangle {
                visible: root.isRetro
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                height: 6
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, root.isLight ? 0.16 : 0.50) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
            Rectangle {
                visible: root.isRetro
                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                height: 1
                color: root.isLight ? Qt.rgba(1, 1, 1, 0.65) : Qt.rgba(1, 1, 1, 0.10)
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                spacing: 9

                // Hero Logo Squircle
                Item {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    Layout.alignment: Qt.AlignVCenter

                    Rectangle {
                        id: heroSq
                        anchors.fill: parent
                        radius: 8
                        readonly property var cols: root.squircleColors(root.heroItem)
                        visible: root.isRetro
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: heroSq.cols.top }
                            GradientStop { position: 1.0; color: heroSq.cols.bot }
                        }
                        border.width: 1
                        border.color: Qt.rgba(0, 0, 0, 0.40)
                    }

                    Rectangle {
                        visible: !root.isRetro
                        anchors.fill: parent
                        radius: 8
                        color: root.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1
                        border.color: root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.12)
                    }

                    Image {
                        id: heroImg
                        anchors.centerIn: parent
                        width: 23
                        height: 23
                        sourceSize: Qt.size(48, 48)
                        source: root.iconPathFor(root.heroItem)
                        fillMode: Image.PreserveAspectFit
                        smooth: true

                        ColorOverlay {
                            anchors.fill: parent
                            source: parent
                            color: "#0f172a"
                            visible: !root.isRetro && root.isLight && root.isWhiteMonoIcon(root.heroItem)
                        }
                    }

                    Rectangle {
                        visible: root.isRetro
                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                        anchors.margins: 1
                        height: parent.height * 0.46
                        radius: 7
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.44) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: root.activeTab === 0
                            ? ("NEXT · " + (root.heroItem ? (root.heroItem.date || "") : ""))
                            : ("TOP STORY · " + (root.heroItem ? (root.heroItem.domain || "news.ycombinator.com") : ""))
                        color: root.activeTab === 0 ? (root.isLight ? "#0369a1" : (root.isRetro ? "#7dd3fc" : "#38bdf8")) : (root.isLight ? "#c2410c" : "#fb923c")
                        font.family: root.isRetro ? "JetBrainsMono Nerd Font" : theme.fontFamily
                        font.pixelSize: 9
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: root.heroItem ? (root.heroItem.title || "") : ""
                        color: root.isLight ? "#0f172a" : "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: root.activeTab === 0
                            ? (root.heroItem ? (root.heroItem.place || "") : "")
                            : ("▲ " + (root.heroItem ? (root.heroItem.score || 0) : 0) + " pts · " + (root.heroItem ? (root.heroItem.comments || 0) : 0) + " comments")
                        color: root.isLight ? "#475569" : theme.textDim
                        font.family: theme.fontFamily
                        font.pixelSize: 9
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // Event thumbnail (Meetup/Luma image) when available
                Item {
                    visible: root.activeTab === 0 && root.heroItem && (root.heroItem.thumb || "") !== ""
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    Layout.alignment: Qt.AlignVCenter

                    Image {
                        anchors.fill: parent
                        source: (root.heroItem && root.heroItem.thumb) ? root.heroItem.thumb : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        layer.enabled: true
                        layer.effect: OpacityMask {
                            maskSource: Rectangle {
                                width: 44
                                height: 44
                                radius: 9
                            }
                        }
                    }
                }

                Rectangle {
                    visible: root.activeTab === 1 || !root.heroItem || (root.heroItem.thumb || "") === ""
                    Layout.preferredWidth: heroStat.implicitWidth + 12
                    Layout.preferredHeight: 22
                    radius: root.isRetro ? 11 : 6
                    color: root.activeTab === 0
                        ? ((root.heroItem && root.heroItem.city === "CDMX") ? "#0284c7" : "#059669")
                        : "#ea580c"
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.28)

                    Text {
                        id: heroStat
                        anchors.centerIn: parent
                        text: root.activeTab === 0
                            ? (root.heroItem ? (root.heroItem.city || "QRO") : "QRO")
                            : ("▲ " + (root.heroItem ? (root.heroItem.score || 0) : 0))
                        color: "#ffffff"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 9
                        font.bold: true
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.heroItem && root.heroItem.url) {
                        Quickshell.execDetached(["xdg-open", root.heroItem.url]);
                    }
                }
            }
        }

        // Recessed Metallic / Frosted List Container
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: root.isRetro ? 8 : 9
            color: root.isRetro ? (root.isLight ? "#cbd5e1" : "#0a1019") : (root.isLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(0, 0, 0, 0.22))
            border.color: root.isRetro ? (root.isLight ? "#94a3b8" : "#334155") : (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.08))
            border.width: root.isRetro ? 1.2 : 1
            clip: true

            // Retro CRT scanline texture + inner top shadow inside the well
            Canvas {
                id: scanCanvas
                visible: root.isRetro
                anchors.fill: parent
                opacity: root.isLight ? 0.05 : 0.08
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.fillStyle = root.isLight ? "#1e293b" : "#7dd3fc";
                    for (let y = 2; y < height; y += 3) ctx.fillRect(0, y, width, 1);
                }
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
            }
            Rectangle {
                visible: root.isRetro
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                height: 7
                z: 2
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, root.isLight ? 0.14 : 0.45) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            Flickable {
                anchors.fill: parent
                anchors.margins: 5
                contentWidth: width
                contentHeight: feedCol.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Column {
                    id: feedCol
                    width: parent.width
                    spacing: 3

                    Repeater {
                        model: root.restItems

                        delegate: Rectangle {
                            id: rowItem
                            required property var modelData
                            required property int index
                            width: feedCol.width
                            height: 34
                            radius: 6
                            color: itemMa.containsMouse
                                ? (root.isLight ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.10))
                                : (root.isRetro ? (root.isLight ? "#dde4ee" : "#131c29") : (root.isLight ? Qt.rgba(0, 0, 0, 0.025) : Qt.rgba(1, 1, 1, 0.03)))
                            border.width: root.isRetro ? 1 : 0
                            border.color: root.isRetro ? (root.isLight ? "#b8c5d6" : "#1e293b") : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 8
                                spacing: 8

                                // Row Logo Squircle
                                Item {
                                    Layout.preferredWidth: 24
                                    Layout.preferredHeight: 24
                                    Layout.alignment: Qt.AlignVCenter

                                    Rectangle {
                                        id: rowSq
                                        visible: root.isRetro
                                        anchors.fill: parent
                                        radius: 6
                                        readonly property var cols: root.squircleColors(rowItem.modelData)
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: rowSq.cols.top }
                                            GradientStop { position: 1.0; color: rowSq.cols.bot }
                                        }
                                        border.width: 1
                                        border.color: Qt.rgba(0, 0, 0, 0.35)
                                    }

                                    Image {
                                        anchors.centerIn: parent
                                        width: root.isRetro ? 15 : 17
                                        height: root.isRetro ? 15 : 17
                                        sourceSize: Qt.size(32, 32)
                                        source: root.iconPathFor(rowItem.modelData)
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true

                                        ColorOverlay {
                                            anchors.fill: parent
                                            source: parent
                                            color: "#0f172a"
                                            visible: !root.isRetro && root.isLight && root.isWhiteMonoIcon(rowItem.modelData)
                                        }
                                    }

                                    Rectangle {
                                        visible: root.isRetro
                                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                        anchors.margins: 1
                                        height: parent.height * 0.45
                                        radius: 5
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.42) }
                                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                                        }
                                    }
                                }

                                // Two-line event info: title + "date · city · venue"
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        text: rowItem.modelData.title || ""
                                        color: root.isLight ? "#0f172a" : "#ffffff"
                                        font.family: theme.fontFamily
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: root.activeTab === 0
                                            ? ((rowItem.modelData.date || "") + " · " + (rowItem.modelData.place || ""))
                                            : ("▲ " + (rowItem.modelData.score || 0) + " · " + (rowItem.modelData.domain || ""))
                                        color: root.activeTab === 0
                                            ? ((rowItem.modelData.city === "CDMX") ? (root.isLight ? "#0369a1" : "#7dd3fc") : (root.isLight ? "#047857" : "#6ee7b7"))
                                            : (root.isLight ? "#9a3412" : "#fdba74")
                                        font.family: root.isRetro ? "JetBrainsMono Nerd Font" : theme.fontFamily
                                        font.pixelSize: root.isRetro ? 8 : 9
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                id: itemMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (rowItem.modelData && rowItem.modelData.url) {
                                        Quickshell.execDetached(["xdg-open", rowItem.modelData.url]);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Text {
                visible: root.currentItems.length === 0
                anchors.centerIn: parent
                text: root.loading ? "Loading..." : "No events available"
                color: root.isLight ? "#475569" : theme.textDim
                font.family: theme.fontFamily
                font.pixelSize: 11
            }
        }
    }
}
