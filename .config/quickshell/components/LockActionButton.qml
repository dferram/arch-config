import QtQuick

// Small glass icon at the edge of the password view; its label opens on hover. With confirm set,
// the first click asks and a second one within three seconds triggers.
Item {
    id: button

    property string icon: ""      // SVG shapes on a 24 px grid
    property string label: ""
    property bool shown: false
    property bool confirm: false
    property Item lensSource: null
    readonly property bool asking: askTimer.running
    readonly property bool expanded: area.containsMouse || asking
    signal triggered()

    width: 34 + (expanded ? text.implicitWidth + 12 : 0)
    height: 34
    z: 30
    opacity: shown ? (expanded ? 1.0 : 0.6) : 0.0
    visible: opacity > 0.01
    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    onShownChanged: askTimer.stop()

    Timer { id: askTimer; interval: 3000 }

    GlassCapsule {
        anchors.fill: parent
        lensSource: button.lensSource
        lensRect: Qt.rect(button.x, button.y, button.width, button.height)
    }

    Image {
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 14
        height: 14
        source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='48' height='48' fill='none' stroke='%23ffffff' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'>" + button.icon + "</svg>"
        fillMode: Image.PreserveAspectFit
    }

    Item {
        x: 32
        width: Math.max(0, parent.width - 44)
        height: parent.height
        clip: true

        Text {
            id: text
            anchors.verticalCenter: parent.verticalCenter
            text: button.asking ? button.label + "?" : button.label
            color: "#ffffff"
            font.family: "sans-serif"
            font.pixelSize: 11
            font.weight: Font.Medium
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: button.shown
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onClicked: {
            if (button.confirm && !button.asking) {
                askTimer.restart();
                return;
            }
            askTimer.stop();
            button.triggered();
        }
    }
}
