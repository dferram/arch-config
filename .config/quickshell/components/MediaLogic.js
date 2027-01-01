.pragma library

function extractRawArtUrl(activePlayer) {
    if (!activePlayer) return "";
    // Browser players dump a tiny thumb to /tmp — when xesam:url carries
    // the YouTube watch URL the canonical ytimg thumb is far sharper
    // (sddefault always exists; getResolvedArtUrl upgrades to maxres).
    try {
        const meta = activePlayer.metadata;
        const xu = meta ? (meta["xesam:url"] || "").toString() : "";
        const m = /(?:youtube\.com\/watch\?[^ ]*v=|youtu\.be\/|youtube\.com\/(?:shorts|embed)\/)([A-Za-z0-9_-]{6,20})/.exec(xu);
        if (m) return "https://i.ytimg.com/vi/" + m[1] + "/sddefault.jpg";
    } catch (e) {}
    let u = "";
    try {
        if (activePlayer.trackArtUrl) u = activePlayer.trackArtUrl.toString();
    } catch (e) {}
    if (!u && activePlayer.metadata && activePlayer.metadata["mpris:artUrl"]) {
        try {
            u = activePlayer.metadata["mpris:artUrl"].toString();
        } catch (e) {}
    }
    return (u || "").trim();
}

function getResolvedArtUrl(url, homeDir) {
    if (!url) return "";
    if (url.startsWith("https://i.scdn.co/image/")) {
        let id = url.substring(url.lastIndexOf("/") + 1).split("?")[0];
        if (id) return "file://" + (homeDir || "") + "/.cache/spotify-covers/" + id + ".jpg";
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

function isLogoArtwork(isStremio, resolvedFallbackArtUrl, isSpiderMan, isSpiderVerse, url, isWide) {
    return !!isStremio
        || ((resolvedFallbackArtUrl || "") === "" && !!isSpiderMan && !isSpiderVerse)
        || /metahub\.space\/logo|\/logos?\//i.test(url || "")
        || !!isWide;
}

function isChristmasTrack(title, artist, album) {
    if (!title || title === "No Media Playing") return false;
    let hay = ((title || "") + " " + (artist || "") + " " + (album || "")).toLowerCase();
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

function isPolarExpressTrack(title, artist, album) {
    if (!title || title === "No Media Playing") return false;
    let hay = ((title || "") + " " + (artist || "") + " " + (album || "")).toLowerCase();
    return hay.indexOf("polar express") !== -1 || hay.indexOf("expreso polar") !== -1;
}

function isF1Track(title, artist, album) {
    let t = ((title || "") + " " + (artist || "") + " " + (album || "")).toLowerCase();
    let kws = ["formula 1", "formula1", "formula one", "f1 tv", "f1tv", "grand prix", "fia f1", "motorsport", "red bull racing", "scuderia ferrari", "mercedes amg f1", "checo perez", "max verstappen", "lewis hamilton", "fernando alonso", "qualifying", "f1:", "f1 -", "- f1", "| f1", "f1 live"];
    for (let i = 0; i < kws.length; i++) {
        if (t.indexOf(kws[i]) !== -1) return true;
    }
    return /(?:^|[\s\-_/|(\[])f1(?:$|[\s\-_/|)\].:])/i.test(t);
}

function isNbaTrack(title, artist, album) {
    let t = ((title || "") + " " + (artist || "") + " " + (album || "")).toLowerCase();
    let kws = ["nba", "basketball", "nba league pass", "nba tv", "nbatv", "nba.com", "national basketball association", "nba playoffs", "nba finals", "nba highlights", "lakers", "golden state warriors", "boston celtics", "chicago bulls", "dallas mavericks"];
    for (let i = 0; i < kws.length; i++) {
        if (t.indexOf(kws[i]) !== -1) return true;
    }
    return /(?:^|[\s\-_/|(\[])nba(?:$|[\s\-_/|)\].:])/i.test(t);
}

function isSpiderManTrack(title, artist, album) {
    let t = ((title || "") + " " + (artist || "") + " " + (album || "")).toLowerCase();
    let kws = ["spider-man", "spiderman", "spider man", "spider.man", "spider_man", "hombre araña", "hombre arana", "peter parker", "miles morales", "spider-verse", "spiderverse", "tu amigo y vecino"];
    for (let i = 0; i < kws.length; i++) {
        if (t.indexOf(kws[i]) !== -1) return true;
    }
    return false;
}

function isSpiderVerseTrack(title, artist, album) {
    let t = ((title || "") + " " + (artist || "") + " " + (album || "")).toLowerCase();
    let kws = ["spider-verse", "spiderverse", "spider verse", "into the spider", "across the spider", "beyond the spider", "miles morales", "gwen stacy", "spider-gwen", "spider gwen", "spider-punk", "spider punk", "hobie brown", "pavitr", "spider-ham", "spider-noir", "spider noir", "peni parker", "miguel o'hara", "miguel ohara", "spider-society", "spider society"];
    for (let i = 0; i < kws.length; i++) {
        if (t.indexOf(kws[i]) !== -1) return true;
    }
    return false;
}

function spiderVerseFilmOf(title, artist, album) {
    let t = ((title || "") + " " + (artist || "") + " " + (album || "")).toLowerCase();
    if (t.indexOf("beyond the spider") !== -1) return "beyond";
    if (t.indexOf("across the spider") !== -1) return "across";
    if (t.indexOf("into the spider") !== -1) return "into";
    return "";
}

function isDoomsdayTrack(title, artist, album) {
    let t = (title || "") + " " + (artist || "") + " " + (album || "");
    return /\bdoom\b|doomsday|doctor\s+doom|dr\.?\s*doom/i.test(t);
}

function isSeriesTrack(isCinemaMode, title, album) {
    if (!isCinemaMode) return false;
    let t = (title || "") + " " + (album || "");
    return /\(\s*\d+\s*x\s*\d+\s*\)/i.test(t) || /\bs\d{1,2}\s*e\d{1,2}\b/i.test(t) || /\b(temporada|season|ep\.?|episode|episodio)\b/i.test(t);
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

function detectPlatform(p, rawArt, toplevelTitles, platformCache, playerPlatformCache, banSocial) {
    if (!p) return "";
    let tTitle = (p.trackTitle || "").toLowerCase().trim();
    let tArtist = (p.trackArtist || "").toLowerCase().trim();
    let tAlbum = (p.trackAlbum || "").toLowerCase().trim();
    let ident = (p.identity || "").toLowerCase().trim();
    let dEntry = (p.desktopEntry || "").toLowerCase().trim();
    let dbName = (p.dbusName || "").toLowerCase().trim();
    let art = (rawArt || p.trackArtUrl || "").toString().toLowerCase().trim();
    let url = "";
    if (p.metadata && p.metadata["xesam:url"]) {
        url = (p.metadata["xesam:url"] || "").toString().toLowerCase().trim();
    }
    if (p.metadata && p.metadata["mpris:artUrl"]) {
        let mArt = (p.metadata["mpris:artUrl"] || "").toString().toLowerCase().trim();
        if (mArt && art.indexOf(mArt) === -1) art = art ? (art + " " + mArt) : mArt;
    }

    let cacheKey = (dbName || ident || "player") + "::" + tTitle + "::" + tArtist;
    let setCache = function(val) {
        if (platformCache) platformCache[cacheKey] = val;
        if (dbName && playerPlatformCache) playerPlatformCache[dbName] = val;
        return val;
    };

    if (ident.includes("stremio") || dEntry.includes("stremio") || dbName.includes("stremio") || art.includes("metahub.space")) {
        return setCache("stremio");
    }

    // Bar pill excludes social and messaging tabs
    if (banSocial) {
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
            if (platformCache && platformCache[cacheKey]) delete platformCache[cacheKey];
            return "";
        }
    }

    if (ident === "spotify" || dEntry === "spotify" || dbName.includes(".spotify") ||
        art.includes("scdn.co") || url.includes("spotify.com") ||
        tTitle.includes("spotify") || tArtist.includes("spotify")) {
        return setCache("spotify");
    }

    if (ident.includes("soundcloud") || url.includes("soundcloud.com") ||
        art.includes("sndcdn.com") || tTitle.includes("soundcloud") ||
        tArtist.includes("soundcloud")) {
        return setCache("soundcloud");
    }

    if (ident.includes("youtube") || url.includes("youtube.com") || url.includes("youtu.be") ||
        art.includes("ytimg.com") || art.includes("ggpht.com") ||
        tTitle.includes("youtube") || tArtist.includes("youtube")) {
        return setCache("youtube");
    }

    if (ident.includes("netflix") || url.includes("netflix.com") ||
        tTitle.includes("netflix") || tArtist.includes("netflix")) {
        return setCache("netflix");
    }

    if (ident.includes("disney") || url.includes("disneyplus.com") ||
        tTitle.includes("disney") || tArtist.includes("disney")) {
        return setCache("disney");
    }

    if (ident.includes("prime") || url.includes("primevideo.com") || url.includes("amazon.com/video") ||
        tTitle.includes("prime video") || tArtist.includes("prime video")) {
        return setCache("prime");
    }

    if (ident.includes("hbo") || url.includes("max.com") || url.includes("hbomax.com") ||
        tTitle.includes("hbo max") || tArtist.includes("hbo max")) {
        return setCache("hbomax");
    }

    // Browser MPRIS omits xesam:url; infer from open window titles or last cached platform
    if (ident.includes("chromium") || ident.includes("chrome") || ident.includes("firefox") ||
        ident.includes("brave") || ident.includes("edge") || ident.includes("zen") || ident.includes("browser")) {
        let titles = Array.isArray(toplevelTitles) ? toplevelTitles : [];

        for (let i = 0; i < titles.length; i++) {
            let wTitle = (titles[i] || "").toLowerCase();
            if (wTitle.includes("hbo max") || wTitle.includes("max.com") || wTitle.includes("hbomax.com")) {
                return setCache("hbomax");
            }
        }

        for (let i = 0; i < titles.length; i++) {
            let wTitle = (titles[i] || "").toLowerCase();
            if (wTitle.includes("soundcloud")) {
                return setCache("soundcloud");
            }
        }

        if (banSocial && (tArtist.length >= 2 || tTitle.length >= 2)) {
            for (let i = 0; i < titles.length; i++) {
                let wTitle = (titles[i] || "").toLowerCase();
                if (wTitle.includes(" by ")) {
                    if ((tArtist.length >= 2 && wTitle.includes(tArtist)) ||
                        (tTitle.length >= 2 && wTitle.includes(tTitle))) {
                        return setCache("soundcloud");
                    }
                }
                if (tArtist.length >= 3 && wTitle.includes(tArtist) && !wTitle.includes("youtube")) {
                    return setCache("soundcloud");
                }
            }
        }

        for (let i = 0; i < titles.length; i++) {
            let wTitle = (titles[i] || "").toLowerCase();
            if (wTitle.includes("youtube") || wTitle.includes("youtu.be")) {
                if (tTitle.length > 2) {
                    let cleanTrack = tTitle.replace(/[^a-z0-9\s]/g, " ").trim();
                    let words = cleanTrack.split(/\s+/).filter(function(w) { return w.length >= 3; });
                    for (let k = 0; k < words.length; k++) {
                        if (wTitle.includes(words[k])) {
                            return setCache("youtube");
                        }
                    }
                }
                if (tArtist.length > 2 && wTitle.includes(tArtist)) {
                    return setCache("youtube");
                }
            }
        }

        // Keep last detected platform when the user switches to a non-media tab
        if (platformCache && platformCache[cacheKey]) {
            return platformCache[cacheKey];
        }
        if (dbName && playerPlatformCache && playerPlatformCache[dbName]) {
            return playerPlatformCache[dbName];
        }
    }

    if (tTitle.length > 0) return "media";

    return "";
}
