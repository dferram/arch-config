import QtQuick

// Dated goals of the year: one card each, the next one up marked with the accent.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 438
    retroTitle: "Milestones"

    readonly property var milestones: goals.status ? goals.status.milestones : []
    readonly property int nextIndex: milestones.findIndex(m => m.days >= 0)
    readonly property color accent: isLight ? "#d97a1f" : "#f0994a"

    function prettyDate(iso) {
        const p = iso.split("-");
        return Qt.locale("en_US").toString(new Date(p[0], p[1] - 1, p[2]), "MMM d, yyyy");
    }

    GoalsData {
        id: goals
        isLive: root.isLive
    }

    Item {
        anchors.fill: parent
        anchors.margins: root.isRetro ? 14 : 18
        clip: true
        visible: goals.status !== null

        // Every milestone an equal card; only the accent rail marks which one is next
        Column {
            anchors.fill: parent
            spacing: 8

            Repeater {
                model: root.milestones

                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    clip: true
                    width: parent.width
                    height: (parent.height - 8 * (root.milestones.length - 1)) / Math.max(root.milestones.length, 1)
                    opacity: row.modelData.days < 0 ? 0.55 : 1

                    GoalsGroup {
                        anchors.fill: parent
                        visible: root.isRetro
                        card: root
                    }
                    Rectangle {
                        anchors.fill: parent
                        visible: !root.isRetro
                        radius: root.wellRadius
                        color: root.well
                        border.width: 1
                        border.color: root.divider
                    }
                    Rectangle {
                        visible: row.index === root.nextIndex
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        width: 3
                        radius: 1.5
                        color: root.accent
                    }

                    MilestoneBadge {
                        id: badge
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        width: 46
                        height: 46
                        radius: 10
                        logoWidth: 38
                        logoHeight: 32
                        card: root
                        icon: row.modelData.icon || ""
                        chip: row.modelData.chip || ""
                    }

                    Column {
                        anchors.left: badge.right
                        anchors.leftMargin: 12
                        anchors.right: count.left
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            width: parent.width
                            text: row.modelData.name
                            color: root.ink
                            font.family: root.fontFamily
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: row.modelData.note || root.prettyDate(row.modelData.date)
                            color: root.inkMuted
                            font.family: root.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }

                    Row {
                        id: count
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.modelData.days >= 0
                        spacing: 5

                        Text {
                            id: days
                            text: row.modelData.days
                            color: row.index === root.nextIndex ? root.accent : root.ink
                            font.family: root.fontFamily
                            font.pixelSize: 22
                            font.weight: Font.Bold
                            font.features: { "tnum": 1 }
                        }
                        Text {
                            anchors.baseline: days.baseline
                            text: row.modelData.days === 1 ? "day" : "days"
                            color: root.inkMuted
                            font.family: root.fontFamily
                            font.pixelSize: 11
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.modelData.days < 0
                        text: "Done"
                        color: root.inkMuted
                        font.family: root.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: root.milestones.length === 0
            text: "No milestones yet"
            color: root.inkMuted
            font.family: root.fontFamily
            font.pixelSize: 13
        }
    }
}
