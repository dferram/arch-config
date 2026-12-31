import QtQuick
import QtQuick.Layouts

// One tile per daily habit: the streak and this week, Monday to Sunday.
// A tap anywhere on the tile logs today or takes it back.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 211
    retroTitle: "Habits"

    readonly property var weekdays: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    readonly property color red: isLight ? "#d92b28" : "#ff4b4b"
    readonly property color doneFill: isRetro ? "#c8382e" : Qt.rgba(0.94, 0.23, 0.22, 0.66)
    readonly property color doneInk: "#ffffff"

    GoalsData {
        id: goals
        isLive: root.isLive
        syncs: true
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: root.isRetro ? 12 : 16
        spacing: root.isRetro ? 8 : 10

        Repeater {
            model: goals.status ? goals.status.habits.filter(h => h.per_week >= 7) : []

            delegate: Rectangle {
                id: tile
                required property var modelData
                readonly property bool done: modelData.done_today
                readonly property color ink: done ? root.doneInk : root.ink
                readonly property color inkMuted: done ? root.doneInk : root.inkMuted

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                radius: root.wellRadius
                border.width: root.isRetro ? 0 : 1
                border.color: Qt.rgba(1, 1, 1, 0.11)
                color: done ? (tileArea.containsMouse ? Qt.lighter(root.doneFill, 1.1) : root.doneFill) : (tileArea.containsMouse ? root.wellHover : root.well)
                Behavior on color { ColorAnimation { duration: 140 } }

                GoalsGroup {
                    visible: root.isRetro
                    anchors.fill: parent
                    card: root
                    hovered: tileArea.containsMouse
                    fill: tile.done ? root.doneFill : "transparent"
                }

                WidgetDragArea {
                    id: tileArea
                    idleCursor: Qt.PointingHandCursor
                    onTapped: if (!root.editing) goals.run(["toggle", tile.modelData.id, "today"])
                }

                // Dark in Light, where the white AWS lettering would vanish
                Rectangle {
                    id: logo
                    border.width: root.isRetro ? 1 : 0
                    border.color: root.isLight ? Qt.rgba(0, 0, 0, 0.35) : Qt.rgba(1, 1, 1, 0.18)
                    x: 14
                    y: 14
                    width: 30
                    height: 30
                    radius: 8
                    color: root.isLight ? "#1e293b" : (root.isRetro ? "#2a2a2d" : Qt.rgba(0, 0, 0, 0.28))

                    ReminderCategoryIcon {
                        anchors.centerIn: parent
                        visible: tile.modelData.id !== "read"
                        boxSize: 20
                        category: tile.modelData.category
                        title: tile.modelData.title
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: tile.modelData.id === "read"
                        text: "󰗚"
                        color: "#ffffff"
                        font.family: "GeistMono Nerd Font Propo"
                        font.pixelSize: 18
                    }
                    Rectangle {
                        visible: root.isRetro
                        x: 1
                        y: 1
                        width: parent.width - 2
                        height: parent.height / 2 - 1
                        radius: 7
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.42) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.08) }
                        }
                    }
                }

                GoalsCheck {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: logo.verticalCenter
                    card: root
                    tint: root.doneInk
                    done: tile.done
                    hovered: tileArea.containsMouse
                    font.pixelSize: 30
                }

                Text {
                    x: 14
                    anchors.bottom: count.top
                    anchors.bottomMargin: -2
                    width: parent.width - 28
                    text: tile.modelData.name
                    color: tile.inkMuted
                    font.family: root.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                Text {
                    id: count
                    x: 14
                    anchors.bottom: week.top
                    anchors.bottomMargin: 10
                    text: tile.modelData.streak
                    color: tile.ink
                    font.family: root.fontFamily
                    font.pixelSize: 40
                    font.weight: Font.Bold
                    font.features: { "tnum": 1 }
                }
                Text {
                    anchors.left: count.right
                    anchors.leftMargin: 6
                    anchors.baseline: count.baseline
                    readonly property bool lost: tile.modelData.lost_streak > 0
                    text: lost ? "Yesterday?" : (tile.modelData.streak === 1 ? "day" : "days")
                    color: lost && !tile.done ? root.red : tile.inkMuted
                    font.family: root.fontFamily
                    font.pixelSize: 14

                    WidgetDragArea {
                        enabled: parent.lost
                        anchors.margins: -8
                        idleCursor: Qt.PointingHandCursor
                        onTapped: if (!root.editing) goals.run(["toggle", tile.modelData.id, "yesterday"])
                    }
                }

                Row {
                    id: week
                    x: 14
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 16
                    spacing: 4

                    Repeater {
                        model: root.weekdays

                        delegate: Rectangle {
                            required property string modelData
                            width: (tile.width - 28 - 6 * week.spacing) / 7
                            height: 6
                            radius: 3
                            readonly property bool logged: tile.modelData.week.some(d => d.label === modelData)
                            color: tile.done ? root.doneInk : (logged ? root.red : (root.isRetro && !root.isLight ? "#3a3f48" : root.track))
                            opacity: tile.done && !logged ? 0.28 : 1
                        }
                    }
                }
            }
        }
    }
}
