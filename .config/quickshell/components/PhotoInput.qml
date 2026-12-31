import QtQuick

// Text field of the photo picker.
Rectangle {
    id: field
    required property var card
    property string hint: ""
    property bool secret: false
    property alias text: input.text
    property alias active: input.activeFocus
    signal edited(string text)
    signal accepted()

    function release() { input.focus = false; }
    function grab() { input.forceActiveFocus(); }

    implicitHeight: 30
    radius: card.isRetro ? 6 : 8
    color: card.field
    border.width: 1
    border.color: input.activeFocus ? card.accent : (card.isRetro ? card.line : "transparent")

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        verticalAlignment: TextInput.AlignVCenter
        color: field.card.ink
        selectionColor: field.card.accent
        font.family: field.card.fontFamily
        font.pixelSize: 12
        selectByMouse: true
        echoMode: field.secret ? TextInput.Password : TextInput.Normal
        clip: true
        onTextEdited: field.edited(text)
        onAccepted: field.accepted()
        Keys.onEscapePressed: focus = false

        Text {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: input.text === ""
            text: field.hint
            color: field.card.inkMuted
            elide: Text.ElideRight
            font: input.font
        }
    }
}
