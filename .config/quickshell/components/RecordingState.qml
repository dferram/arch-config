import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

Scope {
    id: state

    property bool recording: false
    property real since: 0
    property real now: 0
    readonly property int elapsed: recording ? Math.max(0, Math.floor(now / 1000 - since)) : 0

    function stop() {
        Quickshell.execDetached([Paths.bin + "hypr-record", "stop"]);
    }

    FileView {
        id: file
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/hypr-record.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const data = JSON.parse(text());
                state.since = data.since;
                state.now = Date.now();
                state.recording = data.recording === true;
            } catch (e) {}
        }
    }

    // Clears a state left by a recorder that died, and creates the file to watch
    Process {
        id: statusProc
        command: [Paths.bin + "hypr-record", "status"]
        running: true
        onExited: file.reload()
    }

    Timer {
        interval: 1000
        repeat: true
        running: state.recording
        onTriggered: state.now = Date.now()
    }

    Timer {
        interval: 10000
        repeat: true
        running: state.recording
        onTriggered: statusProc.running = true
    }
}
