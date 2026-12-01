import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../theme"

Rectangle {
    id: root
    Theme { id: theme }

    implicitWidth: 448
    implicitHeight: 207

    radius: 20
    color: theme.widgetGlass
    border.color: root.isChristmasSong ? Qt.rgba(239/255, 68/255, 68/255, 0.48) : theme.borderSubtle
    border.width: 1
    clip: true

    Behavior on border.color { ColorAnimation { duration: 250 } }

    readonly property var wrapper: (root.parent && root.parent.parent && root.parent.parent.startDrag) ? root.parent.parent : null

    // Find first active MPRIS player
    readonly property var activePlayer: {
        let players = Mpris.players.values;
        if (!players || players.length === 0) return null;
        for (let i = 0; i < players.length; i++) {
            let p = players[i];
            if (p && p.playbackState === MprisPlaybackState.Playing) return p;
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
    property bool artIsFallbackIcon: false
    property string resolvedFallbackArtUrl: ""
    readonly property string rawArtUrl: {
        if (!activePlayer) return "";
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

    function checkDesktopArt() {
        artIsFallbackIcon = false;
        resolvedFallbackArtUrl = "";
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
    onRawArtUrlChanged: checkDesktopArt()
    onTrackTitleChanged: checkDesktopArt()
    Process {
        id: artCheckProc
        stdout: StdioCollector {
            onStreamFinished: {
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
    readonly property string trackArtUrl: artIsFallbackIcon ? resolvedFallbackArtUrl : rawArtUrl

    function getResolvedArtUrl(url) {
        if (!url) return "";
        if (url.startsWith("https://i.scdn.co/image/")) {
            let id = url.substring(url.lastIndexOf("/") + 1).split("?")[0];
            if (id) return "file:///home/ferram/.cache/spotify-covers/" + id + ".jpg";
        }
        return url;
    }

    // Snowfall + subtle candy-cane accent only when a Christmas song is playing
    Canvas {
        id: mediaSnowCanvas
        anchors.fill: parent
        visible: root.isChristmasSong
        z: 0
        property var flakes: []

        function initFlakes() {
            let arr = [];
            for (let i = 0; i < 28; i++) {
                arr.push({
                    x: Math.random() * Math.max(1, width),
                    y: Math.random() * Math.max(1, height),
                    r: 0.8 + Math.random() * 1.5,
                    vy: 0.24 + Math.random() * 0.36,
                    vx: (Math.random() - 0.5) * 0.18,
                    alpha: 0.16 + Math.random() * 0.26
                });
            }
            flakes = arr;
        }

        onWidthChanged: if (flakes.length === 0 && width > 0) initFlakes()
        onHeightChanged: if (flakes.length === 0 && height > 0) initFlakes()

        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            for (let i = 0; i < flakes.length; i++) {
                let f = flakes[i];
                ctx.beginPath();
                ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
                ctx.fillStyle = "rgba(235, 245, 255, " + f.alpha + ")";
                ctx.fill();
            }
        }

        Timer {
            interval: 50
            repeat: true
            running: root.isChristmasSong && mediaSnowCanvas.visible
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

    // Subtle candy-cane stripe accent at bottom when a Christmas song is playing
    Canvas {
        visible: root.isChristmasSong
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 3
        z: 2
        opacity: 0.78
        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            let stripeW = 10;
            for (let x = -height; x < width + stripeW; x += stripeW * 2) {
                ctx.beginPath();
                ctx.moveTo(x, height);
                ctx.lineTo(x + height, 0);
                ctx.lineTo(x + height + stripeW, 0);
                ctx.lineTo(x + stripeW, height);
                ctx.closePath();
                ctx.fillStyle = "#ef4444";
                ctx.fill();

                ctx.beginPath();
                ctx.moveTo(x + stripeW, height);
                ctx.lineTo(x + height + stripeW, 0);
                ctx.lineTo(x + height + stripeW * 2, 0);
                ctx.lineTo(x + stripeW * 2, height);
                ctx.closePath();
                ctx.fillStyle = "#f8fafc";
                ctx.fill();
            }
        }
    }

    Row {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 16
        z: 1

        // Album Artwork Container
        Item {
            id: artContainer
            width: parent.height
            height: parent.height
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                id: artPlaceholder
                anchors.fill: parent
                radius: 14
                color: Qt.rgba(1, 1, 1, 0.06)
                border.color: Qt.rgba(255, 255, 255, 0.10)
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "󰎆"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 32
                    color: root.isPlaying ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : theme.textDim
                }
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

                Image {
                    id: artImg
                    anchors.fill: parent
                    property bool useFallbackArt: false
                    property string trackedArtUrl: root.trackArtUrl
                    onTrackedArtUrlChanged: useFallbackArt = false
                    source: useFallbackArt ? root.trackArtUrl : root.getResolvedArtUrl(root.trackArtUrl)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true

                    onStatusChanged: {
                        if (status === Image.Error && !useFallbackArt && source.toString().indexOf(".cache/spotify-covers") !== -1) {
                            useFallbackArt = true;
                        }
                    }
                }
            }
        }

        // Track Info & Controls
        Column {
            width: parent.width - parent.height - 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            // App badge
            Row {
                spacing: 6
                Text {
                    text: "󰓇"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 13
                    color: "#1ed760"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: root.isPlaying ? "NOW PLAYING" : "MEDIA"
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 9
                    font.weight: Font.Bold
                    font.letterSpacing: 0.6
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Title
            Text {
                text: root.trackTitle
                color: theme.text
                font.family: theme.fontFamily
                font.pixelSize: 14
                font.weight: Font.Bold
                elide: Text.ElideRight
                width: parent.width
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
                Rectangle {
                    width: 30
                    height: 30
                    radius: 15
                    color: prevHov.containsMouse ? theme.surfaceActive : Qt.rgba(1, 1, 1, 0.08)
                    border.color: theme.borderSubtle
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰒮"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                        color: theme.text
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
                Rectangle {
                    width: 32
                    height: 32
                    radius: 16
                    color: root.isChristmasSong
                        ? (playHov.containsMouse ? "#dc2626" : "#ef4444")
                        : (playHov.containsMouse ? theme.blue : (theme.blueLight != "" ? theme.blueLight : theme.blue))

                    Text {
                        anchors.centerIn: parent
                        text: root.isPlaying ? "󰏤" : "󰐊"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 14
                        color: root.isChristmasSong ? "#ffffff" : "#000000"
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
                Rectangle {
                    width: 30
                    height: 30
                    radius: 15
                    color: nextHov.containsMouse ? theme.surfaceActive : Qt.rgba(1, 1, 1, 0.08)
                    border.color: theme.borderSubtle
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰒭"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                        color: theme.text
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
        }
    }
}
