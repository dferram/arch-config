import QtQuick
import Quickshell
import Quickshell.Io

// Runs a goals script and keeps its latest answer.
Item {
    id: store
    property string script: "goals.py"
    property bool isLive: true
    property bool syncs: false        // also log accepted LeetCode problems
    property var status: null
    property var queue: []

    function run(args) {
        queue = queue.concat([args]);
        next();
    }
    function next() {
        if (proc.running || queue.length === 0) return;
        proc.command = ["python3", Quickshell.shellPath("scripts/" + script)].concat(queue[0]);
        queue = queue.slice(1);
        proc.running = true;
    }

    Process {
        id: proc
        onExited: Qt.callLater(store.next)
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "") return;
                try {
                    store.status = JSON.parse(text);
                } catch (e) {
                    console.warn(store.script + ":", e);
                }
            }
        }
    }

    // Picks up midnight, the other screens and edits from the terminal
    Timer {
        interval: 60000
        repeat: true
        triggeredOnStart: true
        running: store.isLive
        onTriggered: store.run(["get"])
    }

    Timer {
        interval: 1800000
        repeat: true
        triggeredOnStart: true
        running: store.isLive && store.syncs
        onTriggered: store.run(["sync"])
    }
}
