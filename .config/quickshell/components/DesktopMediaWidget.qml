import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 448
    implicitHeight: 207

    radius: widgetTheme === "retro" ? 20 : theme.radius
    color: widgetTheme === "glass" ? theme.widgetGlass : "transparent"
    border.color: root.isDoomsday
        ? Qt.rgba(16/255, 185/255, 129/255, 0.48)
        : (root.isPolarExpress
            ? Qt.rgba(251/255, 191/255, 36/255, 0.65)
            : (widgetTheme === "glass" ? (root.isChristmasSong ? Qt.rgba(239/255, 68/255, 68/255, 0.48) : theme.borderSubtle) : (root.isChristmasSong ? Qt.rgba(239/255, 68/255, 68/255, 0.48) : "transparent")))
    border.width: (root.isDoomsday || root.isChristmasSong || root.isPolarExpress) ? 1 : (widgetTheme === "glass" ? 1 : 0)
    clip: !root.isDoomsday

    DoomKrackleAura {
        anchors.fill: parent
        active: root.isDoomsday && root.isLive && root.visible
        outerBleed: true
        cornerRadius: root.radius
        z: -1
    }

    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
    readonly property bool isRetro: widgetTheme === "retro"
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true
    property bool spectrumRespawn: true

    WidgetThemeBackdrop {
        widgetTheme: root.widgetTheme
        widgetColorMode: root.widgetColorMode
        retroHeaderHeight: 32
        retroHeaderTop: {
            if (!root.hasActiveMedia) return "#141821";
            if (root.isDoomsday) return "#065f46";
            if (root.isPolarExpress) return "#b45309";
            if (root.isChristmasSong) return "#b91c1c";
            if (root.isYouTube) return "#991b1b";
            if (root.isCinemaMode) {
                if (root.hasDynamicPalette && root.trackArtUrl !== "") return Qt.darker(root.albumColorPrimary, 1.45);
                return root.isSeries ? "#312e81" : "#18181b";
            }
            return (root.hasDynamicPalette && root.trackArtUrl !== "") ? Qt.darker(root.albumColorPrimary, 1.30) : "#3b5978";
        }
        retroHeaderBot: {
            if (!root.hasActiveMedia) return "#07090d";
            if (root.isDoomsday) return "#022c22";
            if (root.isPolarExpress) return "#451a03";
            if (root.isChristmasSong) return "#450a0a";
            if (root.isYouTube) return "#450a0a";
            if (root.isCinemaMode) {
                if (root.hasDynamicPalette && root.trackArtUrl !== "") return Qt.darker(root.albumColorPrimary, 2.20);
                return root.isSeries ? "#1e1b4b" : "#09090b";
            }
            return (root.hasDynamicPalette && root.trackArtUrl !== "") ? Qt.darker(root.albumColorPrimary, 1.80) : "#1e324a";
        }
    }

    Behavior on border.color { ColorAnimation { duration: 250 } }

    readonly property var wrapper: (root.parent && root.parent.parent && root.parent.parent.startDrag) ? root.parent.parent : null

    property string lastActivePlayerKey: ""
    function playerKey(p) {
        return p ? ((p.dbusName || "") + "|" + (p.identity || "")) : "";
    }

    // Find active MPRIS player, staying sticky on the last played/paused player
    readonly property var activePlayer: {
        let players = Mpris.players.values;
        if (!players || players.length === 0) return null;
        for (let i = 0; i < players.length; i++) {
            let p = players[i];
            if (p && p.playbackState === MprisPlaybackState.Playing) return p;
        }
        if (root.lastActivePlayerKey !== "") {
            for (let i = 0; i < players.length; i++) {
                if (root.playerKey(players[i]) === root.lastActivePlayerKey) return players[i];
            }
        }
        return players[0];
    }

    readonly property bool isPlaying: activePlayer ? (activePlayer.playbackState === MprisPlaybackState.Playing) : false
    readonly property string trackTitle: activePlayer ? (activePlayer.trackTitle || "No Media Playing") : "No Media Playing"
    readonly property string trackArtist: activePlayer ? (activePlayer.trackArtist || "Idle") : "Music Player Ready"
    readonly property string trackAlbum: activePlayer ? (activePlayer.trackAlbum || "") : ""
    readonly property bool isChristmasSong: {
        if (!activePlayer || trackTitle === "No Media Playing") return false;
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
        if (!activePlayer || trackTitle === "No Media Playing") return false;
        let hay = (trackTitle + " " + trackArtist + " " + trackAlbum).toLowerCase();
        return hay.indexOf("polar express") !== -1 || hay.indexOf("expreso polar") !== -1;
    }
    property bool artIsFallbackIcon: false
    property string resolvedFallbackArtUrl: ""
    readonly property string rawArtUrl: {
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
    property var platformCache: ({})
    property var playerPlatformCache: ({})

    function detectPlayerPlatform(p) {
        if (!p) return "";
        let tTitle = (p.trackTitle || "").toLowerCase().trim();
        let tArtist = (p.trackArtist || "").toLowerCase().trim();
        let ident = (p.identity || "").toLowerCase().trim();
        let dEntry = (p.desktopEntry || "").toLowerCase().trim();
        let dbName = (p.dbusName || "").toLowerCase().trim();
        let art = rawArtUrl.toLowerCase().trim();
        let url = (p.metadata && p.metadata["xesam:url"])
            ? p.metadata["xesam:url"].toString().toLowerCase().trim()
            : "";
        let cacheKey = (dbName || ident || "player") + "::" + tTitle + "::" + tArtist;

        if (ident.includes("stremio") || dEntry.includes("stremio") || dbName.includes("stremio") || art.includes("metahub.space")) {
            platformCache[cacheKey] = "stremio";
            if (dbName) playerPlatformCache[dbName] = "stremio";
            return "stremio";
        }
        if (ident === "spotify" || dEntry === "spotify" || dbName.includes(".spotify") || art.includes("scdn.co") || url.includes("spotify.com") || tTitle.includes("spotify") || tArtist.includes("spotify")) {
            platformCache[cacheKey] = "spotify";
            if (dbName) playerPlatformCache[dbName] = "spotify";
            return "spotify";
        }
        if (ident.includes("soundcloud") || url.includes("soundcloud.com") || art.includes("sndcdn.com") || tTitle.includes("soundcloud") || tArtist.includes("soundcloud")) {
            platformCache[cacheKey] = "soundcloud";
            if (dbName) playerPlatformCache[dbName] = "soundcloud";
            return "soundcloud";
        }
        if (ident.includes("youtube") || url.includes("youtube.com") || url.includes("youtu.be") || art.includes("ytimg.com") || art.includes("ggpht.com") || tTitle.includes("youtube") || tArtist.includes("youtube")) {
            platformCache[cacheKey] = "youtube";
            if (dbName) playerPlatformCache[dbName] = "youtube";
            return "youtube";
        }
        if (ident.includes("netflix") || url.includes("netflix.com") || tTitle.includes("netflix") || tArtist.includes("netflix")) return "netflix";
        if (ident.includes("disney") || url.includes("disneyplus.com") || tTitle.includes("disney") || tArtist.includes("disney")) return "disney";
        if (ident.includes("prime") || url.includes("primevideo.com") || url.includes("amazon.com/video") || tTitle.includes("prime video") || tArtist.includes("prime video")) return "prime";
        if (ident.includes("hbo") || url.includes("max.com") || url.includes("hbomax.com") || tTitle.includes("hbo max") || tArtist.includes("hbo max")) return "hbomax";

        // Browser heuristics (Chromium/Firefox expose generic identity & empty xesam:url)
        if (ident.includes("chromium") || ident.includes("chrome") || ident.includes("firefox") ||
            ident.includes("brave") || ident.includes("edge") || ident.includes("zen") || ident.includes("browser")) {
            try {
                if (typeof Hyprland !== "undefined" && Hyprland.toplevels && Hyprland.toplevels.values) {
                    let toplevels = Hyprland.toplevels.values;
                    for (let i = 0; i < toplevels.length; i++) {
                        let wTitle = (toplevels[i].title || "").toLowerCase();
                        if (wTitle.includes("hbo max") || wTitle.includes("max.com") || wTitle.includes("hbomax.com")) {
                            platformCache[cacheKey] = "hbomax";
                            if (dbName) playerPlatformCache[dbName] = "hbomax";
                            return "hbomax";
                        }
                        if (wTitle.includes("soundcloud")) {
                            platformCache[cacheKey] = "soundcloud";
                            if (dbName) playerPlatformCache[dbName] = "soundcloud";
                            return "soundcloud";
                        }
                        if (wTitle.includes("youtube") || wTitle.includes("youtu.be")) {
                            if (tTitle.length > 2) {
                                let cleanTrack = tTitle.replace(/[^a-z0-9\s]/g, " ").trim();
                                let words = cleanTrack.split(/\s+/).filter(function(w) { return w.length >= 3; });
                                for (let k = 0; k < words.length; k++) {
                                    if (wTitle.includes(words[k])) {
                                        platformCache[cacheKey] = "youtube";
                                        if (dbName) playerPlatformCache[dbName] = "youtube";
                                        return "youtube";
                                    }
                                }
                            }
                            if (tArtist.length > 2 && wTitle.includes(tArtist)) {
                                platformCache[cacheKey] = "youtube";
                                if (dbName) playerPlatformCache[dbName] = "youtube";
                                return "youtube";
                            }
                        }
                    }
                }
            } catch(e) {}

            if (platformCache[cacheKey]) return platformCache[cacheKey];
            if (dbName && playerPlatformCache[dbName]) return playerPlatformCache[dbName];
        }

        // Generic fallback — any MPRIS player reporting a track shows as "media"
        if (tTitle.length > 0) return "media";

        return "";
    }

    readonly property string currentPlatform: detectPlayerPlatform(activePlayer)
    readonly property bool isSpotify: currentPlatform === "spotify"
    readonly property bool isYouTube: currentPlatform === "youtube"
    readonly property bool isSoundCloud: currentPlatform === "soundcloud"
    readonly property bool isNetflix: currentPlatform === "netflix"
    readonly property bool isDisney: currentPlatform === "disney"
    readonly property bool isPrimeVideo: currentPlatform === "prime"
    readonly property bool isHboMax: currentPlatform === "hbomax"
    readonly property bool isStremio: currentPlatform === "stremio"
    readonly property bool isF1: {
        let t = (trackTitle + " " + trackArtist + " " + trackAlbum).toLowerCase();
        let kws = ["formula 1", "formula1", "formula one", "f1 tv", "f1tv", "grand prix", "fia f1", "motorsport", "red bull racing", "scuderia ferrari", "mercedes amg f1", "checo perez", "max verstappen", "lewis hamilton", "fernando alonso", "qualifying", "f1:", "f1 -", "- f1", "| f1", "f1 live"];
        for (let i = 0; i < kws.length; i++) {
            if (t.indexOf(kws[i]) !== -1) return true;
        }
        return /(?:^|[\s\-_/|(\[])f1(?:$|[\s\-_/|)\].:])/i.test(t);
    }
    readonly property bool isNba: {
        let t = (trackTitle + " " + trackArtist + " " + trackAlbum).toLowerCase();
        let kws = ["nba", "basketball", "nba league pass", "nba tv", "nbatv", "nba.com", "national basketball association", "nba playoffs", "nba finals", "nba highlights", "lakers", "golden state warriors", "boston celtics", "chicago bulls", "dallas mavericks"];
        for (let i = 0; i < kws.length; i++) {
            if (t.indexOf(kws[i]) !== -1) return true;
        }
        return /(?:^|[\s\-_/|(\[])nba(?:$|[\s\-_/|)\].:])/i.test(t);
    }
    readonly property bool isSpiderMan: {
        let t = (trackTitle + " " + trackArtist + " " + trackAlbum).toLowerCase();
        let kws = ["spider-man", "spiderman", "spider man", "spider.man", "spider_man", "hombre araña", "hombre arana", "peter parker", "miles morales", "spider-verse", "spiderverse", "tu amigo y vecino"];
        for (let i = 0; i < kws.length; i++) {
            if (t.indexOf(kws[i]) !== -1) return true;
        }
        return false;
    }
    // Spider-Verse film content specifically (Into/Across/Beyond the Spider-Verse + Spider-Society cast)
    readonly property bool isSpiderVerse: {
        let t = (trackTitle + " " + trackArtist + " " + trackAlbum).toLowerCase();
        let kws = ["spider-verse", "spiderverse", "spider verse", "into the spider", "across the spider", "beyond the spider", "miles morales", "gwen stacy", "spider-gwen", "spider gwen", "spider-punk", "spider punk", "hobie brown", "pavitr", "spider-ham", "spider-noir", "spider noir", "peni parker", "miguel o'hara", "miguel ohara", "spider-society", "spider society"];
        for (let i = 0; i < kws.length; i++) {
            if (t.indexOf(kws[i]) !== -1) return true;
        }
        return false;
    }
    // Which Spider-Verse film the current media references: "into" | "across" | "beyond" | ""
    readonly property string spiderVerseFilm: {
        let t = (trackTitle + " " + trackArtist + " " + trackAlbum).toLowerCase();
        if (t.indexOf("beyond the spider") !== -1) return "beyond";
        if (t.indexOf("across the spider") !== -1) return "across";
        if (t.indexOf("into the spider") !== -1) return "into";
        return "";
    }
    // Title art per film — anything else Spider-Verse tears the red Miles spider
    readonly property string spiderVerseArtUri: {
        if (spiderVerseFilm === "beyond") return "file://" + Quickshell.shellPath("assets/beyond-spiderverse-bg.jpg");
        if (spiderVerseFilm === "across") return "file://" + Quickshell.shellPath("assets/across-spiderverse-logo.png");
        if (spiderVerseFilm === "into") return "file://" + Quickshell.shellPath("assets/into-spiderverse-logo.png");
        return "file://" + Quickshell.shellPath("assets/miles-spider-graffiti.png");
    }
    readonly property bool isDoomsday: {
        let t = (trackTitle + " " + trackArtist + " " + trackAlbum);
        return /\bdoom\b|doomsday|doctor\s+doom|dr\.?\s*doom/i.test(t);
    }

    readonly property string playerBrandName: {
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

    readonly property string f1SvgUri: "file:///home/ferram/.local/share/icons/f1.png"
    readonly property string nbaSvgUri: "file:///home/ferram/.local/share/icons/nba.svg"
    readonly property string soundcloudSvgUri: Qt.resolvedUrl("../icons/soundcloud.svg")
    readonly property string spotifySvgUri: {
        let col = root.isRetro ? "%23ffffff" : theme.urlColor(root.albumColorPrimary);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'><g transform='translate(12, 12) scale(0.78) translate(-12, -12)'><path fill-rule='evenodd' clip-rule='evenodd' d='M12 0C5.373 0 0 5.373 0 12s5.373 12 12 12 12-5.373 12-12S18.627 0 12 0zm5.521 17.34c-.24.359-.66.48-1.021.24-2.82-1.74-6.36-2.101-10.561-1.141-.418.122-.779-.179-.899-.539-.12-.421.18-.78.54-.9 4.56-1.021 8.52-.6 11.64 1.32.42.18.479.659.301 1.02zm1.44-3.3c-.301.42-.841.6-1.262.3-3.239-1.98-8.159-2.58-11.939-1.38-.479.12-1.02-.12-1.14-.6-.12-.48.12-1.021.6-1.141C9.6 9.9 15 10.561 18.72 12.84c.361.181.54.78.241 1.2zm.12-3.36C15.24 8.4 8.82 8.16 5.16 9.301c-.6.179-1.2-.181-1.38-.721-.18-.601.18-1.2.72-1.381 4.26-1.26 11.28-1.02 15.721 1.621.539.3.719 1.02.419 1.56-.299.421-1.02.599-1.559.3z' fill='" + col + "'/></g></svg>";
    }
    readonly property string youtubeSvgUri: root.isRetro
        ? Quickshell.shellPath("icons/youtube-retro.svg")
        : Quickshell.shellPath("icons/youtube-glass.svg")
    readonly property string defaultMediaSvgUri: {
        let col = root.isRetro ? "%23ffffff" : "%2394a3b8";
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'><g transform='translate(12, 12) scale(0.78) translate(-12, -12)'><path d='M12 3v10.55c-.59-.34-1.27-.55-2-.55-2.21 0-4 1.79-4 4s1.79 4 4 4 4-1.79 4-4V7h4V3h-6z' fill='" + col + "'/></g></svg>";
    }
    readonly property string netflixSvgUri: "file:///home/ferram/.local/share/icons/netflix.svg"
    readonly property string disneySvgUri: "file:///home/ferram/.local/share/icons/disney.svg"
    readonly property string primeSvgUri: "file:///home/ferram/.local/share/icons/prime.svg"
    readonly property string hboMaxSvgUri: "file:///home/ferram/.local/share/icons/hbo.svg"
    readonly property string stremioSvgUri: "file:///home/ferram/.local/share/icons/stremio.svg"
    readonly property string spiderSvgUri: "file:///home/ferram/.local/share/icons/spiderman.png"
    readonly property string milesLogoUri: "file://" + Quickshell.shellPath("assets/miles-spider-logo.png")
    readonly property string doomSvgUri: "file:///home/ferram/.local/share/icons/doom.png"
    readonly property string heroIconUri: {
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
        if (/\bavengers?\b|\bendgame\b|infinity war|earth'?s mightiest/i.test(t)) return "file:///home/ferram/.local/share/icons/avengers.png";
        return "";
    }
    readonly property string platformIconSource: {
        if (isF1) return f1SvgUri;
        if (isNba) return nbaSvgUri;
        if (isSpiderVerse) return milesLogoUri;
        if (isSpiderMan) return spiderSvgUri;
        if (isDoomsday) return doomSvgUri;
        if (heroIconUri !== "") return heroIconUri;
        if (isStremio) return stremioSvgUri;
        if (isYouTube) return youtubeSvgUri;
        if (isSpotify) return spotifySvgUri;
        if (isSoundCloud) return soundcloudSvgUri;
        if (isNetflix) return netflixSvgUri;
        if (isDisney) return disneySvgUri;
        if (isPrimeVideo) return primeSvgUri;
        if (isHboMax) return hboMaxSvgUri;
        return defaultMediaSvgUri;
    }
    readonly property bool isNativeArtPlatform: {
        if (!activePlayer) return true;
        let ident = (activePlayer.identity || "").toLowerCase();
        let dEntry = (activePlayer.desktopEntry || "").toLowerCase();
        let dbName = (activePlayer.dbusName || "").toLowerCase();
        let tTitle = (activePlayer.trackTitle || "").toLowerCase();
        let art = rawArtUrl.toLowerCase();
        let url = (activePlayer.metadata && activePlayer.metadata["xesam:url"])
            ? activePlayer.metadata["xesam:url"].toString().toLowerCase()
            : "";

        if (ident === "spotify" || dEntry === "spotify" || dbName.includes(".spotify") || art.includes("scdn.co") || url.includes("spotify.com")) {
            return true;
        }
        if (ident.includes("stremio") || dEntry.includes("stremio") || dbName.includes("stremio")) {
            return true;
        }
        if (ident.includes("youtube") || url.includes("youtube.com") || url.includes("youtu.be") || art.includes("ytimg.com") || art.includes("ggpht.com") || tTitle.includes("youtube")) {
            return true;
        }
        return false;
    }

    readonly property bool hasActiveMedia: activePlayer !== null && (activePlayer.trackTitle || "").trim() !== ""

    function checkDesktopArt() {
        artIsFallbackIcon = false;
        resolvedFallbackArtUrl = "";
        if (!hasActiveMedia) {
            artCheckProc.running = false;
            return;
        }
        let isChromiumImg = rawArtUrl !== "" && rawArtUrl.indexOf(".org.chromium.Chromium") !== -1;
        let hasValidTitle = trackTitle !== "" && trackTitle !== "No Media Playing";

        if (isNativeArtPlatform) {
            if (isChromiumImg) {
                artCheckProc.running = false;
                artCheckProc.command = ["/home/ferram/.local/bin/hypr-media-palette", "--check-art", rawArtUrl, trackTitle];
                artCheckProc.running = true;
            }
            return;
        }

        if (isChromiumImg || (rawArtUrl === "" && hasValidTitle)) {
            artCheckProc.running = false;
            artCheckProc.command = ["/home/ferram/.local/bin/hypr-media-palette", "--check-art", "--resolve-poster", rawArtUrl, trackTitle];
            artCheckProc.running = true;
        }
    }
    onHasActiveMediaChanged: checkDesktopArt()
    onRawArtUrlChanged: { checkDesktopArt(); searchedArtUrl = ""; maybeSearchHiResArt(); }
    onTrackTitleChanged: checkDesktopArt()
    onCurrentPlatformChanged: maybeSearchHiResArt()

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
    Process {
        id: artCheckProc
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.hasActiveMedia) return;
                let res = text.trim();
                if (res === "FALLBACK_BROWSER_ICON") {
                    root.artIsFallbackIcon = true;
                    root.resolvedFallbackArtUrl = "";
                } else if (res.startsWith("ART:")) {
                    root.artIsFallbackIcon = true;
                    root.resolvedFallbackArtUrl = res.substring(4).trim();
                }
            }
        }
    }
    Component.onCompleted: checkDesktopArt()
    readonly property bool isCinemaMode: isStremio || isNetflix || isDisney || isPrimeVideo || isHboMax
    readonly property bool isVideoMode: isYouTube || isCinemaMode
    readonly property bool isSeries: {
        if (!isCinemaMode) return false;
        let t = trackTitle + " " + trackAlbum;
        return /\(\s*\d+\s*x\s*\d+\s*\)/i.test(t) || /\bs\d{1,2}\s*e\d{1,2}\b/i.test(t) || /\b(temporada|season|ep\.?|episode|episodio)\b/i.test(t);
    }

    property real currentPosition: 0
    property real trackLength: 0
    property bool isDraggingSeek: false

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

    function updateTrackLength() {
        if (!root.activePlayer) {
            root.trackLength = 0;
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
        let len = root.activePlayer.length;
        let pos = root.activePlayer.position;
        if (typeof len === "number" && !isNaN(len) && len > 0) {
            if (len > 100000) len = len / 1000000.0;
            if (typeof pos === "number" && !isNaN(pos)) {
                if (pos > 100000 && len > 0 && pos > len * 10) pos = pos / 1000000.0;
                // Ignore bogus length when player doesn't export mpris:length and mirrors position
                if (Math.abs(len - pos) < 0.5) {
                    root.trackLength = 0;
                    return;
                }
            }
            root.trackLength = (len > 86400) ? 0 : len;
            return;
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

    Connections {
        target: root.activePlayer
        function onLengthChanged() { root.updateTrackLength(); }
        function onPositionChanged() { root.syncPosition(); }
        function onPlaybackStateChanged() { root.updateTrackLength(); root.syncPosition(); }
        function onMetadataChanged() { root.updateTrackLength(); root.syncPosition(); }
        function onTrackTitleChanged() { root.updateTrackLength(); root.syncPosition(); }
    }

    Timer {
        id: videoProgressTimer
        interval: 1000
        running: root.isVideoMode && root.isLive && root.activePlayer !== null && root.isPlaying && !root.isDraggingSeek
        repeat: true
        onTriggered: root.syncPosition()
    }

    onActivePlayerChanged: {
        if (activePlayer && activePlayer.playbackState === MprisPlaybackState.Playing) {
            lastActivePlayerKey = playerKey(activePlayer);
        }
        root.syncPosition();
    }
    onIsPlayingChanged: root.syncPosition()

    Process { id: videoSeekProc }

    function seekToRatio(ratio) {
        if (!root.activePlayer || root.trackLength <= 0) return;
        let clampedRatio = Math.max(0, Math.min(1.0, ratio));
        let targetSec = clampedRatio * root.trackLength;
        root.currentPosition = targetSec;
        if (root.activePlayer.canSeek) {
            try { root.activePlayer.position = targetSec; } catch(e) {}
        }
        let pName = root.activePlayer.dbusName || "";
        if (pName.startsWith("org.mpris.MediaPlayer2.")) {
            pName = pName.replace("org.mpris.MediaPlayer2.", "");
            videoSeekProc.command = ["playerctl", "-p", pName, "position", Math.round(targetSec).toString()];
            videoSeekProc.running = true;
        }
    }

    readonly property string trackArtUrl: artIsFallbackIcon ? resolvedFallbackArtUrl : (searchedArtUrl !== "" ? searchedArtUrl : rawArtUrl)

    // Dynamic album-art color palette (hypr-media-palette → 3 colors)
    property color dynamicAlbumColor: "#e2e8f0"
    property color dynamicAlbumColorSecondary: "#cbd5e1"
    property color dynamicAlbumColorAccent: "#94a3b8"
    property bool hasDynamicPalette: false

    property color albumColorPrimary: {
        if (root.isDoomsday) return "#10b981";
        if (root.isPolarExpress) return "#f59e0b";
        if (root.isChristmasSong) return "#ef4444";
        if (trackArtUrl !== "" && hasDynamicPalette) return dynamicAlbumColor;
        return (theme.blueLight != "" ? theme.blueLight : theme.blue);
    }
    property color albumColorSecondary: (trackArtUrl !== "" && hasDynamicPalette && !root.isChristmasSong && !root.isDoomsday) ? dynamicAlbumColorSecondary : Qt.lighter(albumColorPrimary, 1.25)
    property color albumColorAccent: (trackArtUrl !== "" && hasDynamicPalette && !root.isChristmasSong && !root.isDoomsday) ? dynamicAlbumColorAccent : Qt.lighter(albumColorSecondary, 1.35)

    property bool isAccentLight: (0.299 * albumColorPrimary.r + 0.587 * albumColorPrimary.g + 0.114 * albumColorPrimary.b) > 0.70

    Behavior on albumColorPrimary { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }
    Behavior on albumColorSecondary { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }
    Behavior on albumColorAccent { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }

    Process {
        id: paletteProc
        stdout: StdioCollector {
            function parsePalette(raw) {
                let lines = (raw || "").trim().split("\n");
                let colorLines = [];
                for (let i = 0; i < lines.length; i++) {
                    let ln = lines[i].trim();
                    if (ln.startsWith("#")) colorLines.push(ln);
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

    function updatePalette() {
        let art = root.trackArtUrl;
        if (art && art !== "") {
            if (paletteProc.running) paletteProc.running = false;
            paletteProc.command = ["/home/ferram/.local/bin/hypr-media-palette", art, root.trackTitle, root.trackAlbum];
            paletteProc.running = true;
        } else {
            root.hasDynamicPalette = false;
            root.dynamicAlbumColor = "#e2e8f0";
            root.dynamicAlbumColorSecondary = "#cbd5e1";
            root.dynamicAlbumColorAccent = "#94a3b8";
        }
    }
    onTrackArtUrlChanged: updatePalette()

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

    // Warm Golden Christmas Glow for The Polar Express
    Rectangle {
        visible: root.isPolarExpress
        anchors.fill: parent
        radius: root.radius
        z: 0
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.96, 0.62, 0.04, 0.16) }
            GradientStop { position: 0.6; color: Qt.rgba(0.71, 0.33, 0.04, 0.08) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Polar Express Silhouette Train + Glowing Golden Windows & Front Headlight Beam
    Image {
        visible: root.isPolarExpress
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 10
        anchors.bottomMargin: -4
        width: 245
        height: 64
        z: 0
        opacity: 0.75
        fillMode: Image.PreserveAspectFit
        smooth: true
        source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 360 92'>" +
                "<!-- Headlight beam is painted by the atmosphere Canvas (soft gradients) -->" +
                "<circle cx='58' cy='52' r='3' fill='%23fef3c7'/>" +
                "<circle cx='58' cy='52' r='1.4' fill='%23ffffff'/>" +
                "<!-- Locomotive -->" +
                "<g fill='%2326334c'>" +
                "<path d='M58 76 L46 76 L58 66 Z'/>" +
                "<rect x='58' y='48' width='58' height='22' rx='2'/>" +
                "<rect x='66' y='34' width='8' height='15' rx='1'/>" +
                "<path d='M63 34 L77 34 L75 30 L65 30 Z'/>" +
                "<circle cx='88' cy='46' r='4.5'/><circle cx='103' cy='47' r='3.5'/>" +
                "<rect x='116' y='37' width='26' height='34' rx='1.5'/>" +
                "<path d='M113 37 L145 37 L142 33 L116 33 Z'/>" +
                "<rect x='144' y='52' width='22' height='18' rx='1'/>" +
                "<circle cx='66' cy='74' r='4.5'/><circle cx='78' cy='74' r='4.5'/>" +
                "<circle cx='93' cy='72' r='6.5'/><circle cx='108' cy='72' r='6.5'/>" +
                "<circle cx='125' cy='72' r='6.5'/><circle cx='150' cy='74' r='4.5'/><circle cx='161' cy='74' r='4.5'/>" +
                "<rect x='166' y='67' width='6' height='2'/>" +
                "<!-- Car 1 -->" +
                "<rect x='172' y='41' width='56' height='29' rx='2'/>" +
                "<path d='M170 41 L230 41 L226 37 L174 37 Z'/>" +
                "<circle cx='182' cy='74' r='4.5'/><circle cx='193' cy='74' r='4.5'/>" +
                "<circle cx='207' cy='74' r='4.5'/><circle cx='218' cy='74' r='4.5'/>" +
                "<rect x='228' y='67' width='5' height='2'/>" +
                "<!-- Car 2 -->" +
                "<rect x='233' y='41' width='56' height='29' rx='2'/>" +
                "<path d='M231 41 L291 41 L287 37 L235 37 Z'/>" +
                "<circle cx='243' cy='74' r='4.5'/><circle cx='254' cy='74' r='4.5'/>" +
                "<circle cx='268' cy='74' r='4.5'/><circle cx='279' cy='74' r='4.5'/>" +
                "<rect x='289' y='67' width='5' height='2'/>" +
                "<!-- Car 3 -->" +
                "<rect x='294' y='41' width='56' height='29' rx='2'/>" +
                "<path d='M292 41 L352 41 L348 37 L296 37 Z'/>" +
                "<circle cx='304' cy='74' r='4.5'/><circle cx='315' cy='74' r='4.5'/>" +
                "<circle cx='329' cy='74' r='4.5'/><circle cx='340' cy='74' r='4.5'/>" +
                "</g>" +
                "<!-- Settled snow caps on the roofs (Polar Express style) -->" +
                "<g fill='%23fdf3dd' stroke='%23e0d2b4' stroke-width='0.6' stroke-opacity='0.5'>" +
                "<ellipse cx='70' cy='29.5' rx='5' ry='2.2'/>" +
                "<path d='M57 48 Q66 44.5 76 45.5 Q88 43.5 100 45 Q110 44.5 116 47 L116 48 Z'/>" +
                "<path d='M113 34.5 Q121 29.5 129 30.5 Q138 29 145 33 L145 35.5 L113 35.5 Z'/>" +
                "<path d='M143 52 Q150 48.5 157 50 Q163 49 166 51.5 L166 53 L143 53 Z'/>" +
                "<path d='M170 37.5 Q186 32.5 202 33.5 Q217 32.5 230 36.5 L230 38.5 L170 38.5 Z'/>" +
                "<path d='M231 37.5 Q247 32.5 263 33.5 Q278 32.5 291 36.5 L291 38.5 L231 38.5 Z'/>" +
                "<path d='M292 37.5 Q308 32.5 324 33.5 Q339 32.5 352 36.5 L352 38.5 L292 38.5 Z'/>" +
                "</g>" +
                "<!-- Window glow is painted by the atmosphere Canvas (real radial gradients) -->" +
                "<!-- Lit windows: amber body, hot core at top, a few dimmed for realism -->" +
                "<rect x='123' y='42' width='12' height='12' rx='1.5' fill='%23fcd34d'/>" +
                "<rect x='125' y='42' width='8' height='5' rx='1' fill='%23fef3c7'/>" +
                "<g fill='%23fcd34d'>" +
                "<rect x='178' y='46' width='7' height='12' rx='1'/><rect x='188' y='46' width='7' height='12' rx='1'/>" +
                "<rect x='208' y='46' width='7' height='12' rx='1'/><rect x='218' y='46' width='5' height='12' rx='1'/>" +
                "<rect x='239' y='46' width='7' height='12' rx='1'/><rect x='249' y='46' width='7' height='12' rx='1'/>" +
                "<rect x='259' y='46' width='7' height='12' rx='1'/><rect x='279' y='46' width='5' height='12' rx='1'/>" +
                "<rect x='310' y='46' width='7' height='12' rx='1'/><rect x='320' y='46' width='7' height='12' rx='1'/>" +
                "<rect x='330' y='46' width='7' height='12' rx='1'/><rect x='340' y='46' width='5' height='12' rx='1'/>" +
                "</g>" +
                "<g fill='%23b45309'>" +
                "<rect x='198' y='46' width='7' height='12' rx='1'/>" +
                "<rect x='269' y='46' width='7' height='12' rx='1'/>" +
                "<rect x='300' y='46' width='7' height='12' rx='1'/>" +
                "</g>" +
                "<g fill='%23fef3c7'>" +
                "<rect x='180' y='46' width='3' height='5' rx='0.8'/><rect x='190' y='46' width='3' height='5' rx='0.8'/>" +
                "<rect x='210' y='46' width='3' height='5' rx='0.8'/><rect x='219' y='46' width='2' height='5' rx='0.8'/>" +
                "<rect x='241' y='46' width='3' height='5' rx='0.8'/><rect x='251' y='46' width='3' height='5' rx='0.8'/>" +
                "<rect x='261' y='46' width='3' height='5' rx='0.8'/><rect x='280' y='46' width='2' height='5' rx='0.8'/>" +
                "<rect x='312' y='46' width='3' height='5' rx='0.8'/><rect x='322' y='46' width='3' height='5' rx='0.8'/>" +
                "<rect x='332' y='46' width='3' height='5' rx='0.8'/><rect x='341' y='46' width='2' height='5' rx='0.8'/>" +
                "</g>" +
                "</svg>"
    }

    // Animated steam puffs rising from the locomotive stack
    Canvas {
        id: steamCanvas
        visible: root.isPolarExpress
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 10
        anchors.bottomMargin: -4
        width: 245
        height: 64
        z: 0
        opacity: 0.78
        property var puffs: []
        property int tick: 0

        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            // Warm ambient glow under the cars — stretched radial ellipse, soft edges all around
            ctx.save();
            ctx.translate(140, 47);
            ctx.scale(9.5, 1.0);
            let amb = ctx.createRadialGradient(0, 0, 0.5, 0, 0, 11);
            amb.addColorStop(0, "rgba(245,158,11,0.16)");
            amb.addColorStop(0.5, "rgba(245,158,11,0.09)");
            amb.addColorStop(1, "rgba(245,158,11,0)");
            ctx.fillStyle = amb;
            ctx.fillRect(-12, -12, 24, 24);
            ctx.restore();

            // Headlight beam — wide soft cone: radial gradient stretched horizontally
            ctx.save();
            ctx.translate(22, 36.1);
            ctx.scale(3.6, 0.9);
            let beam = ctx.createRadialGradient(0, 0, 1, 0, 0, 12);
            beam.addColorStop(0, "rgba(253,230,138,0.30)");
            beam.addColorStop(0.45, "rgba(253,230,138,0.14)");
            beam.addColorStop(1, "rgba(253,230,138,0)");
            ctx.fillStyle = beam;
            ctx.fillRect(-13, -13, 26, 26);
            ctx.restore();

            // Tighter bright core of the beam
            ctx.save();
            ctx.translate(30, 36.1);
            ctx.scale(2.8, 0.42);
            let core = ctx.createRadialGradient(0, 0, 0.5, 0, 0, 10);
            core.addColorStop(0, "rgba(254,243,199,0.34)");
            core.addColorStop(0.6, "rgba(253,230,138,0.14)");
            core.addColorStop(1, "rgba(253,230,138,0)");
            ctx.fillStyle = core;
            ctx.fillRect(-12, -12, 24, 24);
            ctx.restore();

            // Headlight lamp glow (soft radial falloff)
            let lamp = ctx.createRadialGradient(39.5, 36.1, 0.5, 39.5, 36.1, 14);
            lamp.addColorStop(0, "rgba(254,243,199,0.9)");
            lamp.addColorStop(0.3, "rgba(253,230,138,0.4)");
            lamp.addColorStop(0.7, "rgba(245,158,11,0.12)");
            lamp.addColorStop(1, "rgba(245,158,11,0)");
            ctx.fillStyle = lamp;
            ctx.fillRect(24, 21, 31, 31);

            // Soft radial bloom on every lit window (svg cx*0.6806, cy*0.6806+0.72)
            let wins = [
                [87.8, 33.4, 12],   // cab
                [123.5, 36.1, 9], [130.4, 36.1, 9], [144.0, 36.1, 9], [150.1, 36.1, 9],
                [165.0, 36.1, 9], [171.9, 36.1, 9], [178.7, 36.1, 9], [191.6, 36.1, 9],
                [213.4, 36.1, 9], [220.2, 36.1, 9], [227.0, 36.1, 9], [233.1, 36.1, 9]
            ];
            for (let i = 0; i < wins.length; i++) {
                let w = wins[i];
                let g = ctx.createRadialGradient(w[0], w[1], 0.5, w[0], w[1], w[2]);
                g.addColorStop(0, "rgba(254,243,199,0.55)");
                g.addColorStop(0.35, "rgba(251,191,36,0.30)");
                g.addColorStop(0.7, "rgba(245,158,11,0.10)");
                g.addColorStop(1, "rgba(245,158,11,0)");
                ctx.fillStyle = g;
                ctx.fillRect(w[0] - w[2], w[1] - w[2], w[2] * 2, w[2] * 2);
            }

            for (let i = 0; i < puffs.length; i++) {
                let p = puffs[i];
                // two-tone puff: soft outer, brighter core
                ctx.beginPath();
                ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2);
                ctx.fillStyle = "rgba(226, 232, 240, " + (p.a * 0.55) + ")";
                ctx.fill();
                ctx.beginPath();
                ctx.arc(p.x - p.r * 0.18, p.y - p.r * 0.18, p.r * 0.62, 0, Math.PI * 2);
                ctx.fillStyle = "rgba(241, 245, 249, " + (p.a * 0.5) + ")";
                ctx.fill();
            }
        }

        Timer {
            interval: 55
            repeat: true
            running: steamCanvas.visible
            onTriggered: {
                steamCanvas.tick++;
                let arr = steamCanvas.puffs;
                // Spawn a new puff at the stack mouth (~svg 70,30 -> ~48,21 px)
                if (steamCanvas.tick % 5 === 0 && arr.length < 16) {
                    arr.push({
                        x: 47 + Math.random() * 3,
                        y: 21,
                        r: 1.6 + Math.random() * 1.2,
                        vy: 0.30 + Math.random() * 0.15,
                        vx: 0.22 + Math.random() * 0.20,
                        a: 0.42 + Math.random() * 0.18,
                        wob: Math.random() * Math.PI * 2
                    });
                }
                for (let i = arr.length - 1; i >= 0; i--) {
                    let p = arr[i];
                    p.wob += 0.11;
                    p.x += p.vx + Math.sin(p.wob) * 0.18;
                    p.y -= p.vy;
                    p.r += 0.14;
                    p.a *= 0.955;
                    if (p.a < 0.03 || p.y < -12) arr.splice(i, 1);
                }
                steamCanvas.puffs = arr;
                steamCanvas.requestPaint();
            }
        }
    }

    // Snowfall + settled snow bank (strictly inside widget border, starts below header)
    Item {
        id: mediaSnowWrap
        anchors.fill: parent
        anchors.margins: 2
        visible: root.isChristmasSong || root.isPolarExpress
        z: 0
        layer.enabled: visible
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: mediaSnowWrap.width
                height: mediaSnowWrap.height
                radius: Math.max(0, root.radius - 2)
            }
        }

        Canvas {
            id: mediaSnowCanvas
            anchors.fill: parent
            anchors.topMargin: root.isRetro ? 32 : 0
            property var flakes: []

            function initFlakes() {
                let arr = [];
                for (let i = 0; i < 28; i++) {
                    arr.push({
                        x: Math.random() * Math.max(1, width),
                        y: Math.random() * Math.max(1, height),
                        r: 0.9 + Math.random() * 1.5,
                        vy: 0.24 + Math.random() * 0.36,
                        vx: (Math.random() - 0.5) * 0.18,
                        alpha: 0.28 + Math.random() * 0.38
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

                // Solid settled snow bank along the bottom
                ctx.beginPath();
                ctx.moveTo(0, height);
                for (let x = 0; x <= width; x += 6) {
                    let wy = height - 10 + Math.sin(x * 0.04) * 2.5 + Math.cos(x * 0.02) * 1.5;
                    ctx.lineTo(x, wy);
                }
                ctx.lineTo(width, height);
                ctx.closePath();
                ctx.fillStyle = "rgba(" + rgb + ", 0.85)";
                ctx.fill();

                // Soft crest highlight along the bank's top edge
                ctx.beginPath();
                for (let x = 0; x <= width; x += 6) {
                    let wy = height - 10 + Math.sin(x * 0.04) * 2.5 + Math.cos(x * 0.02) * 1.5;
                    if (x === 0) ctx.moveTo(x, wy + 1); else ctx.lineTo(x, wy + 1);
                }
                ctx.strokeStyle = "rgba(" + rgb + ", 0.6)";
                ctx.lineWidth = 1.6;
                ctx.stroke();

                // Clean single-circle snowflakes
                for (let i = 0; i < flakes.length; i++) {
                    let f = flakes[i];
                    let a = root.isPolarExpress ? Math.min(0.95, f.alpha * 1.45) : Math.min(0.85, f.alpha * 1.25);
                    ctx.beginPath();
                    ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
                    ctx.fillStyle = "rgba(" + rgb + ", " + a + ")";
                    ctx.fill();
                }
            }

            Timer {
                interval: 50
                repeat: true
                running: (root.isChristmasSong || root.isPolarExpress) && mediaSnowWrap.visible
                onTriggered: {
                    if (mediaSnowCanvas.flakes.length === 0) mediaSnowCanvas.initFlakes();
                    let list = mediaSnowCanvas.flakes;
                    for (let i = 0; i < list.length; i++) {
                        let f = list[i];
                        f.y += f.vy;
                        f.x += f.vx;
                        if (f.y > mediaSnowCanvas.height + 4) {
                            f.y = -4;
                            f.x = Math.random() * mediaSnowCanvas.width;
                        }
                        if (f.x < -4) f.x = mediaSnowCanvas.width + 4;
                        if (f.x > mediaSnowCanvas.width + 4) f.x = -4;
                    }
                    mediaSnowCanvas.requestPaint();
                }
            }
        }
    }

    // Album-art tinted luminous wash (dynamic cover color bleeds into the card, glass only)
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        visible: !root.isRetro && root.hasDynamicPalette && root.trackArtUrl !== "" && !root.isChristmasSong
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(root.albumColorPrimary.r, root.albumColorPrimary.g, root.albumColorPrimary.b, 0.30) }
            GradientStop { position: 0.45; color: Qt.rgba(root.albumColorSecondary.r, root.albumColorSecondary.g, root.albumColorSecondary.b, 0.12) }
            GradientStop { position: 1.0; color: Qt.rgba(root.albumColorPrimary.r, root.albumColorPrimary.g, root.albumColorPrimary.b, 0.05) }
        }
    }

    ColumnLayout {
        id: contentLayout
        anchors.fill: parent
        anchors.leftMargin: root.isRetro ? 13 : 16
        anchors.rightMargin: root.isRetro ? 13 : 16
        anchors.topMargin: root.isRetro ? 4 : 14
        anchors.bottomMargin: root.isRetro ? 11 : 14
        spacing: root.isRetro ? 8 : 10
        z: 1
        transform: Translate {
            x: svFx.glitchActive ? svFx.glitchX * 0.40 : 0
            y: svFx.glitchActive ? svFx.glitchY * 0.35 : 0
        }

        // Header strip — sits inside the Aqua band in retro
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            spacing: 6

            Rectangle {
                Layout.preferredWidth: root.isRetro ? 24 : 18
                Layout.preferredHeight: root.isRetro ? 24 : 18
                Layout.alignment: Qt.AlignVCenter
                radius: root.isRetro ? 6 : 0
                color: "transparent"
                gradient: root.isRetro ? platformBadgeGrad : null
                border.width: root.isRetro ? 1 : 0
                border.color: Qt.rgba(0, 0, 0, 0.55)
                clip: true

                Gradient {
                    id: platformBadgeGrad
                    GradientStop { position: 0.0; color: "#3d4c68" }
                    GradientStop { position: 0.49; color: "#28354c" }
                    GradientStop { position: 0.50; color: "#1c2637" }
                    GradientStop { position: 1.0; color: "#141b28" }
                }

                Image {
                    anchors.centerIn: parent
                    source: root.platformIconSource
                    width: root.isRetro ? 20 : (root.isVideoMode ? 17 : 15)
                    height: root.isRetro ? 20 : (root.isVideoMode ? 17 : 15)
                    sourceSize.width: 24
                    sourceSize.height: 24
                    fillMode: Image.PreserveAspectFit
                    mipmap: true
                    smooth: true
                }

                Rectangle {
                    visible: root.isRetro
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.margins: 1.5
                    height: parent.height * 0.45
                    radius: 5
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.42) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                    }
                }
            }
            Text {
                text: root.playerBrandName
                color: root.isRetro ? "#ffffff" : (root.isPlaying ? root.albumColorPrimary : theme.textDim)
                font.family: theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 0.3
                Layout.alignment: Qt.AlignVCenter
            }
            Item { Layout.fillWidth: true }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

        Row {
            anchors.fill: parent
            spacing: 14
            visible: !root.hasActiveMedia

            // Left: Skeuomorphic realistic Vinyl Disc
            VinylDisc {
                width: parent.height
                height: parent.height
                anchors.verticalCenter: parent.verticalCenter
                isRetro: root.isRetro
                isLight: root.isLight
            }

            // Right: Black idle equalizer (no text, no service buttons)
            Item {
                width: parent.width - parent.height - 14
                height: parent.height
                anchors.verticalCenter: parent.verticalCenter

                RetroWell {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 52
                    isRetro: root.isRetro
                    isLight: root.isLight
                    flatColor: Qt.rgba(0, 0, 0, 0.45)
                    flatBorder: Qt.rgba(255, 255, 255, 0.08)
                    flatRadius: 10
                    clip: true

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 7
                        anchors.rightMargin: 7
                        anchors.topMargin: 6
                        anchors.bottomMargin: 6
                        spacing: 3

                        Repeater {
                            model: 24
                            delegate: Item {
                                required property int index
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 2
                                    color: Qt.rgba(0, 0, 0, 0.28)
                                }

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 4
                                    radius: 2
                                    color: "#090b0f"
                                }

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 6
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 2
                                    radius: 1
                                    color: "#181d26"
                                }
                            }
                        }
                    }
                }
            }
        }

        Row {
            anchors.fill: parent
            spacing: 14
            visible: root.hasActiveMedia

        // Vinyl disc with the album art as center label (audio sources)
        VinylDisc {
            visible: !root.isYouTube && !root.isVideoMode && !root.isStremio && !(root.isSpiderMan && !root.isSpiderVerse)
            width: parent.height
            height: parent.height
            anchors.verticalCenter: parent.verticalCenter
            isRetro: root.isRetro
            isLight: root.isLight
            artUrl: root.getResolvedArtUrl(root.trackArtUrl)
            fallbackArtUrl: root.trackArtUrl
            spinning: root.isPlaying
        }

        // Album / Video Artwork Container
        Item {
            id: artContainer
            visible: root.isYouTube || root.isVideoMode || root.isStremio || (root.isSpiderMan && !root.isSpiderVerse)
            width: (root.isYouTube && !root.isSpiderVerse) ? 174 : parent.height
            height: (root.isYouTube && !root.isSpiderVerse) ? 98 : parent.height
            anchors.verticalCenter: parent.verticalCenter

            RectangularGlow {
                id: artGlow
                anchors.fill: artTile
                visible: !root.isRetro && root.trackArtUrl !== "" && artImg.status === Image.Ready
                glowRadius: root.isPlaying ? 16 : 8
                spread: 0.12
                color: Qt.rgba(root.albumColorPrimary.r, root.albumColorPrimary.g, root.albumColorPrimary.b, root.isPlaying ? 0.45 : 0.18)
                cornerRadius: 14

                Behavior on glowRadius { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                Behavior on color { ColorAnimation { duration: 300 } }
            }

            Rectangle {
                id: artPlaceholder
                anchors.fill: parent
                radius: root.isRetro ? 9 : 14
                color: root.isRetro ? (root.isLight ? "#c6d0de" : "#0b111a") : Qt.rgba(1, 1, 1, 0.06)
                border.color: root.isRetro ? (root.isLight ? "#94a3b8" : "#334155") : Qt.rgba(255, 255, 255, 0.10)
                border.width: root.isRetro ? 1.2 : 1

                Text {
                    anchors.centerIn: parent
                    visible: root.trackArtUrl === "" || artImg.status !== Image.Ready
                    text: "󰎆"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 32
                    color: root.isPlaying ? root.albumColorPrimary : theme.textDim
                }
            }

            // 3D drop shadow for retro skeuomorphic cover
            Rectangle {
                anchors.fill: artTile
                anchors.topMargin: 2
                anchors.bottomMargin: -2
                visible: root.isRetro && root.trackArtUrl !== "" && artImg.status === Image.Ready
                radius: 14
                color: Qt.rgba(0, 0, 0, 0.50)
            }

            Item {
                id: artTile
                anchors.fill: parent
                visible: root.trackArtUrl !== "" && artImg.status === Image.Ready
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: artTile.width
                        height: artTile.height
                        radius: 14
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: root.isStremio ? "#0b0f17" : theme.surface
                }

                // Soft centered color aura for Stremio transparent logos (high contrast, never washes out the logo)
                Canvas {
                    anchors.fill: parent
                    visible: root.isStremio
                    property color auraColor: root.albumColorPrimary
                    onAuraColorChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        let w = width;
                        let h = height;
                        ctx.clearRect(0, 0, w, h);
                        if (w <= 0 || h <= 0) return;
                        let r = Math.max(w, h) * 0.68;
                        let g = ctx.createRadialGradient(w / 2, h / 2, r * 0.05, w / 2, h / 2, r);
                        g.addColorStop(0.0, Qt.rgba(auraColor.r, auraColor.g, auraColor.b, 0.34));
                        g.addColorStop(0.55, Qt.rgba(auraColor.r, auraColor.g, auraColor.b, 0.12));
                        g.addColorStop(1.0, Qt.rgba(auraColor.r, auraColor.g, auraColor.b, 0.0));
                        ctx.fillStyle = g;
                        ctx.fillRect(0, 0, w, h);
                    }
                }

                Image {
                    id: artImg
                    anchors.fill: parent
                    anchors.margins: root.isStremio ? 8 : 0
                    property bool useFallbackArt: false
                    property string trackedArtUrl: root.trackArtUrl
                    onTrackedArtUrlChanged: useFallbackArt = false
                    source: useFallbackArt ? root.trackArtUrl : root.getResolvedArtUrl(root.trackArtUrl)
                    // Fit Stremio/Spider-Man logos completely; crop YouTube thumbnails & album covers full-bleed
                    fillMode: (root.resolvedFallbackArtUrl === "" && ((root.isSpiderMan && !root.isSpiderVerse) || root.isStremio))
                        ? Image.PreserveAspectFit
                        : Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    mipmap: true
                    smooth: true

                    onStatusChanged: {
                        if (status === Image.Error && !useFallbackArt) {
                            useFallbackArt = true;
                        }
                    }
                }

                // Skeuomorphic iOS 6 / Aqua glossy glass overlay & inner bevel (retro mode)
                Canvas {
                    anchors.fill: parent
                    visible: root.isRetro
                    antialiasing: true
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        let w = width;
                        let h = height;
                        ctx.clearRect(0, 0, w, h);
                        if (w <= 0 || h <= 0) return;

                        let g = ctx.createLinearGradient(0, 0, 0, h * 0.46);
                        g.addColorStop(0.0, "rgba(255, 255, 255, 0.24)");
                        g.addColorStop(0.65, "rgba(255, 255, 255, 0.07)");
                        g.addColorStop(1.0, "rgba(255, 255, 255, 0.0)");
                        ctx.fillStyle = g;
                        ctx.beginPath();
                        ctx.moveTo(0, 0);
                        ctx.lineTo(w, 0);
                        ctx.lineTo(w, h * 0.36);
                        ctx.quadraticCurveTo(w * 0.5, h * 0.50, 0, h * 0.36);
                        ctx.closePath();
                        ctx.fill();
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: "transparent"
                    visible: root.isRetro || root.isStremio
                    border.width: 1
                    border.color: root.isStremio
                        ? Qt.rgba(root.albumColorPrimary.r, root.albumColorPrimary.g, root.albumColorPrimary.b, 0.42)
                        : Qt.rgba(255, 255, 255, 0.24)
                }
            }
        }

        // Track Info & Controls
        Column {
            width: parent.width - artContainer.width - 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            // Title (chromatic Spider-Verse split only during glitch bursts)
            Item {
                width: parent.width
                height: desktopTitleMain.implicitHeight

                Text {
                    width: parent.width
                    x: svFx.glitchActive ? svFx.glitchX : 0
                    text: desktopTitleMain.text
                    color: svFx.glitchColorA
                    opacity: (root.isSpiderVerse && svFx.glitchActive) ? 0.85 : 0
                    font.family: theme.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    x: svFx.glitchActive ? -svFx.glitchX : 0
                    text: desktopTitleMain.text
                    color: svFx.glitchColorB
                    opacity: (root.isSpiderVerse && svFx.glitchActive) ? 0.85 : 0
                    font.family: theme.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                Text {
                    id: desktopTitleMain
                    text: root.trackTitle
                    color: theme.text
                    font.family: theme.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                    width: parent.width
                }
            }

            // Artist
            Text {
                text: root.trackArtist
                color: theme.textSub
                font.family: theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                elide: Text.ElideRight
                width: parent.width
            }

            // Controls Row
            Row {
                spacing: 12

                // Prev Track Button
                RetroMetalButton {
                    width: 30
                    height: 30
                    isRetro: root.isRetro
                    isLight: root.isLight
                    hovered: prevHov.containsMouse
                    pressed: prevHov.pressed
                    flatColor: prevHov.containsMouse ? theme.surfaceActive : Qt.rgba(1, 1, 1, 0.08)
                    flatBorder: theme.borderSubtle
                    flatRadius: 15
                    retroRadius: 15

                    Text {
                        anchors.centerIn: parent
                        text: "󰒮"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                        color: root.isRetro ? (root.isLight ? "#1a222d" : "#f1f5f9") : theme.text
                    }

                    MouseArea {
                        id: prevHov
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.activePlayer && root.activePlayer.canGoPrevious) {
                                root.activePlayer.previous();
                            }
                        }
                    }
                }

                // Play / Pause Button
                RetroMetalButton {
                    width: 32
                    height: 32
                    isRetro: root.isRetro
                    isLight: root.isLight
                    hovered: playHov.containsMouse
                    pressed: playHov.pressed
                    flatColor: playHov.containsMouse ? Qt.lighter(root.albumColorPrimary, 1.12) : root.albumColorPrimary
                    flatBorder: "transparent"
                    flatRadius: 16
                    retroRadius: 16

                    Text {
                        anchors.centerIn: parent
                        text: root.isPlaying ? "󰏤" : "󰐊"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 14
                        color: root.isRetro ? (root.isLight ? "#1a222d" : "#ffffff") : (root.isChristmasSong ? "#ffffff" : (root.isAccentLight ? "#0a0d14" : "#ffffff"))
                    }

                    MouseArea {
                        id: playHov
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.activePlayer) {
                                root.activePlayer.togglePlaying();
                            }
                        }
                    }
                }

                // Next Track Button
                RetroMetalButton {
                    width: 30
                    height: 30
                    isRetro: root.isRetro
                    isLight: root.isLight
                    hovered: nextHov.containsMouse
                    pressed: nextHov.pressed
                    flatColor: nextHov.containsMouse ? theme.surfaceActive : Qt.rgba(1, 1, 1, 0.08)
                    flatBorder: theme.borderSubtle
                    flatRadius: 15
                    retroRadius: 15

                    Text {
                        anchors.centerIn: parent
                        text: "󰒭"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                        color: root.isRetro ? (root.isLight ? "#1a222d" : "#f1f5f9") : theme.text
                    }

                    MouseArea {
                        id: nextHov
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.activePlayer && root.activePlayer.canGoNext) {
                                root.activePlayer.next();
                            }
                        }
                    }
                }
            }

            // Live audio spectrum visualizer (Music only)
            RetroWell {
                id: visualizerBox
                visible: !root.isVideoMode
                width: parent.width
                height: 42
                isRetro: root.isRetro
                isLight: root.isLight
                flatColor: root.isChristmasSong ? Qt.rgba(0.03, 0.02, 0.01, 0.65) : Qt.rgba(0, 0, 0, 0.40)
                flatBorder: Qt.rgba(root.albumColorPrimary.r, root.albumColorPrimary.g, root.albumColorPrimary.b, 0.30)
                flatRadius: 10
                clip: true

                RowLayout {
                    id: barsRow
                    anchors.fill: parent
                    anchors.leftMargin: 7
                    anchors.rightMargin: 7
                    anchors.topMargin: 5
                    anchors.bottomMargin: 5
                    spacing: 3

                    property var barHeights: []
                    property var peakHeights: []
                    property real twinklePhase: 0.0

                    Timer {
                        interval: 45
                        repeat: true
                        running: root.isChristmasSong && visualizerBox.visible
                        onTriggered: barsRow.twinklePhase += 0.16
                    }

                    Timer {
                        id: spectrumRespawnDelay
                        interval: 1500
                        onTriggered: root.spectrumRespawn = true
                    }

                    Process {
                        id: spectrumProc
                        command: ["python3", Quickshell.shellPath("scripts/spectrum.py")]
                        running: root.isPlaying && visualizerBox.visible && root.isLive && root.spectrumRespawn
                        onExited: {
                            if (root.isPlaying && visualizerBox.visible && root.isLive) {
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
                                        newPeaks.push(Math.max(target, oldP - 1.2));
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

                            Rectangle {
                                anchors.fill: parent
                                radius: 2
                                color: root.isChristmasSong ? Qt.rgba(245/255, 158/255, 11/255, 0.05) : Qt.rgba(255, 255, 255, 0.04)
                            }

                            Rectangle {
                                id: dBarRect
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                radius: 2
                                readonly property real twinkleWave: root.isChristmasSong
                                    ? Math.max(0.0, Math.sin(barsRow.twinklePhase + ((index * 13 + 7) % 19) * 0.37))
                                    : 0.0
                                readonly property real lightIntensity: root.isChristmasSong
                                    ? Math.pow(twinkleWave, 3) * 0.78
                                    : 0.0
                                readonly property bool isWarmGoldBar: (index % 3 === 0)
                                height: (barsRow.barHeights && barsRow.barHeights[index]) ? barsRow.barHeights[index] : 4
                                border.width: (root.isChristmasSong && lightIntensity > 0.22) ? 0.8 : 0
                                border.color: (root.isChristmasSong && lightIntensity > 0.22)
                                    ? Qt.rgba(1.0, 0.95, 0.78, lightIntensity * 0.85)
                                    : "transparent"
                                gradient: Gradient {
                                    orientation: Gradient.Vertical
                                    GradientStop {
                                        position: 0.0
                                        color: root.isChristmasSong
                                            ? (dBarRect.isWarmGoldBar ? "#fbbf24" : "#f59e0b")
                                            : root.albumColorPrimary
                                    }
                                    GradientStop {
                                        position: 1.0
                                        color: root.isChristmasSong
                                            ? Qt.rgba(146/255, 64/255, 14/255, 0.34)
                                            : Qt.rgba(root.albumColorPrimary.r, root.albumColorPrimary.g, root.albumColorPrimary.b, 0.35)
                                    }
                                }

                                // Warm incandescent filament sparkle (Christmas)
                                Rectangle {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    visible: root.isChristmasSong && dBarRect.lightIntensity > 0.04
                                    opacity: dBarRect.lightIntensity * 0.78
                                    gradient: Gradient {
                                        orientation: Gradient.Vertical
                                        GradientStop { position: 0.0; color: "#fffbeb" }
                                        GradientStop { position: 0.5; color: "#fef08a" }
                                        GradientStop { position: 1.0; color: "#f59e0b" }
                                    }
                                }

                                Behavior on height {
                                    NumberAnimation { duration: 70; easing.type: Easing.OutQuad }
                                }
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottomMargin: {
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

                // Black Kirby-krackle embers drifting up through the EQ bars while Doom holds the widget
                Canvas {
                    id: barsKrackleCanvas
                    anchors.fill: parent
                    visible: root.isDoomsday
                    z: 4
                    property var dots: []

                    function seedDots() {
                        let arr = [];
                        for (let i = 0; i < 30; i++) {
                            arr.push({
                                x: Math.random(),
                                y: Math.random(),
                                r: 0.7 + Math.random() * 1.5,
                                vy: 0.0016 + Math.random() * 0.0030,
                                vx: (Math.random() - 0.5) * 0.0010,
                                a: 0.35 + Math.random() * 0.50,
                                ph: Math.random() * Math.PI * 2
                            });
                        }
                        dots = arr;
                    }

                    Component.onCompleted: seedDots()

                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        for (let i = 0; i < dots.length; i++) {
                            let d = dots[i];
                            let pulse = 0.55 + 0.45 * Math.sin(d.ph);
                            ctx.globalAlpha = d.a * pulse;
                            ctx.fillStyle = "#020604";
                            ctx.beginPath();
                            ctx.arc(d.x * width, d.y * height, d.r, 0, Math.PI * 2);
                            ctx.fill();
                        }
                        ctx.globalAlpha = 1.0;
                    }

                    Timer {
                        interval: 55
                        repeat: true
                        running: barsKrackleCanvas.visible && root.isLive
                        onTriggered: {
                            if (barsKrackleCanvas.dots.length === 0) barsKrackleCanvas.seedDots();
                            let list = barsKrackleCanvas.dots;
                            for (let i = 0; i < list.length; i++) {
                                let d = list[i];
                                d.y -= d.vy;
                                d.x += d.vx + Math.sin(d.ph * 0.4) * 0.0006;
                                d.ph += 0.11;
                                if (d.y < -0.05) {
                                    d.y = 1.05;
                                    d.x = Math.random();
                                }
                                if (d.x < -0.05) d.x = 1.05;
                                if (d.x > 1.05) d.x = -0.05;
                            }
                            barsKrackleCanvas.requestPaint();
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.activePlayer) root.activePlayer.togglePlaying();
                    }
                }
            }

            // Video / Cinema progress bar (YouTube, Stremio, Netflix, Disney+, Prime, HBO)
            Item {
                id: videoProgressBox
                visible: root.isVideoMode
                width: parent.width
                height: 36
                clip: true

                readonly property color barAccent: root.isDoomsday
                    ? "#10b981"
                    : (root.isYouTube
                        ? "#ff0000"
                        : (root.isCinemaMode && !root.hasDynamicPalette ? (root.isSeries ? "#818cf8" : "#f59e0b") : root.albumColorPrimary))
                readonly property real progressRatio: (root.trackLength > 0)
                    ? Math.max(0, Math.min(1.0, root.currentPosition / root.trackLength))
                    : 0

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    spacing: 6

                    Item {
                        id: seekTrack
                        width: parent.width
                        height: 14

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: seekMa.containsMouse || root.isDraggingSeek ? 6 : 4
                            radius: height / 2
                            color: root.isRetro ? (root.isLight ? Qt.rgba(0, 0, 0, 0.14) : Qt.rgba(1, 1, 1, 0.14)) : Qt.rgba(1, 1, 1, 0.12)

                            Rectangle {
                                visible: root.trackLength > 0
                                width: parent.width * videoProgressBox.progressRatio
                                height: parent.height
                                radius: parent.radius
                                color: videoProgressBox.barAccent
                            }

                            // Indeterminate active sweep when player doesn't export total duration (e.g. Stremio)
                            Rectangle {
                                id: indeterminateFill
                                visible: root.trackLength <= 0
                                width: parent.width * 0.30
                                height: parent.height
                                radius: parent.radius
                                color: videoProgressBox.barAccent
                                opacity: root.isPlaying ? 0.92 : 0.45
                                property real sweepPos: 0.0
                                x: (parent.width - width) * sweepPos

                                SequentialAnimation on sweepPos {
                                    running: root.isVideoMode && root.trackLength <= 0 && root.isPlaying && root.isLive
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 0.0; to: 1.0; duration: 1800; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 1.0; to: 0.0; duration: 1800; easing.type: Easing.InOutSine }
                                }
                            }
                        }

                        Rectangle {
                            width: seekMa.containsMouse || root.isDraggingSeek ? 11 : 8
                            height: width
                            radius: width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - width, parent.width * videoProgressBox.progressRatio - width / 2))
                            visible: root.trackLength > 0
                            color: "#ffffff"
                            border.color: videoProgressBox.barAccent
                            border.width: 1.5
                        }

                        // Black Kirby-krackle embers riding the seek bar while Doom holds the widget
                        Canvas {
                            id: seekKrackleCanvas
                            anchors.fill: parent
                            visible: root.isDoomsday
                            z: 4
                            property var dots: barsKrackleCanvas.dots.length > 0 ? barsKrackleCanvas.dots : []

                            Component.onCompleted: {
                                if (dots.length === 0) {
                                    let arr = [];
                                    for (let i = 0; i < 26; i++) {
                                        arr.push({
                                            x: Math.random(), y: Math.random(),
                                            r: 0.7 + Math.random() * 1.4,
                                            vy: 0.0014 + Math.random() * 0.0026,
                                            vx: (Math.random() - 0.5) * 0.0009,
                                            a: 0.35 + Math.random() * 0.50,
                                            ph: Math.random() * Math.PI * 2
                                        });
                                    }
                                    dots = arr;
                                }
                            }

                            onPaint: {
                                let ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                for (let i = 0; i < dots.length; i++) {
                                    let d = dots[i];
                                    let pulse = 0.55 + 0.45 * Math.sin(d.ph);
                                    ctx.globalAlpha = d.a * pulse;
                                    ctx.fillStyle = "#020604";
                                    ctx.beginPath();
                                    ctx.arc(d.x * width, d.y * height, d.r, 0, Math.PI * 2);
                                    ctx.fill();
                                }
                                ctx.globalAlpha = 1.0;
                            }

                            Timer {
                                interval: 55
                                repeat: true
                                running: seekKrackleCanvas.visible && root.isLive
                                onTriggered: {
                                    let list = seekKrackleCanvas.dots;
                                    for (let i = 0; i < list.length; i++) {
                                        let d = list[i];
                                        d.y -= d.vy;
                                        d.x += d.vx + Math.sin(d.ph * 0.4) * 0.0006;
                                        d.ph += 0.11;
                                        if (d.y < -0.05) { d.y = 1.05; d.x = Math.random(); }
                                        if (d.x < -0.05) d.x = 1.05;
                                        if (d.x > 1.05) d.x = -0.05;
                                    }
                                    seekKrackleCanvas.requestPaint();
                                }
                            }
                        }

                        MouseArea {
                            id: seekMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: root.trackLength > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onPressed: mouse => {
                                if (root.trackLength <= 0) return;
                                root.isDraggingSeek = true;
                                root.seekToRatio(mouse.x / Math.max(1, width));
                            }
                            onPositionChanged: mouse => {
                                if (pressed && root.trackLength > 0) {
                                    root.seekToRatio(mouse.x / Math.max(1, width));
                                }
                            }
                            onReleased: root.isDraggingSeek = false
                            onCanceled: root.isDraggingSeek = false
                        }
                    }

                    Row {
                        width: parent.width
                        Text {
                            width: parent.width / 2
                            text: root.formatTime(root.currentPosition)
                            color: theme.textDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            horizontalAlignment: Text.AlignLeft
                        }
                        Text {
                            width: parent.width / 2
                            text: root.trackLength > 0 ? root.formatTime(root.trackLength) : ""
                            visible: root.trackLength > 0
                            color: theme.textDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
            }
        }
        }
    }
    }

    // Franchise emblem backdrop (Avengers/hero logos) — behind the widget content
    Image {
        anchors.centerIn: parent
        z: 0
        width: parent.height * 0.82
        height: parent.height * 0.82
        source: root.heroIconUri !== "" ? root.heroIconUri : (root.trackArtUrl === "" ? root.platformIconSource : "")
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        opacity: 0.16
        visible: !root.isSpiderVerse && root.hasActiveMedia && source !== ""
    }

    // Album art backdrop when there is no themed logo — Spotify covers fill behind.
    // Masked to the card's rounded corners like artTile (clip: only cuts rect bounds,
    // and root.clip is off entirely for Doomsday's aura bleed).
    Item {
        id: artBackdropClip
        anchors.fill: parent
        z: 0
        visible: !root.isSpiderVerse && root.hasActiveMedia && root.heroIconUri === "" && root.trackArtUrl !== ""

        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: artBackdropClip.width
                height: artBackdropClip.height
                radius: root.radius
            }
        }

        Image {
            anchors.fill: parent
            property bool useFallbackArt: false
            property string trackedArtUrl: root.trackArtUrl
            onTrackedArtUrlChanged: useFallbackArt = false
            source: useFallbackArt ? root.trackArtUrl : root.getResolvedArtUrl(root.trackArtUrl)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            opacity: 0.16

            onStatusChanged: {
                if (status === Image.Error && !useFallbackArt) {
                    useFallbackArt = true;
                }
            }
        }
    }

    // Spider-Verse ambient wash — behind the widget content (vinyl stays crisp)
    SpiderVerseGlitchFx {
        anchors.fill: parent
        z: 0
        active: root.isSpiderVerse && root.hasActiveMedia
        isLive: root.isLive
        palette: (root.trackArtUrl !== "" && root.hasDynamicPalette) ? [root.dynamicAlbumColor, root.dynamicAlbumColorSecondary, root.dynamicAlbumColorAccent] : []
        burstEnabled: false
        backdropSource: root.spiderVerseArtUri
        backdropOpacity: 0.62
        backdropCenterY: root.spiderVerseFilm === "beyond" ? 0.43 : 0.5
        halftoneEnabled: false
        speedLinesEnabled: false
        frameEnabled: false
        glowsEnabled: true
        washOpacity: 0.14
        cornerRadius: root.radius
    }

    // Spider-Verse dimensional glitch bursts — above the widget content.
    // Slices tear the Beyond the Spider-Verse logo (not the square cover) — the widget is wide enough to take it.
    SpiderVerseGlitchFx {
        id: svFx
        anchors.fill: parent
        z: 2
        active: root.isSpiderVerse && root.hasActiveMedia
        isLive: root.isLive
        palette: (root.trackArtUrl !== "" && root.hasDynamicPalette) ? [root.dynamicAlbumColor, root.dynamicAlbumColorSecondary, root.dynamicAlbumColorAccent] : []
        ambientEnabled: false
        posterSource: root.spiderVerseArtUri
        slicesEnabled: true
        sliceOpacity: 0.72
        glitchChance: 0.45
        burstSteps: 5
        burstIntensity: 1.6
        cornerRadius: root.radius
    }
}
