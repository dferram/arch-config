import QtQuick
import QtQuick.Effects

// Blurs the wallpaper behind the desktop widgets. The image matches hyprpaper's, so it can appear
// sharp and then blur; fading it in would trip the compositor's own layer blur halfway.
Item {
    id: root

    property bool available: true    // false frees the image
    property bool active: false
    property bool loaded: false      // stays true while the next wallpaper loads, so the blur holds
    property real amount: active && available && loaded ? 1 : 0
    onAvailableChanged: if (!available) loaded = false
    Behavior on amount { NumberAnimation { duration: 450; easing.type: Easing.InOutQuad } }

    WallpaperSource { id: wallSource }

    Image {
        id: wall
        anchors.fill: parent
        source: root.available && width > 0 ? wallSource.wallpaperUrl : ""
        sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        retainWhileLoading: true
        visible: false
        onStatusChanged: if (status === Image.Ready) root.loaded = true
    }

    MultiEffect {
        anchors.fill: parent
        source: wall
        visible: root.amount > 0
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 40
        blur: root.amount
    }
}
