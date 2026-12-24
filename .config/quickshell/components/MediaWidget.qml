import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import "../theme"

Item {
    id: root

    Theme {
        id: theme
        isLight: root.embedded ? root.embeddedLight : ((root.parentWindow && root.parentWindow.isLight) ? true : false)
    }

    required property var parentWindow
    // Reuse the exact same media card inside the session-lock surface.
    property bool embedded: false
    property bool embeddedActive: false
    property bool embeddedRetro: false
    property bool embeddedLight: false
    readonly property bool cardOpen: embedded ? embeddedActive : activePopupId === "media"
    readonly property bool retroCard: root.embedded ? root.embeddedRetro : (root.parentWindow && root.parentWindow.isRetro)
    readonly property bool hasTrack: activePlayer !== null && currentPlatform !== "" && trackTitle !== ""
    property bool spectrumRespawn: true
    property string activePopupId: ""
    signal togglePopup(string id)

    // Hover-open: hovering reveals the popup unpinned; a click pins it open
    // so it survives mouse-leave (e.g. while typing in a field).
    property bool hoverPinned: false

    // Popup outro: keep the surface mapped ~450ms so the close anim plays.
    // (cardOpen drives the card anim; popupOpen only governs the window.)
    readonly property bool popupOpen: !root.embedded && root.cardOpen && root.hasTrack
    property bool popupOutro: false
    onPopupOpenChanged: if (!popupOpen) { popupOutro = true; outroTimer.restart(); }
    Timer { id: outroTimer; interval: 450; onTriggered: root.popupOutro = false }

    Timer {
        id: hoverClose
        interval: 400
        onTriggered: {
            if (!popupHover.containsMouse && !root.hoverPinned && root.activePopupId === "media")
                root.togglePopup("media");
        }
    }

    implicitHeight: embedded ? cardLayout.implicitHeight + 32 : pill.implicitHeight
    implicitWidth: embedded ? 350 : pill.implicitWidth

    // Platform caching per player/track so switching tabs never causes the platform or icon to vanish
    property var platformCache: ({})
    property var playerPlatformCache: ({})

    // Strict platform detector: ONLY allows Spotify, YouTube, and SoundCloud; discards Instagram and other web tabs
    function detectPlayerPlatform(p) {
        if (!p) return "";
        let tTitle = (p.trackTitle || "").toLowerCase().trim();
        let tArtist = (p.trackArtist || "").toLowerCase().trim();
        let tAlbum = (p.trackAlbum || "").toLowerCase().trim();
        let ident = (p.identity || "").toLowerCase().trim();
        let dEntry = (p.desktopEntry || "").toLowerCase().trim();
        let dbName = (p.dbusName || "").toLowerCase().trim();
        let art = (p.trackArtUrl || "").toLowerCase().trim();
        let url = "";
        if (p.metadata && p.metadata["xesam:url"]) {
            url = (p.metadata["xesam:url"] || "").toLowerCase().trim();
        }
        if (p.metadata && p.metadata["mpris:artUrl"]) {
            art += " " + (p.metadata["mpris:artUrl"] || "").toLowerCase().trim();
        }

        // Cache key for track
        let cacheKey = (dbName || ident || "player") + "::" + tTitle + "::" + tArtist;

        // 0. STREMIO (native Flatpak client exposes MPRIS as "Stremio")
        if (ident.includes("stremio") || dEntry.includes("stremio") || dbName.includes("stremio")) {
            root.platformCache[cacheKey] = "stremio";
            if (dbName) root.playerPlatformCache[dbName] = "stremio";
            return "stremio";
        }

        // 1. Strict ban on social & messaging apps (Instagram, WhatsApp, Telegram, Facebook, Twitter, TikTok, Discord, LinkedIn, etc.)
        let allInfo = tTitle + " " + tArtist + " " + tAlbum + " " + ident + " " + url;
        if (allInfo.includes("instagram") || 
            allInfo.includes("whatsapp") || 
            allInfo.includes("telegram") || 
            allInfo.includes("facebook") || 
            allInfo.includes("twitter") || 
            allInfo.includes("tiktok") || 
            allInfo.includes("discord") || 
            allInfo.includes("zoom") || 
            allInfo.includes("meet.google") || 
            allInfo.includes("twitch") ||
            allInfo.includes("linkedin")) {
            if (root.platformCache[cacheKey]) delete root.platformCache[cacheKey];
            return "";
        }

        // 2. SPOTIFY (Native client, Spotify Web player tab, or spotify dbus)
        if (ident === "spotify" || dEntry === "spotify" || dbName.includes(".spotify") || 
            art.includes("scdn.co") || url.includes("spotify.com") || 
            tTitle.includes("spotify") || tArtist.includes("spotify")) {
            root.platformCache[cacheKey] = "spotify";
            if (dbName) root.playerPlatformCache[dbName] = "spotify";
            return "spotify";
        }

        // 3. SOUNDCLOUD (Web player tab, soundcloud app, or soundcloud cdn art)
        if (ident.includes("soundcloud") || url.includes("soundcloud.com") || 
            art.includes("sndcdn.com") || tTitle.includes("soundcloud") || 
            tArtist.includes("soundcloud")) {
            root.platformCache[cacheKey] = "soundcloud";
            if (dbName) root.playerPlatformCache[dbName] = "soundcloud";
            return "soundcloud";
        }

        // 4. YOUTUBE (PWA, native client, or tab with youtube url/art)
        if (ident.includes("youtube") || url.includes("youtube.com") || url.includes("youtu.be") || 
            art.includes("ytimg.com") || art.includes("ggpht.com") || 
            tTitle.includes("youtube") || tArtist.includes("youtube")) {
            root.platformCache[cacheKey] = "youtube";
            if (dbName) root.playerPlatformCache[dbName] = "youtube";
            return "youtube";
        }


        // 5. NETFLIX
        if (ident.includes("netflix") || url.includes("netflix.com") || 
            tTitle.includes("netflix") || tArtist.includes("netflix")) {
            root.platformCache[cacheKey] = "netflix";
            if (dbName) root.playerPlatformCache[dbName] = "netflix";
            return "netflix";
        }

        // 6. DISNEY+
        if (ident.includes("disney") || url.includes("disneyplus.com") || 
            tTitle.includes("disney") || tArtist.includes("disney")) {
            root.platformCache[cacheKey] = "disney";
            if (dbName) root.playerPlatformCache[dbName] = "disney";
            return "disney";
        }

        // 7. PRIME VIDEO
        if (ident.includes("prime") || url.includes("primevideo.com") || url.includes("amazon.com/video") ||
            tTitle.includes("prime video") || tArtist.includes("prime video")) {
            root.platformCache[cacheKey] = "prime";
            if (dbName) root.playerPlatformCache[dbName] = "prime";
            return "prime";
        }

        // 8. HBO MAX
        if (ident.includes("hbo") || url.includes("max.com") || url.includes("hbomax.com") ||
            tTitle.includes("hbo max") || tArtist.includes("hbo max")) {
            root.platformCache[cacheKey] = "hbomax";
            if (dbName) root.playerPlatformCache[dbName] = "hbomax";
            return "hbomax";
        }

        // 9. Browser heuristics: check Hyprland window titles for SoundCloud or YouTube
        if (ident.includes("chromium") || ident.includes("chrome") || ident.includes("firefox") || 
            ident.includes("brave") || ident.includes("edge") || ident.includes("zen") || ident.includes("browser")) {
            try {
                if (typeof Hyprland !== "undefined" && Hyprland.toplevels && Hyprland.toplevels.values) {
                    let toplevels = Hyprland.toplevels.values;

                    // Pass A0: Check for HBO Max anywhere in open window titles
                    for (let i = 0; i < toplevels.length; i++) {
                        let win = toplevels[i];
                        let wTitle = (win.title || "").toLowerCase();
                        if (wTitle.includes("hbo max") || wTitle.includes("max.com") || wTitle.includes("hbomax.com")) {
                            root.platformCache[cacheKey] = "hbomax";
                            if (dbName) root.playerPlatformCache[dbName] = "hbomax";
                            return "hbomax";
                        }
                    }

                    // Pass A: Check for SoundCloud anywhere in open window titles
                    for (let i = 0; i < toplevels.length; i++) {
                        let win = toplevels[i];
                        let wTitle = (win.title || "").toLowerCase();
                        if (wTitle.includes("soundcloud")) {
                            root.platformCache[cacheKey] = "soundcloud";
                            if (dbName) root.playerPlatformCache[dbName] = "soundcloud";
                            return "soundcloud";
                        }
                    }

                    // Pass B: Check for SoundCloud standard "Title by Artist" format or artist name in browser title
                    if (tArtist.length >= 2 || tTitle.length >= 2) {
                        for (let i = 0; i < toplevels.length; i++) {
                            let win = toplevels[i];
                            let wTitle = (win.title || "").toLowerCase();
                            if (wTitle.includes(" by ")) {
                                if ((tArtist.length >= 2 && wTitle.includes(tArtist)) || 
                                    (tTitle.length >= 2 && wTitle.includes(tTitle))) {
                                    root.platformCache[cacheKey] = "soundcloud";
                                    if (dbName) root.playerPlatformCache[dbName] = "soundcloud";
                                    return "soundcloud";
                                }
                            }
                            if (tArtist.length >= 3 && wTitle.includes(tArtist) && !wTitle.includes("youtube")) {
                                root.platformCache[cacheKey] = "soundcloud";
                                if (dbName) root.playerPlatformCache[dbName] = "soundcloud";
                                return "soundcloud";
                            }
                        }
                    }

                    // Pass C: Check for YouTube matching current track title or channel
                    for (let i = 0; i < toplevels.length; i++) {
                        let win = toplevels[i];
                        let wTitle = (win.title || "").toLowerCase();
                        if (wTitle.includes("youtube") || wTitle.includes("youtu.be")) {
                            if (tTitle.length > 2) {
                                let cleanTrack = tTitle.replace(/[^a-z0-9\s]/g, " ").trim();
                                let words = cleanTrack.split(/\s+/).filter(function(w) { return w.length >= 3; });
                                for (let k = 0; k < words.length; k++) {
                                    if (wTitle.includes(words[k])) {
                                        root.platformCache[cacheKey] = "youtube";
                                        if (dbName) root.playerPlatformCache[dbName] = "youtube";
                                        return "youtube";
                                    }
                                }
                            }
                            if (tArtist.length > 2 && wTitle.includes(tArtist)) {
                                root.platformCache[cacheKey] = "youtube";
                                if (dbName) root.playerPlatformCache[dbName] = "youtube";
                                return "youtube";
                            }
                        }
                    }
                }
            } catch(e) {}

            // Pass D: Cache fallback (user switched to a non-media tab like LinkedIn, Docs, GitHub)
            if (root.platformCache[cacheKey]) {
                return root.platformCache[cacheKey];
            }
            if (dbName && root.playerPlatformCache[dbName]) {
                return root.playerPlatformCache[dbName];
            }
        }

        // Generic fallback — any MPRIS player reporting a track shows as "media"
        if (tTitle.length > 0) return "media";

        return "";
    }

    // Track available players with valid tracks strictly matching Spotify, YouTube, or SoundCloud
    property var validPlayers: {
        let vals = Mpris.players.values;
        if (!vals) return [];

        let hasNativeSpotify = false;
        for (let i = 0; i < vals.length; i++) {
            let ident = (vals[i].identity || "").toLowerCase();
            let dEntry = (vals[i].desktopEntry || "").toLowerCase();
            let dbName = (vals[i].dbusName || "").toLowerCase();
            if (ident === "spotify" || dEntry === "spotify" || dbName.includes(".spotify")) {
                hasNativeSpotify = true;
                break;
            }
        }

        let res = [];
        for (let i = 0; i < vals.length; i++) {
            let p = vals[i];
            let tTitle = (p.trackTitle || "").trim();
            if (tTitle.length === 0) continue;

            let plat = root.detectPlayerPlatform(p);
            if (plat === "") continue; // ONLY Spotify, YouTube, SoundCloud, Netflix, Disney+, Prime Video

            // Filter out Spotify internal Chromium CEF ghost instance if native Spotify is present
            if (plat === "spotify" && (p.identity || "").toLowerCase().includes("chromium")) {
                let art = (p.trackArtUrl || "").trim();
                let artMeta = (p.metadata && p.metadata["mpris:artUrl"]) ? p.metadata["mpris:artUrl"].toString().trim() : "";
                let artist = (p.trackArtist || "").trim();
                if (!art && !artMeta && !artist) continue;
            }

            res.push(p);
        }
        return res;
    }

    property string lastActivePlayerKey: ""
    function playerKey(p) {
        return p ? ((p.dbusName || "") + "|" + (p.identity || "")) : "";
    }

    // Select active media player strictly from valid allowed players, sticky on last played/paused
    property var activePlayer: {
        let list = validPlayers;
        if (list.length === 0) return null;

        for (let i = 0; i < list.length; i++) {
            if (list[i].playbackState === MprisPlaybackState.Playing) return list[i];
        }
        if (root.lastActivePlayerKey !== "") {
            for (let i = 0; i < list.length; i++) {
                if (root.playerKey(list[i]) === root.lastActivePlayerKey) return list[i];
            }
        }
        for (let i = 0; i < list.length; i++) {
            if (root.detectPlayerPlatform(list[i]) === "spotify") return list[i];
        }
        return list[0];
    }

    property bool isPlaying: activePlayer ? activePlayer.playbackState === MprisPlaybackState.Playing : false
    property string trackTitle: (activePlayer && activePlayer.trackTitle) ? activePlayer.trackTitle : ""
    property string trackArtist: (activePlayer && activePlayer.trackArtist) ? activePlayer.trackArtist : ""
    property string trackAlbum: (activePlayer && activePlayer.trackAlbum) ? activePlayer.trackAlbum : ""

    readonly property bool isChristmasSong: {
        if (!activePlayer || trackTitle === "") return false;
        let hay = (trackTitle + " " + trackArtist + " " + trackAlbum).toLowerCase();
        const keywords = [
            "christmas", "navidad", "navideñ", "xmas", "santa", "jingle",
            "mistletoe", "silent night", "noche de paz", "let it snow",
            "winter wonderland", "rudolph", "frosty", "grinch", "sleigh",
            "rockin' around", "holly jolly", "villancico", "campana sobre campana",
            "burrito sabanero", "peces en el", "marimorena", "carol of the bells",
            "silver bells", "o holy night", "deck the halls", "joy to the world",
            "little drummer boy", "away in a manger", "noel", "happy xmas",
            "underneath the tree", "it's beginning to look"
        ];
        for (let i = 0; i < keywords.length; i++) {
            if (hay.indexOf(keywords[i]) !== -1) return true;
        }
        return false;
    }

    readonly property bool isPolarExpress: {
        if (!activePlayer || trackTitle === "") return false;
        let hay = (trackTitle + " " + trackArtist + " " + trackAlbum).toLowerCase();
        return hay.indexOf("polar express") !== -1 || hay.indexOf("expreso polar") !== -1;
    }

    // Extract raw album artwork URL (handles trackArtUrl and mpris:artUrl)
    property bool artIsFallbackIcon: false
    property string resolvedFallbackArtUrl: ""
    property string rawArtUrl: {
        if (!activePlayer) return "";
        // Browser players dump a tiny thumb to /tmp — when xesam:url carries
        // the YouTube watch URL the canonical ytimg thumb is far sharper
        // (sddefault always exists; getResolvedArtUrl upgrades to maxres).
        try {
            const meta = activePlayer.metadata;
            const xu = meta ? (meta["xesam:url"] || "").toString() : "";
            const m = /(?:youtube\.com\/watch\?[^ ]*v=|youtu\.be\/|youtube\.com\/(?:shorts|embed)\/)([A-Za-z0-9_-]{6,20})/.exec(xu);
            if (m) return "https://i.ytimg.com/vi/" + m[1] + "/sddefault.jpg";
        } catch(e) {}
        let u = "";
        try {
            if (activePlayer.trackArtUrl) u = activePlayer.trackArtUrl.toString();
        } catch(e) {}
        if (!u && activePlayer.metadata && activePlayer.metadata["mpris:artUrl"]) {
            try {
                u = activePlayer.metadata["mpris:artUrl"].toString();
            } catch(e) {}
        }
        return (u || "").trim();
    }
    onRawArtUrlChanged: {
        artIsFallbackIcon = false;
        resolvedFallbackArtUrl = "";
        searchedArtUrl = "";
        updatePalette();
        maybeSearchHiResArt();
    }
    readonly property string artUrl: {
        if (artIsFallbackIcon) return resolvedFallbackArtUrl;
        if (searchedArtUrl !== "") return searchedArtUrl;
        if (rawArtUrl === "" && resolvedFallbackArtUrl !== "") return resolvedFallbackArtUrl;
        return rawArtUrl;
    }

    // Hi-res art search — chromium hands MPRIS a ~150px thumb under /tmp and
    // no xesam:url, so when the platform is YouTube ask yt-dlp for the real
    // video thumbnail by title. Async; the tmp thumb shows until it lands.
    property string searchedArtUrl: ""
    property string searchedArtForKey: ""

    function maybeSearchHiResArt() {
        if (root.rawArtUrl.indexOf("file:///tmp/") !== 0) return;
        if (root.currentPlatform !== "youtube") return;
        const title = (root.trackTitle || "").trim();
        if (title.length < 4) return;
        const key = (root.activePlayer ? (root.activePlayer.dbusName || "") : "") + "|" + title;
        if (key === root.searchedArtForKey) return;
        root.searchedArtForKey = key;
        artSearchProc.command = ["/home/ferram/.local/bin/yt-dlp",
            "--no-playlist", "--skip-download", "--no-warnings",
            "--print", "%(thumbnail)s", "ytsearch1:" + title];
        artSearchProc.running = true;
    }

    Process {
        id: artSearchProc
        stdout: StdioCollector {
            onStreamFinished: {
                const first = (text || "").trim().split("\n")[0].trim();
                if (/^https?:\/\//.test(first)) root.searchedArtUrl = first;
            }
        }
    }

    function getResolvedArtUrl(url) {
        if (!url) return "";
        if (url.startsWith("https://i.scdn.co/image/")) {
            let id = url.substring(url.lastIndexOf("/") + 1).split("?")[0];
            if (id) return "file:///home/ferram/.cache/spotify-covers/" + id + ".jpg";
        }
        // YouTube/MPRIS thumbnails ship low-res (default/mqdefault ~120-320px) —
        // request the max-res variant; the Image falls back on error.
        if (/^(https?:)?\/\/(i\d*\.)?ytimg\.com\//.test(url)) {
            return url.replace(/\/(default|mqdefault|hqdefault|sddefault|maxresdefault)(\d*)(\.(jpg|jpeg|webp|png))/,
                               "/maxresdefault$2$3");
        }
        // Google-hosted art (YouTube Music / ggpht) carries a =w60-h60 size
        // suffix — bump it to hi-res.
        if (/googleusercontent\.com\//.test(url) || /ggpht\.com\//.test(url)) {
            if (/=w\d+/.test(url))
                return url.replace(/=w\d+(-h\d+)?(-[a-z0-9]+)*$/i, "=w1200-h1200");
            return url.replace(/=s\d+(-[a-z0-9]+)*$/i, "=s1200");
        }
        return url;
    }

    property string displayLabel: {
        if (!trackTitle) return "";
        let full = trackArtist ? trackArtist + " • " + trackTitle : trackTitle;
        if (full.length > 28) return full.substring(0, 26) + "…";
        return full;
    }

    property real currentPosition: 0
    property real trackLength: 0
    property bool isDraggingSeek: false
    property real dragPosition: 0
    property bool showRemainingTime: false

    function updateTrackLength() {
        if (!root.activePlayer) {
            root.trackLength = 0;
            return;
        }
        let len = root.activePlayer.length;
        if (typeof len === "number" && !isNaN(len) && len > 0) {
            if (len > 100000) len = len / 1000000.0;
            // Ignore sentinel INT64_MAX / bogus durations (> 24h) exported by browsers for streams
            root.trackLength = (len > 86400) ? 0 : len;
            return;
        }
        if (root.activePlayer.metadata && root.activePlayer.metadata["mpris:length"]) {
            let mLen = Number(root.activePlayer.metadata["mpris:length"]);
            if (!isNaN(mLen) && mLen > 0) {
                if (mLen > 100000) mLen = mLen / 1000000.0;
                root.trackLength = (mLen > 86400) ? 0 : mLen;
                return;
            }
        }
        root.trackLength = 0;
    }

    function syncPosition() {
        if (!root.activePlayer) {
            root.currentPosition = 0;
            root.trackLength = 0;
            return;
        }
        root.updateTrackLength();
        if (!root.isDraggingSeek) {
            let pos = root.activePlayer.position;
            if (!isNaN(pos) && pos >= 0) {
                if (pos > 100000 && root.trackLength > 0 && pos > root.trackLength * 10) {
                    root.currentPosition = pos / 1000000.0;
                } else {
                    root.currentPosition = pos;
                }
            }
        }
    }

    // Explicit MPRIS C++ signal connections so property updates are instantly reactive
    Connections {
        target: root.activePlayer
        function onLengthChanged() { root.updateTrackLength(); }
        function onPositionChanged() { root.syncPosition(); }
        function onPlaybackStateChanged() { root.updateTrackLength(); root.syncPosition(); }
        function onMetadataChanged() { root.updateTrackLength(); root.syncPosition(); }
        function onTrackTitleChanged() { root.updateTrackLength(); root.syncPosition(); }
    }

    Process {
        id: seekProc
    }

    function seekToRatio(ratio) {
        if (!root.activePlayer || root.trackLength <= 0) return;
        let clampedRatio = Math.max(0, Math.min(1.0, ratio));
        let targetSec = clampedRatio * root.trackLength;
        root.currentPosition = targetSec;
        if (root.activePlayer.canSeek) {
            try {
                root.activePlayer.position = targetSec;
            } catch(e) {}
        }
        let pName = root.activePlayer.dbusName || "";
        if (pName.startsWith("org.mpris.MediaPlayer2.")) {
            pName = pName.replace("org.mpris.MediaPlayer2.", "");
            seekProc.command = ["playerctl", "-p", pName, "position", Math.round(targetSec).toString()];
            seekProc.running = true;
        }
    }

    function formatTime(seconds) {
        if (isNaN(seconds) || seconds <= 0) return "0:00";
        let total = Math.floor(seconds);
        let hrs = Math.floor(total / 3600);
        let mins = Math.floor((total % 3600) / 60);
        let secs = total % 60;
        let sSecs = (secs < 10 ? "0" : "") + secs;
        if (hrs > 0) {
            let sMins = (mins < 10 ? "0" : "") + mins;
            return hrs + ":" + sMins + ":" + sSecs;
        }
        return mins + ":" + sSecs;
    }

    function focusPlayerWindow() {
        if (root.embedded) return;
        if (root.activePlayer && root.activePlayer.canRaise) {
            root.activePlayer.raise();
        }
        try {
            if (typeof Hyprland !== "undefined") {
                if (root.isStremio) {
                    Hyprland.dispatch("focuswindow class:^(com.stremio.Stremio)$");
                } else if (root.isSpotify) {
                    Hyprland.dispatch("focuswindow class:^(Spotify|spotify)$");
                } else if (root.isYouTube || root.isSoundCloud) {
                    Hyprland.dispatch("focuswindow class:^(chromium|google-chrome|firefox|zen|brave)$");
                }
            }
        } catch(e) {}
    }

    function cycleLoop() {
        if (!root.activePlayer || !root.activePlayer.loopSupported) return;
        let cur = root.activePlayer.loopState;
        if (cur === MprisLoopState.None) {
            root.activePlayer.loopState = MprisLoopState.Playlist;
        } else if (cur === MprisLoopState.Playlist) {
            root.activePlayer.loopState = MprisLoopState.Track;
        } else {
            root.activePlayer.loopState = MprisLoopState.None;
        }
    }

    function toggleShuffle() {
        if (!root.activePlayer || !root.activePlayer.shuffleSupported) return;
        root.activePlayer.shuffle = !root.activePlayer.shuffle;
    }

    // Platform identification using detectPlayerPlatform (Instagram and others strictly blocked)
    property string currentPlatform: root.detectPlayerPlatform(root.activePlayer)
    property bool isSpotify: currentPlatform === "spotify"
    property bool isYouTube: currentPlatform === "youtube"
    property bool isSoundCloud: currentPlatform === "soundcloud"
    property bool isNetflix: currentPlatform === "netflix"
    property bool isDisney: currentPlatform === "disney"
    property bool isPrimeVideo: currentPlatform === "prime"
    property bool isHboMax: currentPlatform === "hbomax"
    property bool isStremio: currentPlatform === "stremio"
    // Formula 1 content on any media platform (YouTube, Stremio, Browser, MPV...)
    property bool isF1: {
        let t = (trackTitle + " " + trackArtist + " " + trackAlbum).toLowerCase();
        let kws = ["formula 1", "formula1", "formula one", "f1 tv", "f1tv", "grand prix", "fia f1", "motorsport", "red bull racing", "scuderia ferrari", "mercedes amg f1", "checo perez", "max verstappen", "lewis hamilton", "fernando alonso", "qualifying", "f1:", "f1 -", "- f1", "| f1", "f1 live"];
        for (let i = 0; i < kws.length; i++) {
            if (t.indexOf(kws[i]) !== -1) return true;
        }
        return /(?:^|[\s\-_/|(\[])f1(?:$|[\s\-_/|)\].:])/i.test(t);
    }

    // NBA content on any media platform
    property bool isNba: {
        let t = (trackTitle + " " + trackArtist + " " + trackAlbum).toLowerCase();
        let kws = ["nba", "basketball", "nba league pass", "nba tv", "nbatv", "nba.com", "national basketball association", "nba playoffs", "nba finals", "nba highlights", "lakers", "golden state warriors", "boston celtics", "chicago bulls", "dallas mavericks"];
        for (let i = 0; i < kws.length; i++) {
            if (t.indexOf(kws[i]) !== -1) return true;
        }
        return /(?:^|[\s\-_/|(\[])nba(?:$|[\s\-_/|)\].:])/i.test(t);
    }

    // Spider-Man content on any media platform (Stremio, Spotify, YouTube, Disney+, Netflix...)
    property bool isSpiderMan: {
        let t = (trackTitle + " " + trackArtist + " " + trackAlbum).toLowerCase();
        let kws = ["spider-man", "spiderman", "spider man", "spider.man", "spider_man", "hombre araña", "hombre arana", "peter parker", "miles morales", "spider-verse", "spiderverse", "tu amigo y vecino"];
        for (let i = 0; i < kws.length; i++) {
            if (t.indexOf(kws[i]) !== -1) return true;
        }
        return false;
    }

    // Spider-Verse film content specifically (Into/Across/Beyond the Spider-Verse + Spider-Society cast)
    property bool isSpiderVerse: {
        let t = (trackTitle + " " + trackArtist + " " + trackAlbum).toLowerCase();
        let kws = ["spider-verse", "spiderverse", "spider verse", "into the spider", "across the spider", "beyond the spider", "miles morales", "gwen stacy", "spider-gwen", "spider gwen", "spider-punk", "spider punk", "hobie brown", "pavitr", "spider-ham", "spider-noir", "spider noir", "peni parker", "miguel o'hara", "miguel ohara", "spider-society", "spider society"];
        for (let i = 0; i < kws.length; i++) {
            if (t.indexOf(kws[i]) !== -1) return true;
        }
        return false;
    }
    // The Metro Boomin Spider-Verse soundtrack — its own cover art tears beautifully,
    // everything else glitches the Miles spider poster instead
    readonly property bool isMetroSpiderAlbum: {
        let a = (trackAlbum || "").toLowerCase();
        return a.indexOf("metro") !== -1 && a.indexOf("spider") !== -1;
    }
    readonly property bool isDoomsday: {
        let t = (trackTitle + " " + trackArtist + " " + trackAlbum);
        return /\bdoom\b|doomsday|doctor\s+doom|dr\.?\s*doom/i.test(t);
    }
    property bool isInstagram: false
    property bool isTwitch: false

    // Dynamic album/cover color extracted via hypr-media-palette (all platforms with artwork)
    property color dynamicAlbumColor: "#e2e8f0"
    property color dynamicAlbumColorSecondary: "#cbd5e1"
    property color dynamicAlbumColorAccent: "#94a3b8"
    property bool hasDynamicPalette: false

    property color mediaAccentColor: {
        if (isDoomsday) return "#10b981"; // Doctor Doom Emerald
        if (isPolarExpress) return "#f59e0b"; // Warm Christmas Gold
        if (isF1) return "#E10600"; // Official Formula 1 Racing Red
        if (isNba) return "#1D428A"; // Official NBA Royal Blue
        if (isSpiderVerse) return (artUrl !== "" && hasDynamicPalette) ? dynamicAlbumColor : "#ff2d55"; // Cover colors drive Spider-Verse
        if (isSpiderMan) return "#e23636";
        if (artUrl !== "" && hasDynamicPalette) return dynamicAlbumColor;
        if (isStremio) return "#7b5bf5";
        if (isYouTube) return "#ef4444";
        if (isSoundCloud) return "#ff5500";
        if (isNetflix) return "#e50914";
        if (isDisney) return "#0032ac";
        if (isPrimeVideo) return "#00a8e1";
        if (isHboMax) return "#5822b4";
        if (isSpotify) return "#1ed760";
        return theme.blueLight;
    }

    Behavior on mediaAccentColor { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }

    property bool isAccentLight: {
        let lum = 0.299 * root.mediaAccentColor.r + 0.587 * root.mediaAccentColor.g + 0.114 * root.mediaAccentColor.b;
        return lum > 0.70;
    }

    // Visualizer Bars Colorimetry (Dynamic from cover artwork when present, fallback to platform brand)
    property color albumColorPrimary: {
        if (isDoomsday) return "#10b981";
        if (isF1) return "#E10600";
        if (isNba) return "#1D428A";
        if (isSpiderVerse && !(artUrl !== "" && hasDynamicPalette)) return "#ff2d55";
        if (isSpiderMan) return "#e23636";
        if (artUrl !== "" && hasDynamicPalette) return dynamicAlbumColor;
        if (isStremio) return "#7b5bf5";
        if (isYouTube) return "#ef4444";
        if (isSoundCloud) return "#ff5500";
        if (isNetflix) return "#e50914";
        if (isDisney) return "#0032ac";
        if (isPrimeVideo) return "#00a8e1";
        if (isHboMax) return "#5822b4";
        if (isSpotify) return "#1ed760";
        return theme.blueLight;
    }
    property color albumColorSecondary: {
        if (artUrl !== "" && hasDynamicPalette) return dynamicAlbumColorSecondary;
        return Qt.lighter(albumColorPrimary, 1.25);
    }
    property color albumColorAccent: {
        if (artUrl !== "" && hasDynamicPalette) return dynamicAlbumColorAccent;
        return Qt.lighter(albumColorSecondary, 1.35);
    }

    Behavior on albumColorPrimary { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }
    Behavior on albumColorSecondary { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }
    Behavior on albumColorAccent { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }

    Process {
        id: paletteProc
        command: ["/home/ferram/.local/bin/hypr-media-palette", "--with-art", root.rawArtUrl, root.trackTitle, root.trackAlbum]
        stdout: StdioCollector {
            function parsePalette(raw) {
                let trimmed = (raw || "").trim();
                if (!trimmed) return;
                if (trimmed === "FALLBACK_BROWSER_ICON") {
                    root.artIsFallbackIcon = true;
                    root.resolvedFallbackArtUrl = "";
                    root.hasDynamicPalette = false;
                    return;
                }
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
                    root.artIsFallbackIcon = true;
                    root.resolvedFallbackArtUrl = resolvedArt;
                }
                if (colorLines.length >= 3) {
                    root.dynamicAlbumColor = colorLines[0];
                    root.dynamicAlbumColorSecondary = colorLines[1];
                    root.dynamicAlbumColorAccent = colorLines[2];
                    root.hasDynamicPalette = true;
                }
            }
            onTextChanged: parsePalette(text)
            onStreamFinished: parsePalette(text)
        }
    }

    readonly property bool useNativeArtOnly: root.isYouTube || root.isSpotify || root.isStremio

    function updatePalette() {
        let shouldResolvePoster = !root.useNativeArtOnly && root.currentPlatform !== "";
        let hasInput = (root.rawArtUrl && root.rawArtUrl !== "") || (shouldResolvePoster && root.trackTitle && root.trackTitle !== "");
        if (hasInput) {
            if (paletteProc.running) {
                paletteProc.running = false;
            }
            let cmd = ["/home/ferram/.local/bin/hypr-media-palette", "--with-art"];
            if (shouldResolvePoster) cmd.push("--resolve-poster");
            cmd.push(root.rawArtUrl, root.trackTitle, root.trackAlbum);
            paletteProc.command = cmd;
            paletteProc.running = true;
        } else {
            root.hasDynamicPalette = false;
            root.dynamicAlbumColor = "#e2e8f0";
            root.dynamicAlbumColorSecondary = "#cbd5e1";
            root.dynamicAlbumColorAccent = "#94a3b8";
        }
    }

    onCurrentPlatformChanged: { updatePalette(); maybeSearchHiResArt(); }
    onTrackAlbumChanged: updatePalette()
    Component.onCompleted: updatePalette()

    property string playerBrandName: {
        if (isF1) return "Formula 1";
        if (isNba) return "NBA";
        if (isSpiderVerse) return "Spider-Verse";
        if (isSpiderMan) return "Spider-Man";
        if (isStremio) return "Stremio";
        if (isYouTube) return "YouTube";
        if (isSpotify) return "Spotify";
        if (isSoundCloud) return "SoundCloud";
        if (isNetflix) return "Netflix";
        if (isDisney) return "Disney+";
        if (isPrimeVideo) return "Prime Video";
        if (isHboMax) return "HBO Max";
        return "Media";
    }

    // Official Formula 1 and NBA Icons
    property string f1SvgUri: "file:///home/ferram/.local/share/icons/f1.png"
    property string nbaSvgUri: "file:///home/ferram/.local/share/icons/nba.svg"

    // Official SoundCloud SVG vector
    property string soundcloudSvgUri: Qt.resolvedUrl("../icons/soundcloud.svg")

    // Official Spotify SVG vector (ALWAYS official Spotify green #1db954)
    property string spotifySvgUri: {
        let col = theme.urlColor(root.mediaAccentColor);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'><g transform='translate(12, 12) scale(0.78) translate(-12, -12)'><path fill-rule='evenodd' clip-rule='evenodd' d='M12 0C5.373 0 0 5.373 0 12s5.373 12 12 12 12-5.373 12-12S18.627 0 12 0zm5.521 17.34c-.24.359-.66.48-1.021.24-2.82-1.74-6.36-2.101-10.561-1.141-.418.122-.779-.179-.899-.539-.12-.421.18-.78.54-.9 4.56-1.021 8.52-.6 11.64 1.32.42.18.479.659.301 1.02zm1.44-3.3c-.301.42-.841.6-1.262.3-3.239-1.98-8.159-2.58-11.939-1.38-.479.12-1.02-.12-1.14-.6-.12-.48.12-1.021.6-1.141C9.6 9.9 15 10.561 18.72 12.84c.361.181.54.78.241 1.2zm.12-3.36C15.24 8.4 8.82 8.16 5.16 9.301c-.6.179-1.2-.181-1.38-.721-.18-.601.18-1.2.72-1.381 4.26-1.26 11.28-1.02 15.721 1.621.539.3.719 1.02.419 1.56-.299.421-1.02.599-1.559.3z' fill='" + col + "'/></g></svg>";
    }

    property string spotifyWhiteSvgUri: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'><g transform='translate(12, 12) scale(0.78) translate(-12, -12)'><path fill-rule='evenodd' clip-rule='evenodd' d='M12 0C5.373 0 0 5.373 0 12s5.373 12 12 12 12-5.373 12-12S18.627 0 12 0zm5.521 17.34c-.24.359-.66.48-1.021.24-2.82-1.74-6.36-2.101-10.561-1.141-.418.122-.779-.179-.899-.539-.12-.421.18-.78.54-.9 4.56-1.021 8.52-.6 11.64 1.32.42.18.479.659.301 1.02zm1.44-3.3c-.301.42-.841.6-1.262.3-3.239-1.98-8.159-2.58-11.939-1.38-.479.12-1.02-.12-1.14-.6-.12-.48.12-1.021.6-1.141C9.6 9.9 15 10.561 18.72 12.84c.361.181.54.78.241 1.2zm.12-3.36C15.24 8.4 8.82 8.16 5.16 9.301c-.6.179-1.2-.181-1.38-.721-.18-.601.18-1.2.72-1.381 4.26-1.26 11.28-1.02 15.721 1.621.539.3.719 1.02.419 1.56-.299.421-1.02.599-1.559.3z' fill='%23ffffff'/></g></svg>"

    // Retro YouTube app icon (classic 2005 "You/Tube" badge)
    property string youtubeSvgUri: root.retroCard
        ? Quickshell.shellPath("icons/youtube-retro.svg")
        : Quickshell.shellPath("icons/youtube-glass.svg")

    // Generic clean audio note SVG vector
    property string defaultMediaSvgUri: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'><g transform='translate(12, 12) scale(0.78) translate(-12, -12)'><path d='M12 3v10.55c-.59-.34-1.27-.55-2-.55-2.21 0-4 1.79-4 4s1.79 4 4 4 4-1.79 4-4V7h4V3h-6z' fill='%2394a3b8'/></g></svg>"

    property string netflixSvgUri: "file:///home/ferram/.local/share/icons/netflix.svg"
    property string disneySvgUri: "file:///home/ferram/.local/share/icons/disney.svg"
    property string primeSvgUri: "file:///home/ferram/.local/share/icons/prime.svg"
    property string hboMaxSvgUri: "file:///home/ferram/.local/share/icons/hbo.svg"
    property string stremioSvgUri: "file:///home/ferram/.local/share/icons/stremio.svg"
    property string spiderSvgUri: "file:///home/ferram/.local/share/icons/spiderman.png"
    property string milesLogoUri: "file://" + Quickshell.shellPath("assets/miles-spider-logo.png")
    property string milesSpiderUri: "file://" + Quickshell.shellPath("assets/miles-spider-graffiti.png")
    property string doomSvgUri: "file:///home/ferram/.local/share/icons/doom.png"

    // Franchise/hero emblems — override platform icon like Spider/Doom do
    property string heroIconUri: {
        let t = (trackTitle + " " + trackArtist + " " + trackAlbum);
        if (/\biron.?man\b|tony stark|arc reactor|stark industries/i.test(t)) return "file:///home/ferram/.local/share/icons/ironman.png";
        if (/\bthor\b|ragnarok|love and thunder|mjolnir|mjölnir|asgard|god of thunder/i.test(t)) return "file:///home/ferram/.local/share/icons/thor.png";
        if (/\bvenom\b|symbiote|eddie brock|let there be carnage/i.test(t)) return "file:///home/ferram/.local/share/icons/venom.png";
        if (/\bdeadpool\b|wade wilson|merc with a mouth/i.test(t)) return "file:///home/ferram/.local/share/icons/deadpool.png";
        if (/black.?panther|wakanda|t'?challa|\bshuri\b/i.test(t)) return "file:///home/ferram/.local/share/icons/blackpanther.png";
        if (/\bloki\b|god of mischief|time variance authority/i.test(t)) return "file:///home/ferram/.local/share/icons/loki.png";
        if (/daredevil|dare devil|matt murdock|hell'?s kitchen/i.test(t)) return "file:///home/ferram/.local/share/icons/daredevil.png";
        if (/star.?wars|mandalorian|\bgrogu\b|skywalker|darth vader|obi.?wan|\bkenobi\b|ahsoka|death star|millennium falcon|lightsaber|clone wars|boba fett|\b(?:sith|vader|jedi|yoda|andor)\b/i.test(t)) return "file:///home/ferram/.local/share/icons/starwars.png";
        if (/\bporsche\b|\btaycan\b|gt3 rs|911 gt3|\bpanamera\b|\bcayman\b|\bboxster\b|\bmacan\b/i.test(t)) return "file:///home/ferram/.local/share/icons/porsche.png";
        if (/\bthanos\b|infinity war|infinity gauntlet|\bendgame\b|infinity stones|the snap|el guantelete/i.test(t)) return "file:///home/ferram/.local/share/icons/gauntlet.png";
        if (/\bavengers?\b|earth'?s mightiest/i.test(t)) return "file:///home/ferram/.local/share/icons/avengers.png";
        return "";
    }

    // Lucide Control SVG Vectors (Constant standard theme colors)
    property string shuffleSvgUri: {
        let col = (activePlayer && activePlayer.shuffle) ? theme.urlColor(root.mediaAccentColor) : "%23a1a1aa";
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><path d='M2 18h1.4c1.3 0 2.5-.6 3.3-1.7l6.1-8.6c.7-1.1 2-1.7 3.3-1.7H22'/><path d='m18 2 4 4-4 4'/><path d='M2 6h1.4c1.3 0 2.5.6 3.3 1.7l1.7 2.4'/><path d='m14.5 13.9 1.7 2.4c.8 1.1 2 1.7 3.3 1.7H22'/><path d='m18 22 4-4-4-4'/></svg>";
    }

    property string prevSvgUri: {
        let col = theme.isLight ? "%230f172a" : "%23f1f5f9";
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><polygon points='19 20 9 12 19 4 19 20' fill='" + col + "'/><line x1='5' y1='19' x2='5' y2='5'/></svg>";
    }

    property string nextSvgUri: {
        let col = theme.isLight ? "%230f172a" : "%23f1f5f9";
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><polygon points='5 4 15 12 5 20 5 4' fill='" + col + "'/><line x1='19' y1='5' x2='19' y2='19'/></svg>";
    }

    property string repeatSvgUri: {
        let isLoop = activePlayer && (activePlayer.loopState !== MprisLoopState.None);
        let col = isLoop ? theme.urlColor(root.mediaAccentColor) : "%23a1a1aa";
        let isTrack = activePlayer && (activePlayer.loopState === MprisLoopState.Track);
        if (isTrack) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><path d='m17 2 4 4-4 4'/><path d='M3 11v-1a4 4 0 0 1 4-4h14'/><path d='m7 22-4-4 4-4'/><path d='M21 13v1a4 4 0 0 1-4 4H3'/><path d='M11 10h1v4' stroke-width='1.8'/></svg>";
        }
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='" + col + "' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><path d='m17 2 4 4-4 4'/><path d='M3 11v-1a4 4 0 0 1 4-4h14'/><path d='m7 22-4-4 4-4'/><path d='M21 13v1a4 4 0 0 1-4 4H3'/></svg>";
    }



    // Periodic timer to continuously track position in real-time
    Timer {
        id: progressTimer
        interval: 500
        running: root.isPlaying && root.trackTitle !== "" && !root.isDraggingSeek
        repeat: true
        onTriggered: root.syncPosition()
    }

    // Secondary timer to maintain sync when paused or while popup is open
    Timer {
        id: pausedSyncTimer
        interval: 1000
        running: root.activePlayer !== null && (!root.isPlaying || root.cardOpen)
        repeat: true
        onTriggered: root.syncPosition()
    }

    onActivePlayerChanged: {
        if (activePlayer && activePlayer.playbackState === MprisPlaybackState.Playing) {
            lastActivePlayerKey = playerKey(activePlayer);
        }
        root.syncPosition();
        root.updatePalette();
    }
    onTrackTitleChanged: {
        root.artIsFallbackIcon = false;
        root.resolvedFallbackArtUrl = "";
        root.syncPosition();
        root.updatePalette();
    }
    onIsPlayingChanged: root.syncPosition()
    onActivePopupIdChanged: {
        if (activePopupId === "media") {
            root.syncPosition();
            root.updatePalette();
        }
        if (activePopupId !== "media") root.hoverPinned = false;
    }

    // Only show pill if an allowed player (Spotify, YouTube, SoundCloud) has a track loaded
    visible: root.hasTrack

    // --- BAR PILL: CLEAN BRAND LOGO + TRACK TITLE ---
    BarPill {
        id: pill
        visible: !root.embedded
        preserveIconColor: true
        iconSize: 22
        iconSource: {
            if (root.isF1) return root.f1SvgUri;
            if (root.isNba) return root.nbaSvgUri;
            if (root.isSpiderVerse) return root.milesLogoUri;
            if (root.isSpiderMan) return root.spiderSvgUri;
            if (root.isDoomsday) return root.doomSvgUri;
            if (root.heroIconUri !== "") return root.heroIconUri;
            if (root.isStremio) return root.stremioSvgUri;
            if (root.isYouTube) return root.youtubeSvgUri;
            if (root.isSpotify) return root.cardOpen ? root.spotifyWhiteSvgUri : root.spotifySvgUri;
            if (root.isSoundCloud) return root.soundcloudSvgUri;
            if (root.isNetflix) return root.netflixSvgUri;
            if (root.isDisney) return root.disneySvgUri;
            if (root.isPrimeVideo) return root.primeSvgUri;
            if (root.isHboMax) return root.hboMaxSvgUri;
            return root.defaultMediaSvgUri;
        }
        text: root.displayLabel
        accentColor: root.mediaAccentColor
        active: root.cardOpen
        pulsingIcon: false

        onClicked: {
            if (root.activePopupId === "media" && !root.hoverPinned) { root.hoverPinned = true; return; }
            root.hoverPinned = root.activePopupId !== "media";
            root.togglePopup("media");
        }
        onEntered: { hoverClose.stop(); if (root.activePopupId !== "media") { root.hoverPinned = false; root.togglePopup("media"); } }
        onExited: hoverClose.restart()

        onRightClicked: {
            if (root.activePlayer && root.activePlayer.canGoNext) root.activePlayer.next();
        }

        // Subtle mini progress line at bottom of the pill (matches brand color, e.g. Spotify Green / accent)
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            anchors.bottomMargin: 2
            height: 2
            radius: 1
            color: Qt.rgba(255, 255, 255, 0.16)
            visible: root.trackLength > 0

            Rectangle {
                height: parent.height
                radius: parent.radius
                width: {
                    if (root.trackLength <= 0) return 0;
                    let pct = Math.max(0, Math.min(1.0, root.currentPosition / root.trackLength));
                    return Math.round(parent.width * pct);
                }
                color: root.cardOpen ? "#ffffff" : root.mediaAccentColor

                Behavior on width { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
            }
        }

        // Spider-Verse ambient comic finish — behind the pill content
        SpiderVerseGlitchFx {
            anchors.fill: parent
            z: 0.5
            active: root.isSpiderVerse
            palette: (root.artUrl !== "" && root.hasDynamicPalette) ? [root.dynamicAlbumColor, root.dynamicAlbumColorSecondary, root.dynamicAlbumColorAccent] : []
            burstEnabled: false
            slicesEnabled: false
            frameEnabled: false
            speedLinesEnabled: false
            halftoneOpacity: 0.22
            washOpacity: 0.12
            cornerRadius: pill.radius
        }

        // Spider-Verse glitch bursts — above the pill content
        SpiderVerseGlitchFx {
            anchors.fill: parent
            z: 3
            active: root.isSpiderVerse
            palette: (root.artUrl !== "" && root.hasDynamicPalette) ? [root.dynamicAlbumColor, root.dynamicAlbumColorSecondary, root.dynamicAlbumColorAccent] : []
            ambientEnabled: false
            posterSource: (root.isMetroSpiderAlbum && root.artUrl !== "") ? root.artUrl : root.milesSpiderUri
            slicesEnabled: true
            sliceOpacity: 0.50
            cornerRadius: pill.radius
        }
    }

    // --- POPUP WINDOW: ULTRA-MODERN GLASS LIQUID MEDIA CARD ---
    PopupWindow {
        id: popup
        anchor.window: root.embedded ? null : root.parentWindow
        anchor.item: root.embedded ? null : pill
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 0

        visible: !root.embedded && (root.popupOpen || root.popupOutro)
        onVisibleChanged: if (visible) root.updatePalette()
        implicitWidth: 350
        implicitHeight: cardLayout.implicitHeight + 42
        color: "transparent"

        // Hover bridge: keeps the popup alive while the pointer is inside it
        MouseArea {
            id: popupHover
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            propagateComposedEvents: true
            onEntered: hoverClose.stop()
            onExited: hoverClose.restart()
        }

        Rectangle {
            id: cardContainer
            parent: root.embedded ? root : popup.contentItem
            anchors.fill: parent
            anchors.topMargin: root.embedded ? 0 : 3
            color: root.retroCard ? "transparent" : (root.embedded ? Qt.rgba(0.04, 0.04, 0.06, 0.88) : theme.popupBg)
            border.color: root.embedded ? Qt.rgba(255, 255, 255, 0.10) : theme.border
            border.width: root.retroCard ? 0 : 1
            radius: 16

            PopupThemeBackdrop {
                isRetro: root.retroCard
                isLight: theme.isLight
                cardRadius: parent.radius
                retroHeaderHeight: 44
            }

            // Full-bleed artwork backdrop — album art fills the card behind everything.
            // Masked to the card's rounded corners like artTile below (clip: only cuts rect bounds).
            Item {
                id: cardBackdrop
                anchors.fill: parent
                visible: !root.retroCard && (root.artUrl !== "" || root.hasTrack)

                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: cardBackdrop.width
                        height: cardBackdrop.height
                        radius: cardContainer.radius
                    }
                }

                Image {
                    id: cardArtImg
                    anchors.fill: parent
                    property bool useFallbackArt: false
                    property string trackedArtUrl: root.artUrl
                    onTrackedArtUrlChanged: useFallbackArt = false
                    source: useFallbackArt ? root.artUrl : root.getResolvedArtUrl(root.artUrl)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: root.artUrl !== ""
                    opacity: 0.55

                    onStatusChanged: {
                        if (status === Image.Error && !useFallbackArt) {
                            useFallbackArt = true;
                        }
                    }
                }

                // Legibility scrim over the artwork
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(0.03, 0.04, 0.07, 0.42) }
                        GradientStop { position: 0.55; color: Qt.rgba(0.03, 0.04, 0.07, 0.55) }
                        GradientStop { position: 1.0; color: Qt.rgba(0.03, 0.04, 0.07, 0.72) }
                    }
                }
            }

            // Spider-Verse ambient comic finish — above the backdrop, below the card content
            SpiderVerseGlitchFx {
                anchors.fill: parent
                active: root.isSpiderVerse && root.cardOpen
                isLive: true
                palette: (root.artUrl !== "" && root.hasDynamicPalette) ? [root.dynamicAlbumColor, root.dynamicAlbumColorSecondary, root.dynamicAlbumColorAccent] : []
                burstEnabled: false
                halftoneOpacity: 0.24
                washOpacity: 0.12
                cornerRadius: cardContainer.radius
            }
            clip: true

            opacity: root.cardOpen ? 1.0 : 0.0
            scale: root.cardOpen ? 1.0 : 0.96
            transformOrigin: Item.Top
            transform: Translate {
                y: root.cardOpen ? 0 : -10
                Behavior on y { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
            }

            Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
            Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }

            // 1. Ambient Brand Aura (Spotify Green / Platform Brand)
            RadialGradient {
                visible: !root.retroCard
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.leftMargin: -40
                anchors.topMargin: -40
                width: 300
                height: 300
                opacity: root.isPlaying ? (root.embedded ? 0.20 : 0.30) : (root.embedded ? 0.08 : 0.14)
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.mediaAccentColor }
                    GradientStop { position: 0.45; color: Qt.rgba(root.mediaAccentColor.r, root.mediaAccentColor.g, root.mediaAccentColor.b, 0.16) }
                    GradientStop { position: 0.85; color: "transparent" }
                }
                Behavior on opacity { NumberAnimation { duration: 400 } }
            }

            // Gentle snowfall in the popup when a Christmas song or Polar Express is playing (starts below header)
            Canvas {
                id: mediaPopupSnowCanvas
                anchors.fill: parent
                anchors.topMargin: (!root.embedded && root.parentWindow && root.parentWindow.isRetro) ? 44 : 0
                visible: root.isChristmasSong || root.isPolarExpress
                z: 1
                property var flakes: []

                function initFlakes() {
                    let arr = [];
                    for (let i = 0; i < 30; i++) {
                        arr.push({
                            x: Math.random() * Math.max(1, width),
                            y: Math.random() * Math.max(1, height),
                            r: 0.8 + Math.random() * 1.6,
                            vy: 0.24 + Math.random() * 0.36,
                            vx: (Math.random() - 0.5) * 0.18,
                            alpha: 0.16 + Math.random() * 0.28
                        });
                    }
                    flakes = arr;
                }

                onWidthChanged: if (flakes.length === 0 && width > 0) initFlakes()
                onHeightChanged: if (flakes.length === 0 && height > 0) initFlakes()

                onPaint: {
                    let ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    if (width <= 0 || height <= 0) return;

                    let rgb = root.isPolarExpress ? "255, 244, 214" : "235, 245, 255";

                    for (let i = 0; i < flakes.length; i++) {
                        let f = flakes[i];
                        let a = root.isPolarExpress ? Math.min(0.85, f.alpha * 1.4) : f.alpha;
                        ctx.beginPath();
                        ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
                        ctx.fillStyle = "rgba(" + rgb + ", " + a + ")";
                        ctx.fill();
                    }
                }

                Timer {
                    interval: 50
                    repeat: true
                    running: root.cardOpen && (root.isChristmasSong || root.isPolarExpress) && mediaPopupSnowCanvas.visible
                    onTriggered: {
                        if (mediaPopupSnowCanvas.flakes.length === 0) mediaPopupSnowCanvas.initFlakes();
                        let list = mediaPopupSnowCanvas.flakes;
                        for (let i = 0; i < list.length; i++) {
                            let f = list[i];
                            f.y += f.vy;
                            f.x += f.vx;
                            if (f.y > mediaPopupSnowCanvas.height + 4) {
                                f.y = -4;
                                f.x = Math.random() * mediaPopupSnowCanvas.width;
                            }
                            if (f.x < -4) f.x = mediaPopupSnowCanvas.width + 4;
                            if (f.x > mediaPopupSnowCanvas.width + 4) f.x = -4;
                        }
                        mediaPopupSnowCanvas.requestPaint();
                    }
                }
            }

            // 2. Liquid Glass Top Specular Bevel Line (Apple Hallmark)
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.25; color: root.embedded ? Qt.rgba(255, 255, 255, 0.14) : Qt.rgba(255, 255, 255, 0.25) }
                    GradientStop { position: 0.75; color: root.embedded ? Qt.rgba(255, 255, 255, 0.14) : Qt.rgba(255, 255, 255, 0.25) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // Main Vertical Content
            Column {
                id: cardLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: root.retroCard ? 0 : 16
                anchors.bottomMargin: 16
                spacing: 12
                transform: Translate {
                    x: svFx.glitchActive ? svFx.glitchX * 0.40 : 0
                    y: svFx.glitchActive ? svFx.glitchY * 0.35 : 0
                }

                // --- RETRO iOS 6 NAVIGATION BAR ---
                Item {
                    visible: root.retroCard
                    width: parent.width
                    height: 44

                    Image {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28
                        height: 28
                        sourceSize: Qt.size(96, 96)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        source: {
                            if (root.isF1) return root.f1SvgUri;
                            if (root.isNba) return root.nbaSvgUri;
                            if (root.isSpiderVerse) return root.milesLogoUri;
                            if (root.isSpiderMan) return root.spiderSvgUri;
                            if (root.isDoomsday) return root.doomSvgUri;
                            if (root.heroIconUri !== "") return root.heroIconUri;
                            if (root.isStremio) return root.stremioSvgUri;
                            if (root.isYouTube) return root.youtubeSvgUri;
                            if (root.isSpotify) return root.spotifySvgUri;
                            if (root.isSoundCloud) return root.soundcloudSvgUri;
                            if (root.isNetflix) return root.netflixSvgUri;
                            if (root.isDisney) return root.disneySvgUri;
                            if (root.isPrimeVideo) return root.primeSvgUri;
                            if (root.isHboMax) return root.hboMaxSvgUri;
                            return root.defaultMediaSvgUri;
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: root.playerBrandName
                        color: "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }
                }

                // --- HEADER: Brand Chip + Multi-player Switcher + Waveform Equalizer (Glass / Embedded) ---
                Item {
                    visible: !root.retroCard
                    width: parent.width
                    height: 26

                    // Left: Interactive Brand Chip
                    Rectangle {
                        id: brandChip
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        height: 30
                        width: brandRow.implicitWidth + 18
                        radius: 15
                        color: brandMa.containsMouse ? Qt.rgba(255, 255, 255, 0.12) : Qt.rgba(255, 255, 255, 0.06)
                        border.color: brandMa.containsMouse ? root.mediaAccentColor : Qt.rgba(255, 255, 255, 0.12)
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        Row {
                            id: brandRow
                            anchors.centerIn: parent
                            spacing: 7

                            Image {
                                width: 20
                                height: 20
                                anchors.verticalCenter: parent.verticalCenter
                                source: {
                                    if (root.isF1) return root.f1SvgUri;
                                    if (root.isNba) return root.nbaSvgUri;
                                    if (root.isSpiderVerse) return root.milesLogoUri;
                                    if (root.isSpiderMan) return root.spiderSvgUri;
                                    if (root.isDoomsday) return root.doomSvgUri;
                                    if (root.heroIconUri !== "") return root.heroIconUri;
                                    if (root.isStremio) return root.stremioSvgUri;
                                    if (root.isYouTube) return root.youtubeSvgUri;
                                    if (root.isSpotify) return root.spotifySvgUri;
                                    if (root.isSoundCloud) return root.soundcloudSvgUri;
                                    if (root.isNetflix) return root.netflixSvgUri;
                                    if (root.isDisney) return root.disneySvgUri;
                                    if (root.isPrimeVideo) return root.primeSvgUri;
                                    if (root.isHboMax) return root.hboMaxSvgUri;
                                    return root.defaultMediaSvgUri;
                                }
                                fillMode: Image.PreserveAspectFit
                            }

                            Text {
                                text: root.playerBrandName
                                color: brandMa.containsMouse ? theme.text : theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: brandMa
                            enabled: !root.embedded
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.focusPlayerWindow()
                        }
                    }

                    // Right: Status Badge
                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !root.isPlaying
                        height: 24
                        width: statusRow.implicitWidth + 14
                        radius: 12
                        color: root.isPlaying ? Qt.rgba(root.mediaAccentColor.r, root.mediaAccentColor.g, root.mediaAccentColor.b, 0.18) : Qt.rgba(255, 255, 255, 0.06)
                        border.color: root.isPlaying ? Qt.rgba(root.mediaAccentColor.r, root.mediaAccentColor.g, root.mediaAccentColor.b, 0.45) : Qt.rgba(255, 255, 255, 0.10)
                        border.width: 1

                        Row {
                            id: statusRow
                            anchors.centerIn: parent
                            spacing: 6

                            // Clean Minimal Status Dot
                            Rectangle {
                                width: 6
                                height: 6
                                radius: 3
                                color: root.isPlaying ? root.mediaAccentColor : theme.textMuted
                                anchors.verticalCenter: parent.verticalCenter
                                opacity: root.isPlaying ? 1.0 : 0.6
                            }

                            Text {
                                text: root.isPlaying ? "Playing" : "Paused"
                                color: root.isPlaying ? root.mediaAccentColor : theme.textMuted
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }

                // Divider line (Glass / Embedded)
                Rectangle {
                    visible: !root.retroCard
                    width: parent.width
                    height: 1
                    color: theme.borderSubtle
                }

                // --- MAIN TRACK BODY: Artwork + Metadata ---
                Row {
                    width: parent.width
                    spacing: 14

                    // Artwork Container with Ambient Glow & Modern Frame
                    // Only for audio sources (Spotify, SoundCloud…): for video platforms
                    // the backdrop already fills the card with the same image
                    Item {
                        id: artWrapper
                        width: 88
                        height: 88
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !(root.isYouTube || root.isStremio || root.isNetflix || root.isDisney || root.isPrimeVideo || (root.isSpiderMan && !root.isSpiderVerse))
                        scale: root.isPlaying ? 1.0 : 0.96

                        Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }

                        // 1. Soft Ambient Diffuse Glow behind Artwork
                        RectangularGlow {
                            id: artGlow
                            anchors.fill: artTile
                            glowRadius: root.isPlaying ? 16 : 8
                            spread: 0.12
                            color: Qt.rgba(root.mediaAccentColor.r, root.mediaAccentColor.g, root.mediaAccentColor.b, root.isPlaying ? 0.45 : 0.18)
                            cornerRadius: 14

                            Behavior on glowRadius { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                            Behavior on color { ColorAnimation { duration: 300 } }
                        }

                        // 2. Main Rounded Art Tile (properly masked to smooth rounded corners)
                        Item {
                            id: artTile
                            anchors.fill: parent

                            layer.enabled: true
                            layer.effect: OpacityMask {
                                maskSource: Rectangle {
                                    width: artTile.width
                                    height: artTile.height
                                    radius: 14
                                }
                            }

                            // Surface placeholder background
                            Rectangle {
                                anchors.fill: parent
                                color: theme.surface
                            }

                            // Full Album Art Image
                            Image {
                                id: fullArtImg
                                anchors.fill: parent
                                property bool useFallbackArt: false
                                property string trackedArtUrl: root.artUrl
                                onTrackedArtUrlChanged: useFallbackArt = false
                                source: useFallbackArt ? root.artUrl : root.getResolvedArtUrl(root.artUrl)
                                visible: root.artUrl !== "" && status === Image.Ready
                                fillMode: (root.resolvedFallbackArtUrl === "" && (root.isSpiderMan || root.isStremio)) ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                mipmap: true

                                onStatusChanged: {
                                    if (status === Image.Error && !useFallbackArt) {
                                        useFallbackArt = true;
                                    }
                                }
                            }

                            // Fallback icons
                            Image {
                                anchors.centerIn: parent
                                width: 50
                                height: 50
                                visible: (root.artUrl === "" || fullArtImg.status !== Image.Ready) && root.isSoundCloud
                                source: root.soundcloudSvgUri
                                fillMode: Image.PreserveAspectFit
                            }

                            Image {
                                anchors.centerIn: parent
                                width: 50
                                height: 50
                                visible: (root.artUrl === "" || fullArtImg.status !== Image.Ready) && root.isSpotify
                                source: root.spotifySvgUri
                                fillMode: Image.PreserveAspectFit
                            }

                            Image {
                                anchors.centerIn: parent
                                width: 54
                                height: 54
                                visible: (root.artUrl === "" || fullArtImg.status !== Image.Ready) && root.isYouTube
                                source: root.youtubeSvgUri
                                fillMode: Image.PreserveAspectFit
                            }

                            Image {
                                anchors.centerIn: parent
                                width: 50
                                height: 50
                                visible: (root.artUrl === "" || fullArtImg.status !== Image.Ready) && root.isNetflix && !root.isSpiderMan
                                source: root.netflixSvgUri
                                fillMode: Image.PreserveAspectFit
                            }
                            Image {
                                anchors.centerIn: parent
                                width: 50
                                height: 50
                                visible: (root.artUrl === "" || fullArtImg.status !== Image.Ready) && root.isDisney && !root.isSpiderMan
                                source: root.disneySvgUri
                                fillMode: Image.PreserveAspectFit
                            }
                            Image {
                                anchors.centerIn: parent
                                width: 50
                                height: 50
                                visible: (root.artUrl === "" || fullArtImg.status !== Image.Ready) && root.isPrimeVideo && !root.isSpiderMan
                                source: root.primeSvgUri
                                fillMode: Image.PreserveAspectFit
                            }
                            Image {
                                anchors.centerIn: parent
                                width: 56
                                height: 56
                                visible: (root.artUrl === "" || fullArtImg.status !== Image.Ready) && root.isF1
                                source: root.f1SvgUri
                                fillMode: Image.PreserveAspectFit
                            }
                            Image {
                                anchors.centerIn: parent
                                width: 48
                                height: 48
                                visible: (root.artUrl === "" || fullArtImg.status !== Image.Ready) && root.isNba
                                source: root.nbaSvgUri
                                fillMode: Image.PreserveAspectFit
                            }
                            Image {
                                anchors.centerIn: parent
                                width: 50
                                height: 50
                                visible: (root.artUrl === "" || fullArtImg.status !== Image.Ready) && (root.isSpiderMan || root.isStremio || root.isDoomsday) && !root.isF1 && !root.isNba
                                source: root.isSpiderVerse ? root.milesLogoUri : (root.isSpiderMan ? root.spiderSvgUri : (root.isDoomsday ? root.doomSvgUri : root.stremioSvgUri))
                                fillMode: Image.PreserveAspectFit
                            }
                            Image {
                                anchors.centerIn: parent
                                width: 40
                                height: 40
                                visible: (root.artUrl === "" || fullArtImg.status !== Image.Ready) && !root.isSoundCloud && !root.isSpotify && !root.isYouTube && !root.isNetflix && !root.isDisney && !root.isPrimeVideo && !root.isStremio && !root.isSpiderMan && !root.isDoomsday
                                source: root.defaultMediaSvgUri
                                fillMode: Image.PreserveAspectFit
                            }

                            // Clickable hover play/pause overlay on cover
                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(0, 0, 0, 0.45)
                                visible: artMa.containsMouse
                                opacity: artMa.containsMouse ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 150 } }

                                Image {
                                    anchors.centerIn: parent
                                    width: 28
                                    height: 28
                                    source: root.isPlaying ?
                                        "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='%23ffffff'><rect x='6' y='4' width='4' height='16' rx='1.5'/><rect x='14' y='4' width='4' height='16' rx='1.5'/></svg>" :
                                        "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='%23ffffff'><polygon points='6 4 20 12 6 20'/></svg>"
                                }
                            }
                        }

                        // 3. Crisp Specular & Accent Border Frame
                        Rectangle {
                            anchors.fill: parent
                            radius: 14
                            color: "transparent"
                            border.color: artMa.containsMouse ?
                                Qt.rgba(255, 255, 255, 0.40) :
                                (root.isPlaying ? Qt.rgba(root.mediaAccentColor.r, root.mediaAccentColor.g, root.mediaAccentColor.b, 0.45) : Qt.rgba(255, 255, 255, 0.16))
                            border.width: 1

                            Behavior on border.color { ColorAnimation { duration: 180 } }
                        }

                        // 4. Interactive Mouse Area
                        MouseArea {
                            id: artMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.activePlayer) root.activePlayer.togglePlaying();
                            }
                        }
                    }

                    // Metadata Column — expands into the freed space when the art tile is hidden
                    Column {
                        width: parent.width - (artWrapper.visible ? artWrapper.width + 14 : 0)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        // Title (chromatic Spider-Verse split, identical to the countdown widget)
                        Item {
                            width: parent.width
                            height: mediaTitleMain.implicitHeight

                            Text {
                                width: parent.width
                                x: svFx.glitchActive ? svFx.glitchX : (root.isSpiderVerse ? 1.5 : 0)
                                text: mediaTitleMain.text
                                color: svFx.glitchColorA
                                opacity: root.isSpiderVerse ? (svFx.glitchActive ? 0.85 : 0.42) : 0
                                font.family: theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.Wrap
                                lineHeight: 1.15
                            }

                            Text {
                                width: parent.width
                                x: svFx.glitchActive ? -svFx.glitchX : (root.isSpiderVerse ? -1.5 : 0)
                                text: mediaTitleMain.text
                                color: svFx.glitchColorB
                                opacity: root.isSpiderVerse ? (svFx.glitchActive ? 0.85 : 0.42) : 0
                                font.family: theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.Wrap
                                lineHeight: 1.15
                            }

                            Text {
                                id: mediaTitleMain
                                width: parent.width
                                text: root.trackTitle || "No Track"
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.Wrap
                                lineHeight: 1.15
                                style: root.isSpiderVerse ? Text.Outline : Text.Normal
                                styleColor: "#05070d"
                            }
                        }

                        // Artist (Uses platform accent color, e.g. Spotify green)
                        Row {
                            width: parent.width
                            spacing: 5
                            visible: root.trackArtist !== ""

                            Text {
                                text: root.trackArtist
                                color: root.mediaAccentColor
                                font.family: theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                width: Math.min(implicitWidth, parent.width)
                            }
                        }

                        // Album (Clean icon badge with proper spacing & typography)
                        Row {
                            width: parent.width
                            spacing: 6
                            visible: root.trackAlbum !== "" && root.trackAlbum.toLowerCase() !== root.trackTitle.toLowerCase()

                            Text {
                                text: "󰽰"
                                color: Qt.rgba(root.mediaAccentColor.r, root.mediaAccentColor.g, root.mediaAccentColor.b, 0.85)
                                font.family: "GeistMono Nerd Font Propo"
                                font.pixelSize: 12
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: root.trackAlbum
                                color: theme.textMuted
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                width: Math.min(implicitWidth, parent.width - 20)
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }

                // --- BARRAS DE VOLUMEN / ESPECTRO (ÚNICO ELEMENTO CON LA COLORIMETRÍA DEL ÁLBUM) ---
                Rectangle {
                    id: visualizerBox
                    width: parent.width
                    height: 48
                    radius: 10
                    color: root.isDoomsday ? Qt.rgba(0.01, 0.03, 0.02, 0.72) : (root.isChristmasSong ? Qt.rgba(0.03, 0.02, 0.01, 0.65) : Qt.rgba(0, 0, 0, 0.40))
                    border.color: root.isDoomsday ? Qt.rgba(16/255, 185/255, 129/255, 0.42) : (root.isChristmasSong ? Qt.rgba(251/255, 191/255, 36/255, 0.22) : Qt.rgba(255, 255, 255, 0.08))
                    border.width: 1
                    clip: true

                    // 24 Dynamic Audio Spectrum Bars with Gravity Peak Caps (Uses album colorimetry or warm twinkling fairy lights!)
                    RowLayout {
                        id: barsRow
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        anchors.topMargin: 5
                        anchors.bottomMargin: 5
                        spacing: 3

                        property var barHeights: [8, 12, 18, 24, 28, 33, 30, 25, 20, 26, 31, 35, 31, 26, 21, 25, 28, 23, 18, 15, 12, 10, 8, 6]
                        property var peakHeights: [8, 12, 18, 24, 28, 33, 30, 25, 20, 26, 31, 35, 31, 26, 21, 25, 28, 23, 18, 15, 12, 10, 8, 6]
                        property real twinklePhase: 0.0

                        Timer {
                            interval: 45
                            repeat: true
                            running: root.cardOpen && (root.isChristmasSong || root.isDoomsday)
                            onTriggered: barsRow.twinklePhase += 0.16
                        }

                        Timer {
                            id: spectrumRespawnDelay
                            interval: 1500
                            onTriggered: root.spectrumRespawn = true
                        }

                        // Real-time PipeWire audio spectrum visualizer (custom FFT pipeline)
                        Process {
                            id: cavaProc
                            command: ["python3", Quickshell.shellPath("scripts/spectrum.py")]
                            running: root.isPlaying && root.cardOpen && root.spectrumRespawn
                            onExited: {
                                if (root.isPlaying && root.cardOpen) {
                                    root.spectrumRespawn = false;
                                    spectrumRespawnDelay.restart();
                                }
                            }
                            stdout: SplitParser {
                                splitMarker: "\n"
                                onRead: data => {
                                    let trimmed = data.trim();
                                    if (trimmed.length === 0) return;
                                    let parts = trimmed.split(";");
                                    if (parts.length >= 24) {
                                        let newBars = [];
                                        let newPeaks = [];
                                        let oldPeaks = barsRow.peakHeights;
                                        let maxH = visualizerBox.height - 12;

                                        for (let i = 0; i < 24; i++) {
                                            let val = parseInt(parts[i]);
                                            let target = isNaN(val) ? 4 : Math.max(4, Math.min(maxH, val));
                                            newBars.push(target);

                                            let oldP = (oldPeaks && oldPeaks[i]) ? oldPeaks[i] : 4;
                                            let newP = Math.max(target, oldP - 1.2);
                                            newPeaks.push(newP);
                                        }
                                        barsRow.barHeights = newBars;
                                        barsRow.peakHeights = newPeaks;
                                    }
                                }
                            }
                            onRunningChanged: {
                                if (!running) {
                                    let zero = [];
                                    for (let i = 0; i < 24; i++) zero.push(4);
                                    barsRow.barHeights = zero;
                                    barsRow.peakHeights = zero;
                                }
                            }
                        }

                        Repeater {
                            model: 24
                            delegate: Item {
                                required property int index
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                // Empty Track / Slot (replaces the old detached mesh)
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 2
                                    color: root.isChristmasSong ? Qt.rgba(245/255, 158/255, 11/255, 0.05) : Qt.rgba(255, 255, 255, 0.04)
                                }

                                // Gradient Bar (album colorimetry, warm Christmas lights, or Doom power per bar)
                                Rectangle {
                                    id: barRect
                                    readonly property int barIndex: index
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    radius: 2
                                    clip: true
                                    readonly property real twinkleWave: root.isChristmasSong
                                        ? Math.max(0.0, Math.sin(barsRow.twinklePhase + ((index * 13 + 7) % 19) * 0.37))
                                        : 0.0
                                    readonly property real lightIntensity: root.isChristmasSong
                                        ? Math.pow(twinkleWave, 3) * 0.78
                                        : 0.0
                                    readonly property bool isWarmGoldBar: (index % 3 === 0)
                                    height: {
                                        if (!root.isPlaying) return 4;
                                        return (barsRow.barHeights && barsRow.barHeights[index]) ? barsRow.barHeights[index] : 4;
                                    }
                                    border.width: root.isDoomsday
                                        ? 0.7
                                        : ((root.isChristmasSong && lightIntensity > 0.22) ? 0.8 : 0)
                                    border.color: root.isDoomsday
                                        ? Qt.rgba(103/255, 232/255, 249/255, 0.42)
                                        : ((root.isChristmasSong && lightIntensity > 0.22)
                                            ? Qt.rgba(1.0, 0.95, 0.78, lightIntensity * 0.85)
                                            : "transparent")
                                    gradient: Gradient {
                                        orientation: Gradient.Vertical
                                        GradientStop {
                                            position: 0.0
                                            color: root.isDoomsday
                                                ? "#6ee7b7"
                                                : (root.isChristmasSong
                                                    ? (barRect.isWarmGoldBar ? "#fbbf24" : "#f59e0b")
                                                    : root.albumColorPrimary)
                                        }
                                        GradientStop {
                                            position: 0.55
                                            color: root.isDoomsday
                                                ? "#10b981"
                                                : (root.isChristmasSong
                                                    ? (barRect.isWarmGoldBar ? "#d97706" : "#b45309")
                                                    : Qt.rgba(root.albumColorPrimary.r, root.albumColorPrimary.g, root.albumColorPrimary.b, 0.7))
                                        }
                                        GradientStop {
                                            position: 1.0
                                            color: root.isDoomsday
                                                ? "#052e16"
                                                : (root.isChristmasSong
                                                    ? Qt.rgba(146/255, 64/255, 14/255, 0.34)
                                                    : Qt.rgba(root.albumColorPrimary.r, root.albumColorPrimary.g, root.albumColorPrimary.b, 0.35))
                                        }
                                    }

                                    // Doom Arcane Plasma & Kirby Krackle strictly inside each individual bar
                                    Item {
                                        anchors.fill: parent
                                        visible: root.isDoomsday && barRect.height > 5

                                        // Organic pulsing emerald-cyan plasma surge inside the bar
                                        Rectangle {
                                            width: parent.width
                                            height: Math.max(8, parent.height * 0.55)
                                            readonly property real surgePhase: barsRow.twinklePhase * (0.55 + ((barRect.barIndex * 7) % 5) * 0.14) + barRect.barIndex * 1.73
                                            readonly property real surgeNorm: 0.5 + 0.5 * Math.sin(surgePhase)
                                            y: surgeNorm * Math.max(0, parent.height - height)
                                            gradient: Gradient {
                                                orientation: Gradient.Vertical
                                                GradientStop { position: 0.0; color: "transparent" }
                                                GradientStop { position: 0.45; color: Qt.rgba(165/255, 243/255, 252/255, 0.50) }
                                                GradientStop { position: 0.7; color: Qt.rgba(255/255, 255/255, 255/255, 0.58) }
                                                GradientStop { position: 1.0; color: "transparent" }
                                            }
                                        }

                                        // Random multi-directional Kirby Krackle specks (more black dots + cyan/white sparks) inside each bar
                                        Repeater {
                                            model: 9
                                            delegate: Rectangle {
                                                required property int index
                                                readonly property bool isDarkSpeck: index < 6
                                                readonly property int seed: (barRect.barIndex * 31 + index * 17 + 7)
                                                readonly property real speedX: (0.19 + (seed % 7) * 0.07) * ((seed % 2 === 0) ? 1 : -1)
                                                readonly property real speedY: (0.14 + (seed % 5) * 0.06) * ((seed % 3 === 0) ? -1 : 1)
                                                readonly property real t: barsRow.twinklePhase * 0.35 + seed * 0.61
                                                readonly property real nx: 0.5 + 0.48 * Math.sin(t * speedX + Math.cos(t * 0.43 + index))
                                                readonly property real ny: 0.5 + 0.48 * Math.cos(t * speedY + Math.sin(t * 0.37 + barRect.barIndex))
                                                width: isDarkSpeck ? (1.9 + (seed % 3) * 0.75) : (1.7 + (seed % 2) * 0.6)
                                                height: width
                                                radius: width / 2
                                                x: Math.max(0, Math.min(barRect.width - width, nx * Math.max(1, barRect.width - width)))
                                                y: Math.max(0, Math.min(barRect.height - height, ny * Math.max(1, barRect.height - height)))
                                                color: isDarkSpeck ? "#020604" : (index % 2 === 0 ? "#a5f3fc" : "#ffffff")
                                                opacity: (0.45 + 0.55 * (0.5 + 0.5 * Math.sin(t * 1.1 + seed))) * (isDarkSpeck ? 0.96 : 0.92)
                                            }
                                        }
                                    }

                                    // Warm incandescent Christmas filament sparkle (matching DesktopGithubWidget style)
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        visible: root.isChristmasSong && barRect.lightIntensity > 0.04
                                        opacity: barRect.lightIntensity * 0.78
                                        gradient: Gradient {
                                            orientation: Gradient.Vertical
                                            GradientStop { position: 0.0; color: "#fffbeb" }
                                            GradientStop { position: 0.5; color: "#fef08a" }
                                            GradientStop { position: 1.0; color: "#f59e0b" }
                                        }
                                    }

                                    // Short duration + OutQuad: cava pushes ~30 fps, so a long InOut easing
                                    // gets restarted every frame and the bar never visibly moves.
                                    Behavior on height {
                                        NumberAnimation { duration: 70; easing.type: Easing.OutQuad }
                                    }
                                }

                                // Floating Gravity Peak Cap (warm incandescent spark in Christmas, album highlight otherwise)
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottomMargin: {
                                        if (!root.isPlaying) return 4;
                                        let p = (barsRow.peakHeights && barsRow.peakHeights[index]) ? barsRow.peakHeights[index] : 4;
                                        return Math.max(4, Math.min(parent.height - 2, p + 2));
                                    }
                                    height: 2
                                    radius: 1
                                    color: root.isChristmasSong ? "#fffbeb" : Qt.lighter(root.albumColorPrimary, 1.25)

                                    Behavior on anchors.bottomMargin {
                                        NumberAnimation { duration: 70; easing.type: Easing.OutQuad }
                                    }
                                }
                            }
                        }
                    }

                    // Click visualizer to toggle play/pause
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.activePlayer) root.activePlayer.togglePlaying();
                        }
                    }
                }

                // --- PROGRESS SLIDER & TIMESTAMPS (ALWAYS STANDARD COLOR, E.G. SPOTIFY GREEN) ---
                Column {
                    id: progressCol
                    width: parent.width
                    spacing: 6

                    // Scrubber Bar Area
                    Item {
                        id: progressHitArea
                        width: parent.width
                        height: 18

                        Rectangle {
                            id: progressTrough
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: root.isChristmasSong
                                ? ((seekArea.containsMouse || root.isDraggingSeek) ? 8 : 6)
                                : ((seekArea.containsMouse || root.isDraggingSeek) ? 6 : 4)
                            radius: height / 2
                            color: Qt.rgba(255, 255, 255, 0.18)
                            border.color: Qt.rgba(255, 255, 255, 0.10)
                            border.width: 1

                            Behavior on height { NumberAnimation { duration: 120 } }

                            // Standard Brand Progress Fill (or Red & White Candy Cane when Christmas song)
                            Rectangle {
                                id: progressFill
                                height: parent.height
                                radius: parent.radius
                                clip: true
                                width: {
                                    if (root.trackLength <= 0) return 0;
                                    let cur = root.isDraggingSeek ? root.dragPosition : root.currentPosition;
                                    let pct = Math.max(0, Math.min(1.0, cur / root.trackLength));
                                    return Math.round(parent.width * pct);
                                }
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: root.isChristmasSong ? "#ef4444" : root.mediaAccentColor }
                                    GradientStop { position: 1.0; color: root.isChristmasSong ? "#f8fafc" : Qt.lighter(root.mediaAccentColor, 1.25) }
                                }

                                Canvas {
                                    id: candyCaneCanvas
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: progressTrough.width
                                    visible: root.isChristmasSong
                                    onWidthChanged: if (visible) requestPaint()
                                    onHeightChanged: if (visible) requestPaint()
                                    onVisibleChanged: if (visible) requestPaint()
                                    Connections {
                                        target: root
                                        function onCardOpenChanged() {
                                            if (root.cardOpen && candyCaneCanvas.visible) candyCaneCanvas.requestPaint();
                                        }
                                    }
                                    onPaint: {
                                        let ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        let stripeW = 6;
                                        let h = height;
                                        for (let x = -h; x < width + stripeW * 2; x += stripeW * 2) {
                                            ctx.beginPath();
                                            ctx.moveTo(x, h);
                                            ctx.lineTo(x + h, 0);
                                            ctx.lineTo(x + h + stripeW, 0);
                                            ctx.lineTo(x + stripeW, h);
                                            ctx.closePath();
                                            ctx.fillStyle = "#ef4444"; // Candy cane red
                                            ctx.fill();

                                            ctx.beginPath();
                                            ctx.moveTo(x + stripeW, h);
                                            ctx.lineTo(x + h + stripeW, 0);
                                            ctx.lineTo(x + h + stripeW * 2, 0);
                                            ctx.lineTo(x + stripeW * 2, h);
                                            ctx.closePath();
                                            ctx.fillStyle = "#f8fafc"; // Crisp snow white
                                            ctx.fill();
                                        }
                                    }
                                }

                                Behavior on width {
                                    enabled: !root.isDraggingSeek
                                    NumberAnimation { duration: 750; easing.type: Easing.InOutQuart }
                                }
                            }

                            // Glowing Scrubber Knob (standard accent border or candy cane red)
                            Rectangle {
                                id: scrubberKnob
                                visible: root.trackLength > 0
                                width: (seekArea.containsMouse || root.isDraggingSeek) ? 14 : 10
                                height: width
                                radius: width / 2
                                color: "#ffffff"
                                border.color: root.isChristmasSong ? "#ef4444" : root.mediaAccentColor
                                border.width: 2.5
                                anchors.verticalCenter: parent.verticalCenter
                                x: {
                                    if (root.trackLength <= 0) return 0;
                                    let cur = root.isDraggingSeek ? root.dragPosition : root.currentPosition;
                                    let pct = Math.max(0, Math.min(1.0, cur / root.trackLength));
                                    return Math.max(0, Math.min(parent.width - width, Math.round(parent.width * pct) - (width / 2)));
                                }

                                Behavior on width { NumberAnimation { duration: 120 } }
                                Behavior on x {
                                    enabled: !root.isDraggingSeek
                                    NumberAnimation { duration: 750; easing.type: Easing.InOutQuart }
                                }
                            }
                        }

                        MouseArea {
                            id: seekArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            preventStealing: true

                            onPressed: (mouse) => {
                                root.isDraggingSeek = true;
                                let ratio = Math.max(0, Math.min(1.0, mouse.x / width));
                                root.dragPosition = ratio * (root.trackLength > 0 ? root.trackLength : 1);
                            }

                            onPositionChanged: (mouse) => {
                                if (pressed) {
                                    let ratio = Math.max(0, Math.min(1.0, mouse.x / width));
                                    root.dragPosition = ratio * (root.trackLength > 0 ? root.trackLength : 1);
                                }
                            }

                            onReleased: (mouse) => {
                                let ratio = Math.max(0, Math.min(1.0, mouse.x / width));
                                root.seekToRatio(ratio);
                                root.isDraggingSeek = false;
                            }
                        }
                    }

                    // Timestamps: Clean left anchor and right anchor
                    Item {
                        width: parent.width
                        height: 14

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.formatTime(root.isDraggingSeek ? root.dragPosition : root.currentPosition)
                            color: theme.textSub
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Medium
                        }

                        Text {
                            id: rightTimeTxt
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.trackLength > 0
                            text: {
                                if (root.trackLength <= 0) return "";
                                if (root.showRemainingTime) {
                                    let cur = root.isDraggingSeek ? root.dragPosition : root.currentPosition;
                                    let rem = Math.max(0, root.trackLength - cur);
                                    return "-" + root.formatTime(rem);
                                }
                                return root.formatTime(root.trackLength);
                            }
                            color: timeToggleMa.containsMouse ? theme.text : theme.textMuted
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Medium

                            MouseArea {
                                id: timeToggleMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.showRemainingTime = !root.showRemainingTime
                            }
                        }
                    }
                }

                // --- BALANCED PLAYBACK CONTROLS: Shuffle, Prev, Play/Pause, Next, Repeat ---
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14

                    // 1. Shuffle Button
                    Rectangle {
                        width: 32
                        height: 32
                        radius: 16
                        color: shufMa.containsMouse ? Qt.rgba(255, 255, 255, 0.08) : "transparent"
                        anchors.verticalCenter: parent.verticalCenter
                        scale: shufMa.pressed ? 0.90 : 1.0
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        opacity: (root.activePlayer && root.activePlayer.shuffleSupported) ? 1.0 : 0.4

                        Image {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            source: root.shuffleSvgUri
                            fillMode: Image.PreserveAspectFit
                        }

                        // Active Indicator Dot
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 3
                            height: 3
                            radius: 1.5
                            color: root.mediaAccentColor
                            visible: root.activePlayer && root.activePlayer.shuffle
                        }

                        MouseArea {
                            id: shufMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: (root.activePlayer && root.activePlayer.shuffleSupported) ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.toggleShuffle()
                        }
                    }

                    // 2. Previous Track Button
                    Rectangle {
                        width: 38
                        height: 38
                        radius: 19
                        color: root.retroCard
                            ? (prevMa.containsMouse ? (theme.isLight ? "#e2e8f0" : "#2d3748") : (theme.isLight ? "#ffffff" : "#1e2736"))
                            : (prevMa.containsMouse ? Qt.rgba(255, 255, 255, 0.10) : Qt.rgba(255, 255, 255, 0.04))
                        border.color: root.retroCard
                            ? (theme.isLight ? "#b9c2ce" : "#3b4c63")
                            : (prevMa.containsMouse ? Qt.rgba(255, 255, 255, 0.20) : Qt.rgba(255, 255, 255, 0.08))
                        border.width: 1
                        anchors.verticalCenter: parent.verticalCenter
                        scale: prevMa.pressed ? 0.88 : (prevMa.containsMouse ? 1.08 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Image {
                            anchors.centerIn: parent
                            width: 15
                            height: 15
                            source: root.prevSvgUri
                            fillMode: Image.PreserveAspectFit
                        }

                        MouseArea {
                            id: prevMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.activePlayer && root.activePlayer.canGoPrevious) root.activePlayer.previous();
                            }
                        }
                    }

                    // 3. Play / Pause Hero Button (Standard Brand Color, e.g. Spotify Green)
                    Item {
                        width: 48
                        height: 48
                        anchors.verticalCenter: parent.verticalCenter

                        // Gradient Button
                        Rectangle {
                            id: playBtn
                            anchors.fill: parent
                            radius: 24
                            gradient: Gradient {
                                orientation: Gradient.Vertical
                                GradientStop { position: 0.0; color: playMa.containsMouse ? Qt.lighter(root.mediaAccentColor, 1.15) : root.mediaAccentColor }
                                GradientStop { position: 1.0; color: Qt.darker(root.mediaAccentColor, 1.20) }
                            }
                            scale: playMa.pressed ? 0.90 : (playMa.containsMouse ? 1.06 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }

                            Image {
                                anchors.centerIn: parent
                                width: 17
                                height: 17
                                source: {
                                    let iconFill = root.isAccentLight ? "%2312151c" : "%23ffffff";
                                    return root.isPlaying ?
                                        "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='" + iconFill + "'><rect x='6' y='4' width='4' height='16' rx='1.5'/><rect x='14' y='4' width='4' height='16' rx='1.5'/></svg>" :
                                        "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='" + iconFill + "'><polygon points='6 4 20 12 6 20'/></svg>";
                                }
                                fillMode: Image.PreserveAspectFit
                            }

                            MouseArea {
                                id: playMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.activePlayer) root.activePlayer.togglePlaying();
                                }
                            }
                        }
                    }

                    // 4. Next Track Button
                    Rectangle {
                        width: 38
                        height: 38
                        radius: 19
                        color: root.retroCard
                            ? (nextMa.containsMouse ? (theme.isLight ? "#e2e8f0" : "#2d3748") : (theme.isLight ? "#ffffff" : "#1e2736"))
                            : (nextMa.containsMouse ? Qt.rgba(255, 255, 255, 0.10) : Qt.rgba(255, 255, 255, 0.04))
                        border.color: root.retroCard
                            ? (theme.isLight ? "#b9c2ce" : "#3b4c63")
                            : (nextMa.containsMouse ? Qt.rgba(255, 255, 255, 0.20) : Qt.rgba(255, 255, 255, 0.08))
                        border.width: 1
                        anchors.verticalCenter: parent.verticalCenter
                        scale: nextMa.pressed ? 0.88 : (nextMa.containsMouse ? 1.08 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Image {
                            anchors.centerIn: parent
                            width: 15
                            height: 15
                            source: root.nextSvgUri
                            fillMode: Image.PreserveAspectFit
                        }

                        MouseArea {
                            id: nextMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.activePlayer && root.activePlayer.canGoNext) root.activePlayer.next();
                            }
                        }
                    }

                    // 5. Repeat / Loop Button
                    Rectangle {
                        width: 32
                        height: 32
                        radius: 16
                        color: repMa.containsMouse ? Qt.rgba(255, 255, 255, 0.08) : "transparent"
                        anchors.verticalCenter: parent.verticalCenter
                        scale: repMa.pressed ? 0.90 : 1.0
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        opacity: (root.activePlayer && root.activePlayer.loopSupported) ? 1.0 : 0.4

                        Image {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            source: root.repeatSvgUri
                            fillMode: Image.PreserveAspectFit
                        }

                        // Active Indicator Dot
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 3
                            height: 3
                            radius: 1.5
                            color: root.mediaAccentColor
                            visible: root.activePlayer && (root.activePlayer.loopState !== MprisLoopState.None)
                        }

                        MouseArea {
                            id: repMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: (root.activePlayer && root.activePlayer.loopSupported) ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.cycleLoop()
                        }
                    }
                }


            }

            // Spider-Verse dimensional glitch bursts — above the card content
            SpiderVerseGlitchFx {
                id: svFx
                anchors.fill: parent
                z: 20
                active: root.isSpiderVerse && root.cardOpen
                isLive: true
                posterSource: (root.isMetroSpiderAlbum && root.artUrl !== "") ? root.artUrl : root.milesSpiderUri
                palette: (root.artUrl !== "" && root.hasDynamicPalette) ? [root.dynamicAlbumColor, root.dynamicAlbumColorSecondary, root.dynamicAlbumColorAccent] : []
                ambientEnabled: false
                sliceOpacity: 0.55
                cornerRadius: cardContainer.radius
            }
        }
    }
}
