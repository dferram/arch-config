import QtQuick
import QtQuick.Layouts

// One tile per habit. A tap anywhere on the tile logs today or takes it back.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 211

    GoalsData {
        id: goals
        isLive: root.isLive
        syncs: true
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        Repeater {
            model: goals.status ? goals.status.habits : []

            delegate: Rectangle {
                id: tile
                required property var modelData
                readonly property bool daily: modelData.per_week >= 7
                // The day or week being played: it counts before it is complete
                readonly property bool complete: daily ? modelData.done_today : modelData.week.length >= modelData.per_week
                readonly property int current: modelData.streak + (complete ? 0 : 1)

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                radius: root.wellRadius
                color: tileArea.containsMouse ? root.wellHover : root.well

                WidgetDragArea {
                    id: tileArea
                    idleCursor: Qt.PointingHandCursor
                    onTapped: if (!root.editing) goals.run(["toggle", tile.modelData.id, "today"])
                }

                Text {
                    x: 16
                    y: 14
                    width: parent.width - 28
                    text: tile.modelData.name
                    color: root.ink
                    font.family: root.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    lineHeight: 1.1
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                Row {
                    x: 16
                    anchors.bottom: check.top
                    anchors.bottomMargin: 8
                    spacing: 6

                    Text {
                        anchors.baseline: count.baseline
                        text: tile.daily ? "Day" : "Week"
                        color: root.inkMuted
                        font.family: root.fontFamily
                        font.pixelSize: 16
                    }
                    Text {
                        id: count
                        text: tile.current
                        color: root.ink
                        font.family: root.fontFamily
                        font.pixelSize: 36
                        font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                    }
                }

                GoalsCheck {
                    id: check
                    x: 16
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 16
                    card: root
                    done: tile.modelData.done_today
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: check.verticalCenter
                    visible: tile.daily && tile.modelData.lost_streak > 0
                    text: "Yesterday?"
                    color: root.inkMuted
                    font.family: root.fontFamily
                    font.pixelSize: 12

                    WidgetDragArea {
                        anchors.margins: -8
                        idleCursor: Qt.PointingHandCursor
                        onTapped: if (!root.editing) goals.run(["toggle", tile.modelData.id, "yesterday"])
                    }
                }
            }
        }
    }
}
