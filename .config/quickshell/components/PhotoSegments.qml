import QtQuick

// Segmented control of the photo picker. `value` is the value of the pressed option.
Rectangle {
    id: control
    required property var card
    property var options: []    // [{ label, value }]
    property var value
    property int fontSize: 12
    signal picked(var value)

    implicitHeight: 28
    radius: card.isRetro ? 6 : 8
    color: card.field
    border.width: card.isRetro ? 1 : 0
    border.color: card.line

    Row {
        id: row
        anchors.fill: parent
        anchors.margins: control.card.isRetro ? 0 : 2

        Repeater {
            model: control.options

            delegate: Item {
                id: option
                required property var modelData
                readonly property bool active: control.value === modelData.value
                width: row.width / control.options.length
                height: row.height

                Rectangle {
                    visible: !control.card.isRetro
                    anchors.fill: parent
                    radius: 6
                    color: option.active ? Qt.rgba(1, 1, 1, 0.20) : (area.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : "transparent")
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
                GoalsGroup {
                    visible: control.card.isRetro && option.active
                    anchors.fill: parent
                    radius: 6
                    card: control.card
                    fill: "#4c74ab"
                }
                Text {
                    anchors.centerIn: parent
                    width: parent.width - 4
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: option.modelData.label
                    color: option.active ? (control.card.isRetro ? "#ffffff" : control.card.ink) : control.card.inkMuted
                    font.family: control.card.fontFamily
                    font.pixelSize: option.width < 44 ? Math.min(11, control.fontSize) : control.fontSize
                    font.weight: option.active ? Font.DemiBold : Font.Medium
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: control.picked(option.modelData.value)
                }
            }
        }
    }
}
