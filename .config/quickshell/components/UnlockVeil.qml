import QtQuick
import Quickshell
import Quickshell.Wayland

// The compositor cannot fade a session lock. The lock screen ends on the plain wallpaper; this
// layer waits under it with the same picture and fades away once the session is unlocked.
PanelWindow {
    id: veil

    required property var modelData
    required property LockContext ctx

    screen: modelData
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:unlock"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    color: "transparent"
    visible: false

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function cover() {
        fade.stop();
        limit.stop();
        wall.opacity = 1;
        visible = true;
    }
    Component.onCompleted: if (ctx.leaving) cover()

    Connections {
        target: veil.ctx
        function onLeavingChanged() {
            if (veil.ctx.leaving) {
                veil.cover();
            } else if (veil.ctx.locked) {
                veil.visible = false;
            }
        }
        function onLockedChanged() {
            if (veil.ctx.locked) {
                fade.stop();
                limit.stop();
                veil.visible = false;
            } else if (veil.visible) {
                fade.restart();
                limit.restart();
            }
        }
    }

    Image {
        id: wall
        anchors.fill: parent
        source: veil.ctx.locked || veil.visible ? veil.ctx.wallpaperUrl : ""
        sourceSize: Qt.size(4096, 4096)    // as in LockSurface, so both share one decoded picture
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    NumberAnimation {
        id: fade
        target: wall
        property: "opacity"
        to: 0
        duration: 480
        easing.type: Easing.InOutQuad
        onFinished: veil.visible = false
    }

    // Never leave the picture over the desktop, even if the fade gets no frames
    Timer {
        id: limit
        interval: 1200
        onTriggered: veil.visible = false
    }
}
