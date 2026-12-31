import QtQuick
import QtQuick.Effects

// The wallpaper, drawn over hyprpaper's own: blurred behind the desktop widgets, and dissolving
// into the next one on every change. hyprpaper swaps its image in one frame, so hypr-wallpaper
// waits until this picture covers it. The image matches hyprpaper's, so it can appear sharp and
// then blur; fading it in would trip the compositor's own layer blur halfway.
Item {
    id: root

    property bool available: true    // false frees the image outside of a change
    property bool active: false
    property bool loaded: false      // the front image is there; stays true through a change, so the blur holds
    property bool changing: false
    property int front: 0
    property string shown: ""
    property real amount: active && available && loaded ? 1 : 0
    Behavior on amount { NumberAnimation { duration: 450; easing.type: Easing.InOutQuad } }

    onAvailableChanged: available ? load() : release()
    onWidthChanged: load()

    // Loads the wallpaper into the back image, which then comes to the front
    function load() {
        const url = wallSource.wallpaperUrl;
        if (url === "" || width <= 0 || dissolve.running || images.count < 2) return;
        if (shown === "" && !available) shown = url;
        if (url === shown && (loaded || !available)) return;
        changing = shown !== "" && url !== shown;
        if (changing) hold.restart();
        images.itemAt(1 - front).source = url;
    }
    function reveal() {
        if (changing) dissolve.restart();
        else settle();
    }
    function settle() {
        const back = images.itemAt(1 - front);
        shown = back.source.toString();
        back.opacity = 1;
        images.itemAt(front).source = "";
        front = 1 - front;
        images.itemAt(1 - front).opacity = 0;
        loaded = true;
        load();
    }
    function release() {
        if (changing) return;
        loaded = false;
        for (let i = 0; i < images.count; i++) images.itemAt(i).source = "";
    }

    WallpaperSource {
        id: wallSource
        onWallpaperUrlChanged: root.load()
    }

    // Longer than the wait of hypr-wallpaper, so hyprpaper has caught up underneath
    Timer {
        id: hold
        interval: 5000
        onTriggered: {
            root.changing = false;
            if (!root.available) root.release();
        }
    }

    NumberAnimation {
        id: dissolve
        target: images.count > 1 ? images.itemAt(1 - root.front) : null
        property: "opacity"
        from: 0
        to: 1
        duration: 1400
        easing.type: Easing.InOutSine
        onFinished: root.settle()
    }

    Item {
        id: stack
        anchors.fill: parent
        visible: false

        Repeater {
            id: images
            model: 2
            onItemAdded: root.load()

            delegate: Image {
                required property int index
                width: stack.width
                height: stack.height
                z: index === root.front ? 0 : 1
                opacity: 0
                sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                onStatusChanged: {
                    if (index === root.front) return;
                    if (status === Image.Ready) root.reveal();
                    else if (status === Image.Error) root.changing = false;
                }
            }
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: stack
        visible: root.amount > 0 || root.changing
        autoPaddingEnabled: false
        blurEnabled: root.amount > 0
        blurMax: 44
        blur: root.amount
    }
}
