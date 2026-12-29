import QtQuick

// Quiet open and close motion shared by the bar popups and the desktop widgets.
QtObject {
    id: motion

    property bool open: false
    property int openDuration: 320
    property int closeDuration: 220
    property real progress: 0
    property real fade: 0

    function run() {
        if (open) {
            closing.stop();
            opening.restart();
        } else {
            opening.stop();
            closing.restart();
        }
    }
    onOpenChanged: run()
    Component.onCompleted: if (open) run()

    property ParallelAnimation opening: ParallelAnimation {
        NumberAnimation { target: motion; property: "progress"; to: 1; duration: motion.openDuration; easing.type: Easing.OutQuint }
        NumberAnimation { target: motion; property: "fade"; to: 1; duration: motion.openDuration * 0.7; easing.type: Easing.OutCubic }
    }
    property ParallelAnimation closing: ParallelAnimation {
        NumberAnimation { target: motion; property: "progress"; to: 0; duration: motion.closeDuration; easing.type: Easing.InOutCubic }
        NumberAnimation { target: motion; property: "fade"; to: 0; duration: motion.closeDuration; easing.type: Easing.InOutQuad }
    }
}
