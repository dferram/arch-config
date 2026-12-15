import QtQuick

// ==============================================================================
// CROSSFADE IMAGE — double-buffered Image that fades source swaps instead of
// hard-cutting. The incoming image loads hidden; when it reports Ready the
// pair crossfades (front in, previous out). A failed load leaves the old
// image visible.
// ==============================================================================
Item {
    id: cf

    property url source
    property int fillMode: Image.PreserveAspectCrop
    property size sourceSize: Qt.size(0, 0)
    property int fadeDuration: 900

    readonly property int status: frontImg.status
    readonly property var frontImg: flipA ? imgB : imgA
    readonly property var backImg: flipA ? imgA : imgB

    property bool flipA: false

    onSourceChanged: {
        const s = String(source);
        if (s === "" || s === String(frontImg.source) || s === String(backImg.source)) return;
        backImg.source = source;
        flipA = !flipA;
    }

    Image {
        id: imgA
        anchors.fill: parent
        fillMode: cf.fillMode
        sourceSize: cf.sourceSize
        asynchronous: true
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: cf.fadeDuration; easing.type: Easing.InOutQuad } }
        onStatusChanged: if (status === Image.Ready && cf.frontImg === imgA) { opacity = 1.0; if (cf.backImg) cf.backImg.opacity = 0.0 }
    }

    Image {
        id: imgB
        anchors.fill: parent
        fillMode: cf.fillMode
        sourceSize: cf.sourceSize
        asynchronous: true
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: cf.fadeDuration; easing.type: Easing.InOutQuad } }
        onStatusChanged: if (status === Image.Ready && cf.frontImg === imgB) { opacity = 1.0; if (cf.backImg) cf.backImg.opacity = 0.0 }
    }
}
