pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: palette
    property color acc: "#c8b234"
    property color light: "#e5d577"
    property color deep: "#786916"
    property color muted: "#bdb270"

    property FileView _fv: FileView {
        path: Quickshell.env("HOME") + "/.cache/quickshell-palette.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                let d = JSON.parse(text());
                if (d.acc) palette.acc = d.acc;
                if (d.light) palette.light = d.light;
                if (d.deep) palette.deep = d.deep;
                if (d.muted) palette.muted = d.muted;
            } catch (e) {}
        }
    }
}
