import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 448
    implicitHeight: 207

    radius: widgetTheme === "retro" ? 20 : theme.radius
    color: widgetTheme === "glass" ? theme.widgetGlass : "transparent"
    border.color: widgetTheme === "glass" ? (root.isChristmasSong ? Qt.rgba(239/255, 68/255, 68/255, 0.48) : theme.borderSubtle) : (root.isChristmasSong ? Qt.rgba(239/255, 68/255, 68/255, 0.48) : "transparent")
    border.width: root.isChristmasSong ? 1 : (widgetTheme === "glass" ? 1 : 0)
    clip: true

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
        retroHeaderTop: root.isChristmasSong ? "#b91c1c" : (root.hasDynamicPalette && root.trackArtUrl !== "" ? Qt.darker(root.albumColorPrimary, 1.30) : "#3b5978")
        retroHeaderBot: root.isChristmasSong ? "#450a0a" : (root.hasDynamicPalette && root.trackArtUrl !== "" ? Qt.darker(root.albumColorPrimary, 1.80) : "#1e324a")
    }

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
    readonly property bool isStremio: {
        if (!activePlayer) return false;
        let ident = (activePlayer.identity || "").toLowerCase();
        let dEntry = (activePlayer.desktopEntry || "").toLowerCase();
        let dbName = (activePlayer.dbusName || "").toLowerCase();
        let art = rawArtUrl.toLowerCase();
        return ident.includes("stremio") || dEntry.includes("stremio") || dbName.includes("stremio") || art.includes("metahub.space");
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

    // Dynamic album-art color palette (hypr-media-palette → 3 colors)
    property color dynamicAlbumColor: "#e2e8f0"
    property color dynamicAlbumColorSecondary: "#cbd5e1"
    property color dynamicAlbumColorAccent: "#94a3b8"
    property bool hasDynamicPalette: false

    property color albumColorPrimary: {
        if (root.isChristmasSong) return "#ef4444";
        if (trackArtUrl !== "" && hasDynamicPalette) return dynamicAlbumColor;
        return (theme.blueLight != "" ? theme.blueLight : theme.blue);
    }
    property color albumColorSecondary: (trackArtUrl !== "" && hasDynamicPalette && !root.isChristmasSong) ? dynamicAlbumColorSecondary : Qt.lighter(albumColorPrimary, 1.25)
    property color albumColorAccent: (trackArtUrl !== "" && hasDynamicPalette && !root.isChristmasSong) ? dynamicAlbumColorAccent : Qt.lighter(albumColorSecondary, 1.35)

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
        anchors.fill: parent
        anchors.leftMargin: root.isRetro ? 13 : 16
        anchors.rightMargin: root.isRetro ? 13 : 16
        anchors.topMargin: root.isRetro ? 4 : 14
        anchors.bottomMargin: root.isRetro ? 11 : 14
        spacing: root.isRetro ? 8 : 10
        z: 1

        // Header strip — sits inside the Aqua band in retro
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            spacing: 6

            Text {
                text: "󰓇"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
                color: root.isRetro ? "#ffffff" : root.albumColorPrimary
                Layout.alignment: Qt.AlignVCenter
            }
            Text {
                text: root.isPlaying ? "NOW PLAYING" : "MEDIA"
                color: root.isRetro ? "#ffffff" : (root.isPlaying ? root.albumColorPrimary : theme.textDim)
                font.family: theme.fontFamily
                font.pixelSize: 9
                font.weight: Font.Bold
                font.letterSpacing: 0.6
                Layout.alignment: Qt.AlignVCenter
            }
            Item { Layout.fillWidth: true }
        }

        Row {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

        // Album Artwork Container
        Item {
            id: artContainer
            width: parent.height
            height: parent.height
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

            Item {
                id: artTile
                anchors.fill: parent
                visible: root.trackArtUrl !== "" && artImg.status === Image.Ready
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: artTile.width
                        height: artTile.height
                        radius: root.isRetro ? 8 : 14
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: theme.surface
                }

                Rectangle {
                    anchors.fill: parent
                    visible: root.isStremio
                    color: Qt.rgba(root.albumColorPrimary.r, root.albumColorPrimary.g, root.albumColorPrimary.b, 0.22)
                }

                Image {
                    id: artImg
                    anchors.fill: parent
                    anchors.margins: root.isStremio ? 8 : 0
                    property bool useFallbackArt: false
                    property string trackedArtUrl: root.trackArtUrl
                    onTrackedArtUrlChanged: useFallbackArt = false
                    source: useFallbackArt ? root.trackArtUrl : root.getResolvedArtUrl(root.trackArtUrl)
                    // Fit Stremio logos & wide thumbnails completely; crop square album covers full-bleed
                    fillMode: (root.isStremio || (implicitWidth > 0 && implicitHeight > 0 && (implicitWidth > implicitHeight * 1.22 || implicitHeight > implicitWidth * 1.45)))
                        ? Image.PreserveAspectFit
                        : Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    mipmap: true
                    smooth: true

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
            width: parent.width - parent.height - 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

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
                    accentEdge: root.albumColorPrimary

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

            // Live audio spectrum visualizer (album colorimetry) — inset CRT well in retro
            RetroWell {
                id: visualizerBox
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

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.activePlayer) root.activePlayer.togglePlaying();
                    }
                }
            }
        }
    }
}
}
