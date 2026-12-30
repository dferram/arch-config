import QtQuick
import QtMultimedia

// Tracklist video of nsqk.com. The tube is wider than the 3:2 video, so each part gets the slice
// of its height that holds the content and fills the width with it. Loaded only while it plays.
Rectangle {
    id: root
    color: "#000000"
    clip: true

    property url videoUrl
    property bool live: true
    readonly property bool onAir: player.playbackState !== MediaPlayer.StoppedState && player.position > 0
    signal finished()

    // Cartoon: cropped, never stretched. Song titles and the full list: trimmed margins, then stretched.
    readonly property int part: player.position < 10940 || player.position > 73030 ? 0 : (player.position < 43790 ? 1 : 2)
    readonly property real cartoonSlice: Math.min(1, 1.5 * height / Math.max(1, width))
    readonly property real slice: part === 0 ? cartoonSlice : (part === 1 ? 0.78 : 0.92)
    readonly property real sliceTop: part === 0 ? (1 - cartoonSlice) / 2 : (part === 1 ? 0.05 : 0.04)

    onLiveChanged: live ? player.play() : player.pause()

    MediaPlayer {
        id: player
        source: root.videoUrl
        videoOutput: screen
        audioOutput: AudioOutput { volume: 0.7 }
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.EndOfMedia) root.finished()
        onErrorOccurred: root.finished()
        onSourceChanged: if (root.live) play()
    }

    VideoOutput {
        id: screen
        width: root.width
        height: root.height / root.slice
        y: -height * root.sliceTop
        fillMode: VideoOutput.Stretch
    }
}
