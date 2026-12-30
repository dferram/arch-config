import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme"

Scope {
    id: state

    property bool active: false
    property string token: ""
    property bool edit: false
    property string kind: "photo"
    property string shape: "area"
    property bool audio: true
    property string focusedMonitor: ""
    property string hoveredMonitor: ""
    property var hoveredSurface: null
    property var windows: ({})

    function open(tok, editFlag) {
        if (active) cancel();
        token = tok;
        edit = editFlag === "edit";
        kind = "photo";
        shape = "area";
        windows = ({});
        hoveredMonitor = "";
        hoveredSurface = null;
        focusedMonitor = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : Quickshell.screens[0].name;
        query.running = false;
        query.running = true;
        active = true;
    }

    function cancel() {
        if (!active) return;
        active = false;
        Quickshell.execDetached([Paths.bin + "hypr-screenshot", "discard", token]);
    }

    function capture(monitor, x, y, w, h) {
        if (!active) return;
        const rect = [monitor, String(x), String(y), String(w), String(h)];
        if (kind === "record") {
            cancel();
            Quickshell.execDetached([Paths.bin + "hypr-record", "start", ...rect, audio ? "1" : "0"]);
            return;
        }
        active = false;
        Quickshell.execDetached([Paths.bin + "hypr-screenshot", "crop", token, ...rect, ...(edit ? ["edit"] : [])]);
    }

    // The keyboard stays on one monitor; the picker is on the one with the pointer
    function colorKey(dx, dy, pick) {
        if (!hoveredSurface) return;
        if (pick) hoveredSurface.pickHere();
        else hoveredSurface.nudge(dx, dy);
    }

    function pickColor(hex) {
        if (!active) return;
        cancel();
        Quickshell.execDetached([Paths.bin + "hypr-screenshot", "color", hex]);
    }

    function captureScreen() {
        const name = hoveredMonitor || focusedMonitor;
        const screen = Quickshell.screens.find(s => s.name === name);
        if (screen) capture(name, 0, 0, screen.width, screen.height);
    }

    function toggleAudio() {
        audio = !audio;
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + (audio ? "1" : "0") + "' > ~/.cache/quickshell-capture-audio"]);
    }

    function windowsByMonitor(monitors, clients) {
        const result = {};
        for (const mon of monitors) {
            const special = mon.specialWorkspace ? mon.specialWorkspace.id : 0;
            const rank = c => [c.workspace.id === special, c.pinned, c.fullscreen > 0, c.floating].map(Number).join("");
            const turned = mon.transform % 2 === 1;
            const width = Math.round((turned ? mon.height : mon.width) / mon.scale);
            const height = Math.round((turned ? mon.width : mon.height) / mon.scale);
            result[mon.name] = clients
                .filter(c => c.monitor === mon.id && c.mapped && !c.hidden
                             && (c.pinned || c.workspace.id === mon.activeWorkspace.id || (special !== 0 && c.workspace.id === special)))
                .sort((a, b) => rank(b).localeCompare(rank(a)) || a.focusHistoryID - b.focusHistoryID)
                .map(c => {
                    const x = Math.max(0, c.at[0] - mon.x);
                    const y = Math.max(0, c.at[1] - mon.y);
                    return {
                        x: x,
                        y: y,
                        w: Math.min(width, c.at[0] - mon.x + c.size[0]) - x,
                        h: Math.min(height, c.at[1] - mon.y + c.size[1]) - y
                    };
                })
                .filter(r => r.w > 0 && r.h > 0);
        }
        return result;
    }

    Process {
        id: query
        command: ["sh", "-c", "printf '{\"monitors\":'; hyprctl monitors -j; printf ',\"clients\":'; hyprctl clients -j; printf '}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    state.windows = state.windowsByMonitor(data.monitors, data.clients);
                } catch (e) {}
            }
        }
    }

    Process {
        command: ["sh", "-c", "cat ~/.cache/quickshell-capture-audio 2>/dev/null"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: state.audio = text.trim() !== "0"
        }
    }

    Timer {
        interval: 60000
        running: state.active
        onTriggered: state.cancel()
    }
}
