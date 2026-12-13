import Quickshell
import Quickshell.Io

// ==============================================================================
// WALLPAPER SOURCE — shared hyprpaper.conf watcher.
// Exposes the current wallpaper as a file:// URL and live-reloads when the
// file changes (hypr-wallpaper rewrites it on every apply).
// ==============================================================================
FileView {
    path: Quickshell.env("HOME") + "/.config/hypr/hyprpaper.conf"
    watchChanges: true
    onFileChanged: reload()

    property string wallpaperUrl: ""

    onLoaded: {
        const lines = text().split("\n");
        for (let i = 0; i < lines.length; i++) {
            const m = lines[i].match(/^\s*path\s*=\s*(.+?)\s*$/);
            if (m && m[1]) {
                const p = m[1].trim();
                wallpaperUrl = p.startsWith("file://") ? p : ("file://" + encodeURI(p));
                return;
            }
        }
        wallpaperUrl = "";
    }
}
