import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: win

    required property var modelData
    required property var capture
    property bool isRetro: false
    property bool isLight: false

    screen: modelData
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:capture"
    WlrLayershell.keyboardFocus: capture.active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: capture.active

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Loader {
        anchors.fill: parent
        active: win.capture.active
        focus: true

        sourceComponent: CaptureSurface {
            id: surface
            readonly property string monitor: win.screen ? win.screen.name : ""

            frameSource: "file:///tmp/.shot_freeze_" + win.capture.token + "_" + monitor + ".ppm"
            kind: win.capture.kind
            shape: win.capture.shape
            audio: win.capture.audio
            showToolbar: monitor === win.capture.focusedMonitor
            windows: win.capture.windows[monitor] || []
            isRetro: win.isRetro
            isLight: win.isLight

            onKindChosen: (kind) => win.capture.kind = kind
            onShapeChosen: (shape) => win.capture.shape = shape
            onAudioToggled: win.capture.toggleAudio()
            onPicked: (x, y, w, h) => win.capture.capture(monitor, x, y, w, h)
            onColorPicked: (hex) => win.capture.pickColor(hex)
            onColorKey: (dx, dy, pick) => win.capture.colorKey(dx, dy, pick)
            onPointerEntered: {
                win.capture.hoveredMonitor = monitor;
                win.capture.hoveredSurface = surface;
            }
            onScreenRequested: win.capture.captureScreen()
            onCancelled: win.capture.cancel()
            onFrameLost: if (showToolbar) win.capture.cancel()
        }
    }
}
