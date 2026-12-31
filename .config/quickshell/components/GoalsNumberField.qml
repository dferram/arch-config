import QtQuick

// Labelled number box of the goal widgets.
Item {
    id: box
    required property var card
    property string label: ""
    property string hint: "0"
    property alias text: input.text
    property alias input: input
    signal accepted()
    signal closed()

    Text {
        id: caption
        anchors.horizontalCenter: parent.horizontalCenter
        text: box.label
        color: box.card.inkMuted
        font.family: box.card.fontFamily
        font.pixelSize: 13
    }

    Rectangle {
        anchors.top: caption.bottom
        anchors.topMargin: 6
        anchors.bottom: parent.bottom
        width: parent.width
        radius: 10
        color: box.card.isRetro ? "transparent" : box.card.well
        border.width: box.card.isRetro ? 0 : 1
        border.color: input.activeFocus ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.11)

        RetroWell {
            visible: box.card.isRetro
            anchors.fill: parent
            isRetro: true
            isLight: box.card.isLight
            hovered: input.activeFocus
        }

        TextInput {
            id: input
            anchors.fill: parent
            anchors.margins: 4
            horizontalAlignment: TextInput.AlignHCenter
            verticalAlignment: TextInput.AlignVCenter
            color: box.card.ink
            font.family: box.card.fontFamily
            font.pixelSize: 22
            font.weight: Font.Bold
            font.features: { "tnum": 1 }
            inputMethodHints: Qt.ImhDigitsOnly
            validator: IntValidator { bottom: -9999; top: 9999 }
            activeFocusOnTab: true
            selectByMouse: true
            clip: true
            onActiveFocusChanged: if (activeFocus) selectAll()
            Keys.onReturnPressed: box.accepted()
            Keys.onEnterPressed: box.accepted()
            Keys.onEscapePressed: box.closed()

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                visible: input.text === ""
                text: box.hint
                color: box.card.inkMuted
                opacity: 0.6
                font: input.font
            }
        }
    }
}
