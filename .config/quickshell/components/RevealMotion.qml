import QtQuick

// Open and close motion shared by the bar popups and the desktop widgets: a soft overshoot on the
// way in, a shorter plain ease on the way out.
QtObject {
    id: motion

    property bool open: false
    property int delay: 0
    property int openDuration: 480
    property int closeDuration: 280
    property real overshoot: 1.1
    property real progress: 0    // passes 1 for a moment while opening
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

    property SequentialAnimation opening: SequentialAnimation {
        PauseAnimation { duration: motion.delay }
        ParallelAnimation {
            NumberAnimation { target: motion; property: "progress"; to: 1; duration: motion.openDuration; easing.type: Easing.OutBack; easing.overshoot: motion.overshoot }
            NumberAnimation { target: motion; property: "fade"; to: 1; duration: motion.openDuration * 0.55; easing.type: Easing.OutCubic }
        }
    }
    property ParallelAnimation closing: ParallelAnimation {
        NumberAnimation { target: motion; property: "progress"; to: 0; duration: motion.closeDuration; easing.type: Easing.InOutCubic }
        NumberAnimation { target: motion; property: "fade"; to: 0; duration: motion.closeDuration; easing.type: Easing.InOutQuad }
    }
}
