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

    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    property var sitesList: []
    property int downCount: 0
    property string errorText: ""
    property bool loaded: false
    property bool offline: false
    readonly property int slowCount: sitesList.filter(s => s.state === "slow").length
    readonly property string headerGlyph: "󰖟"

    function stateGlyph(state) {
        return { "down": "󰅖", "slow": "󰔟" }[state] || "󰄬";
    }

    function stateColor(state) {
        if (state === "down") return theme.red;
        if (state === "slow") return theme.yellow;
        return theme.textDim;
    }

    function applyStatus(text) {
        let txt = text.trim();
        if (!txt || !txt.startsWith("{")) return;
        try {
            let d = JSON.parse(txt);
            root.sitesList = Array.isArray(d.sites) ? d.sites : [];
            root.downCount = d.down || 0;
            root.errorText = d.error || "";
            root.offline = !!d.offline;
            root.loaded = true;
        } catch(e) {}
    }

    Process {
        id: deployProc
        onRunningChanged: if (!running) root.loaded = true
        command: ["python3", Quickshell.shellPath("scripts/deploy-status.py"), "get"]
        running: false
        stdout: StdioCollector { onStreamFinished: root.applyStatus(text) }
    }

    Process {
        id: forceProc
        command: ["python3", Quickshell.shellPath("scripts/deploy-status.py"), "get", "--force"]
        stdout: StdioCollector { onStreamFinished: root.applyStatus(text) }
    }

    function refreshNow() {
        if (!deployProc.running) deployProc.running = true;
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
                    GradientStop { position: 0.0; color: root.isLight ? "#6e93c2" : "#5a6b82" }
                    GradientStop { position: 1.0; color: root.isLight ? "#4c70a1" : "#33415a" }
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
                text: "Deploys"
                color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : theme.text)
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
            }

            Text {
                visible: root.sitesList.length > 0
                text: root.downCount > 0 ? root.downCount + " down"
                    : (root.slowCount > 0 ? root.slowCount + " slow" : "All up")
                color: root.isRetro && root.isLight ? "#ffffff"
                    : (root.downCount > 0 ? theme.red
                    : (root.slowCount > 0 ? theme.yellow
                    : (root.isRetro ? Qt.rgba(1, 1, 1, 0.85) : theme.textDim)))
                font.family: theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }

            Text {
                visible: root.offline && root.sitesList.length > 0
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
            visible: root.sitesList.length === 0
            enabled: root.loaded
            opacity: root.loaded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }

            Text {
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: root.errorText || (root.offline ? "No connection" : "No deployed sites found")
                color: theme.textDim
                font.family: theme.fontFamily
                font.pixelSize: 11
            }
        }

        ListView {
            enabled: root.loaded
            opacity: root.loaded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: root.isRetro ? 5 : 0
            visible: root.sitesList.length > 0
            model: root.sitesList
            spacing: 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            snapMode: ListView.SnapToItem

            delegate: Item {
                id: siteRow
                required property var modelData
                required property int index
                readonly property bool certExpiring: typeof modelData.certDays === "number" && modelData.certDays <= 14
                width: ListView.view.width
                // Whole rows only: the rest scroll
                height: Math.min(40, ListView.view.height / Math.min(root.sitesList.length, Math.max(1, Math.floor(ListView.view.height / 34))))

                Rectangle {
                    width: parent.width
                    height: 1
                    visible: siteRow.index > 0
                    color: root.isRetro ? (root.isLight ? "#e2e6ec" : "#233042")
                                        : (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : theme.borderSubtle)
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: 2
                    anchors.bottomMargin: 1
                    radius: 6
                    visible: siteRowMa.containsMouse
                    color: root.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.08)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 2
                    anchors.rightMargin: 2
                    spacing: 9

                    Rectangle {
                        readonly property color tint: siteRow.modelData.state === "up" ? theme.green : root.stateColor(siteRow.modelData.state)
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                        radius: 7
                        color: Qt.alpha(tint, 0.16)
                        border.width: 1
                        border.color: Qt.alpha(tint, 0.42)

                        Text {
                            anchors.centerIn: parent
                            text: root.stateGlyph(siteRow.modelData.state)
                            color: parent.tint
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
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
                                text: siteRow.modelData.name
                                elide: Text.ElideRight
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }

                            // Recent checks, newest on the right, once one of them was down or slow
                            Row {
                                visible: (siteRow.modelData.history || []).some(ms => ms < 0 || ms > 2000)
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 2

                                Repeater {
                                    model: siteRow.modelData.history || []

                                    Item {
                                        id: tick
                                        required property int modelData
                                        readonly property string checkState: modelData < 0 ? "down" : (modelData > 2000 ? "slow" : "up")
                                        width: 3
                                        height: 10

                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            width: parent.width
                                            height: tick.checkState === "up" ? 5 : 10
                                            radius: 1
                                            color: root.stateColor(tick.checkState)
                                            opacity: tick.checkState === "up" ? 0.6 : 1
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
                                text: !siteRow.certExpiring ? siteRow.modelData.host
                                    : (siteRow.modelData.certDays < 0 ? "Certificate expired"
                                    : "Certificate expires in " + siteRow.modelData.certDays + (siteRow.modelData.certDays === 1 ? " day" : " days"))
                                elide: Text.ElideMiddle
                                color: siteRow.certExpiring ? theme.yellow : theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                            }

                            Text {
                                text: siteRow.modelData.error || siteRow.modelData.ms + " ms"
                                color: siteRow.modelData.error ? theme.red : theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.features: { "tnum": 1 }
                            }
                        }
                    }
                }

                MouseArea {
                    id: siteRowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (/^https?:\/\//.test(siteRow.modelData.url)) Quickshell.execDetached(["xdg-open", siteRow.modelData.url])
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
