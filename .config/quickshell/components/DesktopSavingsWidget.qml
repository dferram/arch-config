import QtQuick

// Pay set aside over the savings period; each month adds itself. A tap on the figures hides them.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 211
    retroTitle: "Saved"

    readonly property var savings: goals.status ? goals.status.savings : null
    property bool hideAmounts: false

    function money(v) {
        return hideAmounts ? "$•••" : "$" + Number(v).toLocaleString(Qt.locale("en_US"), "f", 0);
    }

    GoalsData {
        id: goals
        isLive: root.isLive
    }

    readonly property color green: isLight ? "#15803d" : "#4ade80"

    function monthName(key) {
        return Qt.locale("en_US").toString(new Date(key.slice(0, 4), key.slice(5) - 1, 1), "MMMM yyyy");
    }

    WidgetDragArea {
        idleCursor: Qt.PointingHandCursor
        onTapped: if (!root.editing) root.hideAmounts = !root.hideAmounts
    }

    Item {
        anchors.fill: parent
        anchors.margins: root.isRetro ? 18 : 24
        anchors.topMargin: root.isRetro ? 12 : 24
        visible: root.savings !== null

        Text {
            id: label
            visible: !root.isRetro
            text: "Saved"
            color: root.inkMuted
            font.family: root.fontFamily
            font.pixelSize: 17
        }
        Text {
            anchors.top: root.isRetro ? parent.top : label.bottom
            text: root.savings ? root.money(root.savings.saved) : ""
            color: root.ink
            font.family: root.fontFamily
            font.pixelSize: 50
            font.weight: Font.Bold
            font.features: { "tnum": 1 }
        }

        Rectangle {
            id: bar
            readonly property real progress: root.savings && root.savings.goal > 0 ? Math.min(1, root.savings.saved / root.savings.goal) : 0
            anchors.bottom: goal.top
            anchors.bottomMargin: 14
            width: parent.width
            height: root.isRetro ? 24 : 12
            radius: 6
            color: root.isRetro ? "transparent" : root.track

            RetroProgressBar {
                visible: root.isRetro
                anchors.fill: parent
                isRetro: true
                isLight: root.isLight
                level: 3
                value: bar.progress * 100
            }

            Rectangle {
                visible: !root.isRetro && bar.progress > 0
                width: Math.max(height, parent.width * bar.progress)
                height: parent.height
                radius: 6
                color: root.green
                Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            }
        }

        Text {
            id: goal
            anchors.bottom: parent.bottom
            text: root.savings ? root.money(root.savings.goal) + " by " + root.monthName(root.savings.months[root.savings.months.length - 1].key) : ""
            color: root.inkMuted
            font.family: root.fontFamily
            font.pixelSize: 15
        }
    }
}
