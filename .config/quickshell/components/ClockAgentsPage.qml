import QtQuick
import QtQuick.Layouts

// AI agents page of the clock popup (index 5): running agent sessions.
Column {
    id: page
    required property var clock    // ClockWidget root
    required property var theme
    spacing: 10

    Rectangle {
        width: parent.width
        implicitHeight: agentsRowsCol.implicitHeight + 18
        color: theme.surface
        radius: theme.radius
        border.color: theme.borderSubtle
        border.width: 1

        Column {
            id: agentsRowsCol
            anchors.centerIn: parent
            width: parent.width - 24
            spacing: 8

            Text {
                text: "RUNNING AGENTS"
                color: theme.textDim
                font.family: theme.fontFamily
                font.pixelSize: 9
                font.weight: Font.DemiBold
                font.letterSpacing: 0.5
            }

            Repeater {
                model: clock.agentsList

                RowLayout {
                    width: parent.width
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        Layout.alignment: Qt.AlignVCenter
                        radius: 7
                        id: agentLogoBox
                        property color sc: clock.agentStateColor(modelData.state)
                        color: "transparent"
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(agentLogoBox.sc.r, agentLogoBox.sc.g, agentLogoBox.sc.b, 0.30) }
                            GradientStop { position: 1.0; color: Qt.rgba(agentLogoBox.sc.r, agentLogoBox.sc.g, agentLogoBox.sc.b, 0.08) }
                        }
                        border.color: Qt.rgba(agentLogoBox.sc.r, agentLogoBox.sc.g, agentLogoBox.sc.b, 0.5)
                        border.width: 1
                        clip: true

                        Image {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            source: clock.agentIconUri(modelData)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        text: modelData.name + ((modelData.count || 1) > 1 ? "  ×" + modelData.count : "")
                        color: theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        Layout.preferredWidth: stateChipTxt.implicitWidth + 14
                        Layout.preferredHeight: 17
                        Layout.alignment: Qt.AlignVCenter
                        radius: 8.5
                        property color sc: clock.agentStateColor(modelData.state)
                        color: Qt.rgba(sc.r, sc.g, sc.b, 0.14)
                        border.color: Qt.rgba(sc.r, sc.g, sc.b, 0.4)
                        border.width: 1

                        Text {
                            id: stateChipTxt
                            anchors.centerIn: parent
                            text: (modelData.state || "Running").toUpperCase()
                            color: parent.sc
                            font.family: theme.fontFamily
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            font.letterSpacing: 0.6
                        }
                    }
                }
            }

            Text {
                visible: clock.agentsList.length === 0
                text: "No agents running"
                color: theme.textSub
                font.family: theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }
    }
}
