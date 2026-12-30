import QtQuick
import QtQuick.Layouts

// Weekly habits: one frame per session. Tap an empty frame to log one, a filled one to take it back.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 211

    GoalsData {
        id: goals
        isLive: root.isLive
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        anchors.topMargin: 20
        anchors.bottomMargin: 18
        spacing: 20

        Repeater {
            model: goals.status ? goals.status.habits.filter(h => h.per_week < 7) : []

            delegate: ColumnLayout {
                id: group
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: modelData.per_week
                spacing: 10

                Text {
                    text: group.modelData.name + "s"
                    color: root.ink
                    font.family: root.fontFamily
                    font.pixelSize: 17
                    font.weight: Font.Medium
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    Repeater {
                        model: Math.max(group.modelData.per_week, group.modelData.week.length)

                        delegate: Rectangle {
                            id: frame
                            required property int index
                            readonly property var session: group.modelData.week[index] || null

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: root.wellRadius
                            readonly property color empty: root.isLight ? "#dbe4f5" : "#1a2133"
                            color: session ? "#7c9cf5" : (frameArea.containsMouse ? Qt.lighter(empty, root.isLight ? 1.04 : 1.3) : empty)
                            Behavior on color { ColorAnimation { duration: 140 } }

                            WidgetDragArea {
                                id: frameArea
                                idleCursor: Qt.PointingHandCursor
                                onTapped: {
                                    if (root.editing) return;
                                    goals.run(frame.session
                                        ? ["toggle", group.modelData.id, frame.session.date]
                                        : ["log-week", group.modelData.id]);
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 2

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "󰇦"
                                    font.family: "GeistMono Nerd Font Propo"
                                    font.pixelSize: 28
                                    color: frame.session ? "#0d1220" : (root.isLight ? "#4a63a8" : "#a9b9e8")
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: frame.session !== null
                                    text: frame.session ? frame.session.label : ""
                                    color: "#0d1220"
                                    font.family: root.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: group.modelData.week.length + " of " + group.modelData.per_week
                        color: root.inkMuted
                        font.family: root.fontFamily
                        font.pixelSize: 17
                    }
                    Text {
                        text: group.modelData.streak > 0 ? group.modelData.streak + "-week streak" : "Resets Monday"
                        color: root.inkMuted
                        font.family: root.fontFamily
                        font.pixelSize: 17
                    }
                }
            }
        }
    }
}
