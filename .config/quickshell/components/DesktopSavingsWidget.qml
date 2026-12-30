import QtQuick

// Pay set aside this year. The ring logs the month; a tap on the figures hides them.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 211

    readonly property var savings: goals.status ? goals.status.savings : null
    readonly property var openMonths: savings ? savings.months.filter(m => m.open) : []
    // The oldest month still missing, or else the latest one, which can be undone
    readonly property var month: openMonths.find(m => !m.done) || openMonths[openMonths.length - 1] || null
    property bool hideAmounts: false

    function money(v) {
        return hideAmounts ? "$•••" : "$" + Number(v).toLocaleString(Qt.locale("en_US"), "f", 0);
    }

    GoalsData {
        id: goals
        isLive: root.isLive
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: 26
        anchors.rightMargin: 26
        anchors.topMargin: 24
        anchors.bottomMargin: 22
        visible: root.savings !== null

        Column {
            id: savedCol

            Text {
                text: "Saved in " + (goals.status ? goals.status.year : "")
                color: root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 18
            }
            Text {
                text: root.savings ? root.money(root.savings.saved) : ""
                color: root.ink
                font.family: root.fontFamily
                font.pixelSize: 36
                font.weight: Font.Bold
                font.features: { "tnum": 1 }
            }
        }

        Column {
            anchors.right: parent.right

            Text {
                anchors.right: parent.right
                text: root.savings ? root.savings.percent + "% each month" : ""
                color: root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 18
            }
            Text {
                anchors.right: parent.right
                text: root.savings ? root.money(root.savings.monthly) : ""
                color: root.ink
                font.family: root.fontFamily
                font.pixelSize: 36
                font.weight: Font.Bold
                font.features: { "tnum": 1 }
            }
        }

        WidgetDragArea {
            anchors.fill: undefined
            width: parent.width
            height: savedCol.height
            idleCursor: Qt.PointingHandCursor
            onTapped: if (!root.editing) root.hideAmounts = !root.hideAmounts
        }

        Rectangle {
            y: savedCol.height + (footer.y - savedCol.height - height) / 2
            width: parent.width
            height: 12
            radius: 6
            color: root.track

            Rectangle {
                width: marker.x + marker.width
                height: parent.height
                radius: 6
                visible: marker.x > 0
                color: root.isLight ? "#15803d" : "#4ade80"
            }
            Rectangle {
                id: marker
                x: (parent.width - width) * (root.savings ? root.savings.months_saved / 12 : 0)
                anchors.verticalCenter: parent.verticalCenter
                width: 3
                height: 20
                radius: 1.5
                color: root.ink
                Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            }
        }

        Item {
            id: footer
            anchors.bottom: parent.bottom
            width: parent.width
            height: 26

            GoalsCheck {
                id: check
                anchors.verticalCenter: parent.verticalCenter
                visible: root.month !== null
                card: root
                done: root.month !== null && root.month.done
            }
            Text {
                anchors.left: parent.left
                anchors.leftMargin: check.visible ? check.width + 10 : 0
                anchors.verticalCenter: parent.verticalCenter
                text: root.month ? root.month.name : "Starts Jan 1"
                color: root.month ? root.ink : root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 18
            }
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.savings ? "Goal: " + root.money(root.savings.goal) : ""
                color: root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 18
            }

            WidgetDragArea {
                anchors.fill: undefined
                y: -8
                width: parent.width / 2
                height: parent.height + 16
                enabled: root.month !== null
                idleCursor: Qt.PointingHandCursor
                onTapped: if (!root.editing && root.month) goals.run(["toggle-month", root.month.key])
            }
        }
    }
}
