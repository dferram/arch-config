import QtQuick
import Quickshell.Io
import "../theme"

// Shared media artwork & dynamic palette service — instantiated once in shell.qml,
// consumed by MediaWidget (per screen + LockSurface) and DesktopMediaWidget so
// multiple instances never spawn duplicate hypr-media-palette / hypr-media-art processes.
Item {
    id: root

    property var paletteCache: ({})
    property var paletteInFlight: ({})
    property var paletteQueue: []
    property string activePaletteKey: ""
    property bool paletteProcDone: true
    property bool paletteStreamDone: true
    property int paletteRevision: 0

    property var hiResArtCache: ({})
    property var hiResArtInFlight: ({})
    property var hiResArtQueue: []
    property string activeHiResKey: ""
    property bool hiResProcDone: true
    property bool hiResStreamDone: true
    property int artRevision: 0

    function pruneCache(cache) {
        let keys = Object.keys(cache);
        if (keys.length <= 64) return cache;
        let next = {};
        for (let i = keys.length - 32; i < keys.length; i++) {
            next[keys[i]] = cache[keys[i]];
        }
        return next;
    }

    function paletteKey(rawArtUrl, trackTitle, trackAlbum, resolvePoster) {
        return (rawArtUrl || "") + "\x1f" + (trackTitle || "") + "\x1f" + (trackAlbum || "") + "\x1f" + (resolvePoster ? "1" : "0");
    }

    function getPaletteEntry(rawArtUrl, trackTitle, trackAlbum, resolvePoster) {
        // Touch revision so QML bindings re-evaluate when cache entries land
        if (root.paletteRevision < 0) return null;
        let key = paletteKey(rawArtUrl, trackTitle, trackAlbum, resolvePoster);
        return root.paletteCache[key] || null;
    }

    function requestPalette(rawArtUrl, trackTitle, trackAlbum, resolvePoster) {
        let art = rawArtUrl || "";
        let title = trackTitle || "";
        let album = trackAlbum || "";
        let hasInput = (art !== "") || (!!resolvePoster && title !== "");
        if (!hasInput) return;

        let key = paletteKey(art, title, album, resolvePoster);
        if (root.paletteCache[key] || root.paletteInFlight[key]) return;

        root.paletteCache = pruneCache(root.paletteCache);
        root.paletteInFlight[key] = true;
        root.paletteQueue.push({
            key: key,
            art: art,
            title: title,
            album: album,
            resolvePoster: !!resolvePoster
        });
        drainPaletteQueue();
    }

    function drainPaletteQueue() {
        if (paletteProc.running || root.activePaletteKey !== "" || root.paletteQueue.length === 0) return;
        let job = root.paletteQueue.shift();
        root.activePaletteKey = job.key;
        root.paletteProcDone = false;
        root.paletteStreamDone = false;
        let cmd = [Paths.bin + "hypr-media-palette", "--with-art"];
        if (job.resolvePoster) cmd.push("--resolve-poster");
        cmd.push(job.art, job.title, job.album);
        paletteProc.command = cmd;
        paletteProc.running = true;
    }

    function finishPaletteJob() {
        if (root.paletteProcDone && root.paletteStreamDone) {
            let key = root.activePaletteKey;
            if (key) delete root.paletteInFlight[key];
            root.activePaletteKey = "";
            Qt.callLater(root.drainPaletteQueue);
        }
    }

    Process {
        id: paletteProc
        stdout: StdioCollector {
            onStreamFinished: {
                let key = root.activePaletteKey;
                if (key !== "") {
                    let trimmed = (text || "").trim();
                    let entry = {
                        artIsFallbackIcon: false,
                        resolvedFallbackArtUrl: "",
                        hasDynamicPalette: false,
                        color1: "#e2e8f0",
                        color2: "#cbd5e1",
                        color3: "#94a3b8"
                    };
                    if (trimmed === "FALLBACK_BROWSER_ICON") {
                        entry.artIsFallbackIcon = true;
                    } else if (trimmed !== "") {
                        let lines = trimmed.split("\n");
                        let colorLines = [];
                        let resolvedArt = "";
                        for (let i = 0; i < lines.length; i++) {
                            let ln = lines[i].trim();
                            if (ln.startsWith("ART:")) {
                                resolvedArt = ln.substring(4).trim();
                            } else if (ln.startsWith("#")) {
                                colorLines.push(ln);
                            }
                        }
                        if (resolvedArt !== "") {
                            entry.artIsFallbackIcon = true;
                            entry.resolvedFallbackArtUrl = resolvedArt;
                        }
                        if (colorLines.length >= 3) {
                            entry.color1 = colorLines[0];
                            entry.color2 = colorLines[1];
                            entry.color3 = colorLines[2];
                            entry.hasDynamicPalette = true;
                        }
                    }
                    root.paletteCache[key] = entry;
                    root.paletteRevision = root.paletteRevision + 1;
                }
                root.paletteStreamDone = true;
                root.finishPaletteJob();
            }
        }
        onExited: {
            root.paletteProcDone = true;
            root.finishPaletteJob();
        }
    }

    function hiResArtKey(rawArtUrl, trackTitle) {
        return (rawArtUrl || "") + "\x1f" + (trackTitle || "").trim();
    }

    function getHiResArt(rawArtUrl, trackTitle) {
        if (root.artRevision < 0) return "";
        let key = hiResArtKey(rawArtUrl, trackTitle);
        return root.hiResArtCache[key] || "";
    }

    function requestHiResArt(rawArtUrl, trackTitle, platform) {
        let art = rawArtUrl || "";
        if (art.indexOf("file:///tmp/") !== 0) return;
        if (platform !== "youtube") return;
        let title = (trackTitle || "").trim();
        if (title.length < 4) return;

        let key = hiResArtKey(art, title);
        if (root.hiResArtCache[key] !== undefined || root.hiResArtInFlight[key]) return;

        root.hiResArtCache = pruneCache(root.hiResArtCache);
        root.hiResArtInFlight[key] = true;
        root.hiResArtQueue.push({
            key: key,
            artPath: art.substring(7),
            title: title
        });
        drainHiResArtQueue();
    }

    function drainHiResArtQueue() {
        if (artSearchProc.running || root.activeHiResKey !== "" || root.hiResArtQueue.length === 0) return;
        let job = root.hiResArtQueue.shift();
        root.activeHiResKey = job.key;
        root.hiResProcDone = false;
        root.hiResStreamDone = false;
        artSearchProc.command = [Paths.bin + "hypr-media-art", job.artPath, job.title];
        artSearchProc.running = true;
    }

    function finishHiResJob() {
        if (root.hiResProcDone && root.hiResStreamDone) {
            let key = root.activeHiResKey;
            if (key) delete root.hiResArtInFlight[key];
            root.activeHiResKey = "";
            Qt.callLater(root.drainHiResArtQueue);
        }
    }

    Process {
        id: artSearchProc
        stdout: StdioCollector {
            onStreamFinished: {
                let key = root.activeHiResKey;
                if (key !== "") {
                    const first = (text || "").trim().split("\n")[0].trim();
                    root.hiResArtCache[key] = /^https?:\/\//.test(first) ? first : "";
                    root.artRevision = root.artRevision + 1;
                }
                root.hiResStreamDone = true;
                root.finishHiResJob();
            }
        }
        onExited: {
            root.hiResProcDone = true;
            root.finishHiResJob();
        }
    }
}
