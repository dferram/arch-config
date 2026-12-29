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

    property var checksList: []
    property int issueCount: 0
    property bool loaded: false
    readonly property bool hasBad: checksList.some(c => c.state === "bad")
    readonly property string headerGlyph: "󰓙"

    function checkGlyph(id) {
        return { "services": "󰒓", "crashes": "󰃤", "memory": "󰍛", "disk": "󰋊", "battery": "󰁹", "kernel": "󰌽" }[id] || "󰓙";
    }

    function checkCommand(id) {
        return {
            "services": "systemctl --failed; systemctl --user --failed",
            "crashes": "coredumpctl list --since -24h",
            "memory": "if command -v btop >/dev/null; then btop; else free -h; fi",
            "disk": "df -h"
        }[id] || "";
    }

    function applyStatus(text) {
        let txt = text.trim();
        if (!txt || !txt.startsWith("{")) return;
        try {
            let d = JSON.parse(txt);
            root.checksList = Array.isArray(d.checks) ? d.checks : [];
            root.issueCount = d.issues || 0;
            root.loaded = true;
        } catch(e) {}
    }

    Process {
        id: healthProc
        onRunningChanged: if (!running) root.loaded = true
        command: ["python3", Quickshell.shellPath("scripts/health-status.py"), "get"]
        running: false
        stdout: StdioCollector { onStreamFinished: root.applyStatus(text) }
    }

    function refreshNow() {
        if (!healthProc.running) healthProc.running = true;
    }

    Component.onCompleted: refreshNow()

    Timer {
        interval: 60000
        repeat: true
        running: root.isLive
        onTriggered: root.refreshNow()
    }

    WidgetDragArea {}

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
                text: "System Health"
                color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : theme.text)
                font.family: theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
            }

            Text {
                visible: root.checksList.length > 0
                text: root.issueCount === 0 ? "All good" : root.issueCount + (root.issueCount === 1 ? " issue" : " issues")
                color: root.isRetro && root.isLight ? "#ffffff"
                    : (root.hasBad ? theme.red
                    : (root.issueCount > 0 ? theme.yellow
                    : (root.isRetro ? Qt.rgba(1, 1, 1, 0.85) : theme.textDim)))
                font.family: theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }

        // Empty state
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.checksList.length === 0
            enabled: root.loaded
            opacity: root.loaded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }

            Text {
                anchors.centerIn: parent
                text: "Could not check the system"
                color: theme.textDim
                font.family: theme.fontFamily
                font.pixelSize: 11
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: root.isRetro ? 3 : 0
            visible: root.checksList.length > 0
            enabled: root.loaded
            opacity: root.loaded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            spacing: 0

            Repeater {
                model: root.checksList

                Item {
                    id: checkRow
                    required property var modelData
                    required property int index
                    readonly property bool issue: modelData.state !== "ok"
                    readonly property color issueColor: modelData.state === "bad" ? theme.red : theme.yellow
                    readonly property string command: root.checkCommand(modelData.id)
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 24
                    Layout.preferredHeight: 24

                    Rectangle {
                        width: parent.width
                        height: 1
                        visible: checkRow.index > 0
                        color: root.isRetro ? (root.isLight ? "#e2e6ec" : "#233042")
                                            : (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : theme.borderSubtle)
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 2
                        anchors.bottomMargin: 1
                        radius: 6
                        visible: checkRowMa.containsMouse
                        color: root.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.08)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 2
                        anchors.rightMargin: 2
                        spacing: 8

                        Text {
                            Layout.preferredWidth: 14
                            horizontalAlignment: Text.AlignHCenter
                            text: root.checkGlyph(checkRow.modelData.id)
                            color: checkRow.issue ? checkRow.issueColor : theme.textDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 13
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: -2

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    Layout.fillWidth: true
                                    text: checkRow.modelData.title
                                    elide: Text.ElideRight
                                    color: theme.text
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    text: checkRow.modelData.value
                                    color: checkRow.issue ? checkRow.issueColor : theme.textDim
                                    font.family: theme.fontFamily
                                    font.pixelSize: 10
                                    font.features: { "tnum": 1 }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: checkRow.issue && checkRow.modelData.detail !== ""
                                text: checkRow.modelData.detail
                                elide: Text.ElideRight
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                            }
                        }
                    }

                    MouseArea {
                        id: checkRowMa
                        anchors.fill: parent
                        enabled: checkRow.command !== ""
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["kitty", "--hold", "sh", "-c", checkRow.command])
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
        variant: "rows"
        rows: 6
        rowHeight: 0
        leading: 14
        singleLine: true
        anchors.fill: parent
        anchors.topMargin: root.isRetro ? 42 : 39
        anchors.bottomMargin: 12
        anchors.leftMargin: 14
        anchors.rightMargin: 14
    }
}
