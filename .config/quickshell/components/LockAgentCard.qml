import QtQuick
import Quickshell
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }
    property var agents: []
    property bool available: false
    property color accent: theme.blue
    property bool isRetro: false
    property bool isLight: false
    // Use the exact asset paths used by WorkspacesWidget.
    function iconFor(agent) {
        if (agent.name === "Devin") return Paths.icons + "devin-desktop.png";
        if (agent.icon) return "file://" + Quickshell.env("HOME") + "/.local/share/icons/" + (agent.icon === "claude.png" ? Season.claudeIcon : agent.icon);
        return "";
    }
    radius: root.isRetro ? 12 : 16
    color: root.isRetro ? "transparent" : (root.isLight ? Qt.rgba(0.90, 0.94, 1.0, 0.42) : theme.popupBg)
    border.width: root.isRetro ? 0 : 1
    border.color: theme.border
    clip: true

    PopupThemeBackdrop {
        isRetro: root.isRetro
        isLight: theme.isLight
        cardRadius: root.radius
        retroHeaderHeight: 40
    }

    Column {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.isRetro ? 9 : 18
        spacing: 5
        Text {
            x: root.isRetro ? (parent.width - implicitWidth) / 2 : 0
            text: "AI agents"
            color: root.isRetro ? "#ffffff" : theme.text
            font.family: theme.fontFamily
            font.pixelSize: 16
            font.weight: root.isRetro ? Font.Bold : Font.DemiBold
        }
        Text {
            visible: !root.isRetro
            x: 0
            width: parent.width
            text: root.agents.length ? "Local sessions & services" : "Terminal & editor activity"
            color: theme.textDim
            font.family: theme.fontFamily
            font.pixelSize: 11
            elide: Text.ElideRight
        }
    }

    Text {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 20
        visible: root.agents.length === 0
        text: root.available ? "No agents detected" : "Status unavailable"
        color: theme.textMuted
        font.family: theme.fontFamily
        font.pixelSize: 13
    }

    ListView {
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 16
        spacing: 8
        clip: true
        model: root.agents
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            required property var modelData
            width: ListView.view.width
            height: 72
            radius: root.isRetro ? 8 : 10
            color: root.isRetro ? Qt.rgba(0, 0, 0, 0.30) : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.07)
            border.width: root.isRetro ? 1 : 0
            border.color: root.isRetro ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
            Row {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10
                Rectangle {
                    visible: !!modelData.groupColor
                    width: 4
                    height: parent.height - 16
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 2
                    color: modelData.groupColor || "transparent"
                }
                Item {
                    width: 30
                    height: parent.height
                    Item {
                        anchors.centerIn: parent
                        width: 28; height: 28
                        Image {
                            id: agentIcon
                            objectName: "agentIcon"
                            anchors.centerIn: parent
                            width: 24; height: 24
                            source: root.iconFor(modelData)
                            sourceSize: Qt.size(64, 64)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: agentIcon.source.toString() === "" || agentIcon.status === Image.Error
                            text: "AI"
                            color: root.accent
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                        // Same kitty terminal sub-badge as the agent widget icons.
                        Rectangle {
                            objectName: "terminalBadge"
                            visible: modelData.source === "Terminal" || modelData.source === "Editor terminal"
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            width: 13; height: 12
                            radius: 3
                            color: "#0a0c14"
                            border.width: 0
                            z: 3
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
                    }
                }
                Column {
                    width: parent.width - 40
                    spacing: 3
                    Text {
                        width: parent.width
                        text: modelData.name + (modelData.count > 1 ? " ×" + modelData.count : "")
                        elide: Text.ElideRight
                        color: theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: (modelData.deck && modelData.groupLabel ? modelData.groupLabel + " · " : "")
                              + ((modelData.project || modelData.cwd) || modelData.source)
                        color: theme.textMuted
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                    }
                    Text {
                        text: modelData.state
                        color: root.accent
                        font.family: theme.fontFamily
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
}
