import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme"

Item {
    id: root

    property bool isLight: false
    property bool isRetro: false
    Theme {
        id: theme
        isLight: root.isLight
    }

    implicitHeight: 28
    implicitWidth: dockFrame.implicitWidth
    height: 28
    width: implicitWidth

    // Target screen passed from shell.qml
    property var targetScreen: null

    // Monitor name (e.g. "eDP-1" or "HDMI-A-1")
    property string screenName: {
        if (targetScreen && targetScreen.name) return targetScreen.name;
        return "";
    }

    // Live monitor list — when the internal panel is disabled (lid shut in
    // clamshell), the remaining monitor takes over the primary 1-5 strip.
    property var monitorList: (Hyprland.monitors && Hyprland.monitors.values) ? Hyprland.monitors.values : []
    readonly property bool builtinPanelPresent: {
        for (let i = 0; i < monitorList.length; i++) {
            let n = monitorList[i].name || "";
            if (n.indexOf("eDP") !== -1) return true;
        }
        return false;
    }

    // Determine if this screen is the primary laptop display
    property bool isPrimaryScreen: {
        if (screenName !== "") {
            return screenName.indexOf("eDP") !== -1 || !builtinPanelPresent;
        }
        return true;
    }

    // Query Hyprland monitor for this screen
    property var hyprMonitor: targetScreen ? Hyprland.monitorFor(targetScreen) : null
    property var monitorActiveWorkspace: hyprMonitor ? hyprMonitor.activeWorkspace : null
    property bool isMonitorFocused: hyprMonitor ? hyprMonitor.focused : false

    // Map of workspace client info: { [wsId]: { count, icon, appClass, title, summary } }
    property var workspaceInfo: ({})

    // Map of live workspace id -> owning monitor id, used to keep each bar
    // strictly scoped to the workspaces that physically live on its screen.
    property var wsMonitorMap: {
        let map = {};
        let list = (Hyprland.workspaces && Hyprland.workspaces.values) ? Hyprland.workspaces.values : [];
        for (let i = 0; i < list.length; i++) {
            let ws = list[i];
            if (ws && ws.id !== undefined && ws.monitor) {
                map[ws.id] = ws.monitor.id;
            }
        }
        return map;
    }

    // Whether a workspace belongs to this bar's monitor. Workspaces not yet
    // instantiated fall back to the pinned ranges (1-5 primary, 6-10 secondary).
    function belongsToThisMonitor(id) {
        if (!hyprMonitor) return true;
        if (!builtinPanelPresent) return id >= 1 && id <= 5;
        if (wsMonitorMap[id] !== undefined) return wsMonitorMap[id] === hyprMonitor.id;
        return isPrimaryScreen ? (id >= 1 && id <= 5) : (id >= 6 && id <= 10);
    }

    // Dynamic model of workspaces:
    // Workspaces 1-5 are always present on primary screen (6-10 on secondary).
    // Occupied or active workspaces appear only if they live on this monitor.
    property var workspacesModel: {
        let base = isPrimaryScreen ? [1, 2, 3, 4, 5] : [6, 7, 8, 9, 10];
        let set = new Set(base);

        // Include any workspace that has open windows/clients on this monitor
        for (let wsKey in root.workspaceInfo) {
            let id = parseInt(wsKey);
            if (!isNaN(id) && id > 0) {
                let info = root.workspaceInfo[wsKey];
                if (info && info.count > 0 && belongsToThisMonitor(id)) {
                    set.add(id);
                }
            }
        }

        // Include active workspace on this monitor if set
        if (monitorActiveWorkspace && monitorActiveWorkspace.id !== undefined && monitorActiveWorkspace.id > 0 && belongsToThisMonitor(monitorActiveWorkspace.id)) {
            set.add(monitorActiveWorkspace.id);
        }

        // Include focused workspace only when it lives on this monitor
        if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id !== undefined && Hyprland.focusedWorkspace.id > 0 && belongsToThisMonitor(Hyprland.focusedWorkspace.id)) {
            set.add(Hyprland.focusedWorkspace.id);
        }

        let list = Array.from(set);
        list.sort((a, b) => a - b);
        return list;
    }

    // Active workspace ID on this monitor
    property int activeWorkspaceId: {
        if (monitorActiveWorkspace && monitorActiveWorkspace.id !== undefined && monitorActiveWorkspace.id > 0) {
            return monitorActiveWorkspace.id;
        }
        if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id !== undefined && Hyprland.focusedWorkspace.id > 0) {
            return Hyprland.focusedWorkspace.id;
        }
        return isPrimaryScreen ? 1 : 6;
    }

    // Process to switch workspace reliably in Hyprland (supporting Lua syntax)
    Process {
        id: switchProc
    }

    function switchToWorkspace(id) {
        if (!id || id <= 0) return;
        Hyprland.dispatch("hl.dsp.focus({ workspace = " + id + " })");
        switchProc.command = ["hyprctl", "dispatch", "hl.dsp.focus({ workspace = " + id + " })"];
        switchProc.running = true;
    }

    function scrollWorkspace(delta) {
        let dir = delta > 0 ? "e-1" : "e+1";
        Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + dir + "\" })");
        switchProc.command = ["hyprctl", "dispatch", "hl.dsp.focus({ workspace = \"" + dir + "\" })"];
        switchProc.running = true;
    }

    // Official Spotify SVG
    property string spotifySvgUri: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'><g transform='translate(12, 12) scale(0.78) translate(-12, -12)'><path fill-rule='evenodd' clip-rule='evenodd' d='M12 0C5.373 0 0 5.373 0 12s5.373 12 12 12 12-5.373 12-12S18.627 0 12 0zm5.521 17.34c-.24.359-.66.48-1.021.24-2.82-1.74-6.36-2.101-10.561-1.141-.418.122-.779-.179-.899-.539-.12-.421.18-.78.54-.9 4.56-1.021 8.52-.6 11.64 1.32.42.18.479.659.301 1.02zm1.44-3.3c-.301.42-.841.6-1.262.3-3.239-1.98-8.159-2.58-11.939-1.38-.479.12-1.02-.12-1.14-.6-.12-.48.12-1.021.6-1.141C9.6 9.9 15 10.561 18.72 12.84c.361.181.54.78.241 1.2zm.12-3.36C15.24 8.4 8.82 8.16 5.16 9.301c-.6.179-1.2-.181-1.38-.721-.18-.601.18-1.2.72-1.381 4.26-1.26 11.28-1.02 15.721 1.621.539.3.719 1.02.419 1.56-.299.421-1.02.599-1.559.3z' fill='%231ed760'/></g></svg>"

    // Official GitHub Octocat SVG (Pure White vector, transparent background)
    property string githubSvgUri: "file:///home/ferram/.local/share/icons/github.svg"

    // Official Git SVG
    property string gitSvgUri: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='%23F05032'><path d='M13.09 23.549a1.54 1.54 0 0 1-2.18 0L.451 13.089a1.54 1.54 0 0 1 0-2.179l7.191-7.19 2.733 2.733a1.85 1.85 0 0 0 .964 2.326v6.66a1.849 1.849 0 1 0 1.54 0V8.957l2.508 2.508a1.85 1.85 0 1 0 1.09-1.09l-2.634-2.634a1.85 1.85 0 0 0-2.378-2.377L8.73 2.63 10.91.451a1.54 1.54 0 0 1 2.179 0l10.459 10.46a1.54 1.54 0 0 1 0 2.179z'/></svg>"

    // Official Node.js SVG
    property string nodeSvgUri: "file:///home/ferram/.local/share/icons/node.svg"

    // Official Swagger API SVG
    property string swaggerSvgUri: "file:///home/ferram/.local/share/icons/swagger.svg"

    // Official Colgate-Palmolive 8-bit SVG
    property string cpSvgUri: "file:///home/ferram/.local/share/icons/cp.svg"

    // Official Troyanos UAQ SVG
    property string troyanosSvgUri: "file:///home/ferram/.local/share/icons/troyanos.svg"

    // Spider-Man logo (shown when a window/tab title mentions him)
    property string spiderUri: "file:///home/ferram/.local/share/icons/spiderman.png"
    property var spiderKeywords: ["spider-man", "spiderman", "spider man", "spider.man", "spider_man", "hombre araña", "hombre arana", "peter parker", "miles morales", "spider-verse", "spiderverse"]

    // Miles Morales logo for Spider-Verse film content specifically (checked before generic Spider-Man)
    property string milesLogoUri: "file://" + Quickshell.shellPath("assets/miles-spider-logo.png")
    property var spiderVerseKeywords: ["spider-verse", "spiderverse", "spider verse", "into the spider", "across the spider", "beyond the spider", "miles morales", "gwen stacy", "spider-gwen", "spider gwen", "spider-punk", "spider punk", "hobie brown", "pavitr", "spider-ham", "spider-noir", "spider noir", "peni parker", "miguel o'hara", "miguel ohara", "spider-society", "spider society"]

    // Doctor Doom logo (shown when a window/tab title mentions Doom/Doomsday)
    property string doomUri: "file:///home/ferram/.local/share/icons/doom.png"
    property var doomKeywords: ["doomsday", "doctor doom", "dr doom", "dr. doom", "victor von doom", "von doom", "avengers: doomsday", "avengers doomsday", "doom slayer", "doomguy", "fantastic four: first steps"]

    // Franchise/hero emblems — same content-brand priority as F1/NBA/Spider/Doom
    property var heroRules: [
        { keywords: ["iron man", "ironman", "iron-man", "tony stark", "arc reactor", "stark industries"], icon: "file:///home/ferram/.local/share/icons/ironman.png" },
        { keywords: ["thor ragnarok", "ragnarok", "love and thunder", "mjolnir", "mjölnir", "asgard", "god of thunder"], pattern: /\bthor\b/i, icon: "file:///home/ferram/.local/share/icons/thor.png" },
        { keywords: ["venom", "eddie brock", "symbiote", "let there be carnage", "the last dance"], icon: "file:///home/ferram/.local/share/icons/venom.png" },
        { keywords: ["deadpool", "wade wilson", "merc with a mouth", "deadpool & wolverine", "deadpool and wolverine"], icon: "file:///home/ferram/.local/share/icons/deadpool.png" },
        { keywords: ["black panther", "black-panther", "blackpanther", "wakanda", "t'challa", "tchalla", "shuri"], icon: "file:///home/ferram/.local/share/icons/blackpanther.png" },
        { keywords: ["god of mischief", "time variance authority", "loki season", "loki ep"], pattern: /\bloki\b/i, icon: "file:///home/ferram/.local/share/icons/loki.png" },
        { keywords: ["daredevil", "dare devil", "daredevil: born again", "matt murdock", "hell's kitchen"], icon: "file:///home/ferram/.local/share/icons/daredevil.png" },
        { keywords: ["star wars", "starwars", "star-wars", "mandalorian", "grogu", "skywalker", "darth vader", "obi-wan", "kenobi", "ahsoka", "death star", "millennium falcon", "lightsaber", "clone wars", "boba fett"], pattern: /\b(?:sith|vader|jedi|yoda|andor)\b/i, icon: "file:///home/ferram/.local/share/icons/starwars.png" },
        { keywords: ["porsche", "911 gt3", "taycan", "gt3 rs", "cayman", "boxster", "panamera", "macan"], icon: "file:///home/ferram/.local/share/icons/porsche.png" },
        { keywords: ["thanos", "infinity war", "infinity gauntlet", "endgame", "infinity stones", "the snap", "el guantelete"], icon: "file:///home/ferram/.local/share/icons/gauntlet.png" },
        { keywords: ["avengers", "the avengers", "avengers assemble", "earth's mightiest"], icon: "file:///home/ferram/.local/share/icons/avengers.png" }
    ]

    // Official Kitty Terminal SVG
    property string kittySvgUri: "file:///home/ferram/.local/share/icons/kitty.svg"

    // Official Visual Studio Code SVG
    property string vscodeSvgUri: "file:///home/ferram/.local/share/icons/vscode.svg"

    // Google SVG (retro glossy tile in iOS 6 mode, same art as AppLauncher web search)
    property string googleSvgUri: root.isRetro
        ? Quickshell.shellPath("icons/google-retro.svg")
        : "file:///home/ferram/.local/share/icons/google.svg"

    // Chromium SVG (retro mode shows the Google logo instead)
    property string chromiumSvgUri: root.isRetro
        ? root.googleSvgUri
        : "file:///home/ferram/.local/share/icons/chromium.svg"

    // Google Cloud (console, qwiklabs labs, skills boost)
    property string gcpUri: "file:///home/ferram/.local/share/icons/google-cloud.png"

    // AWS + Azure (consoles, academies, learn portals)
    property string awsUri: "file:///home/ferram/.local/share/icons/aws.svg"
    property string azureUri: "file:///home/ferram/.local/share/icons/azure.png"

    // Official Formula 1 and NBA icons
    property string f1SvgUri: root.isRetro
        ? Quickshell.shellPath(root.isLight ? "icons/f1-retro.svg" : "icons/f1-retro-white.svg")
        : "file:///home/ferram/.local/share/icons/f1.png"
    property string nbaSvgUri: root.isRetro
        ? Quickshell.shellPath("icons/nba-retro.svg")
        : "file:///home/ferram/.local/share/icons/nba.svg"
    property string instagramSvgUri: root.isRetro
        ? Quickshell.shellPath("icons/instagram-retro.png")
        : "file:///home/ferram/.local/share/icons/instagram.svg"

    // Official Muse AI (Meta) Avatar PNG, Meta AI Ring SVG and NASA Meatball PNG
    property string museSvgUri: "file:///home/ferram/.local/share/icons/muse.png"
    property string metaAiSvgUri: "file:///home/ferram/.local/share/icons/meta-ai.svg"
    property string nasaSvgUri: "file:///home/ferram/.local/share/icons/nasa.png"

    // Rules to dynamically detect active browser tabs by window title
    property var webTabRules: [
        // GitHub takes highest priority (outweighs Colgate, Troyanos, NASA, etc.)
        { keywords: ["github", "dferram (fernando", "your repositories", "new repository", "· pull request #", "· issue #", "· discussion #", "dferram/", "colgate-palmolive-interns/", "unaq-hackathon/"], pattern: /^comparing\s+.+\.\.\..+\s+·\s+/, icon: root.githubSvgUri },
        { keywords: ["formula 1", "formula1", "formula one", "f1 tv", "f1tv", "grand prix", "fia f1", "motorsport", "red bull racing", "ferrari f1", "mercedes f1", "checo perez", "verstappen", "hamilton", "f1 -", "f1 |", " f1 "], icon: root.f1SvgUri },
        { keywords: ["nba", "basketball", "nba league pass", "nba.com", "national basketball association", "nba playoffs", "nba finals", "nba highlights", "lakers", "warriors", "celtics", "bulls", "dallas mavericks", "heat", "bucks"], icon: root.nbaSvgUri },
        { keywords: root.spiderVerseKeywords, icon: root.milesLogoUri },
        { keywords: root.spiderKeywords, icon: root.spiderUri },
        { keywords: root.doomKeywords, pattern: /\bdoom\b/i, icon: root.doomUri },
        { keywords: ["iron man", "ironman", "iron-man", "tony stark", "arc reactor"], icon: "file:///home/ferram/.local/share/icons/ironman.png" },
        { keywords: ["thor ragnarok", "ragnarok", "love and thunder", "mjolnir", "mjölnir", "asgard"], pattern: /\bthor\b/i, icon: "file:///home/ferram/.local/share/icons/thor.png" },
        { keywords: ["venom", "eddie brock", "symbiote"], icon: "file:///home/ferram/.local/share/icons/venom.png" },
        { keywords: ["deadpool", "wade wilson"], icon: "file:///home/ferram/.local/share/icons/deadpool.png" },
        { keywords: ["black panther", "blackpanther", "wakanda", "t'challa", "tchalla"], icon: "file:///home/ferram/.local/share/icons/blackpanther.png" },
        { keywords: ["god of mischief", "loki season"], pattern: /\bloki\b/i, icon: "file:///home/ferram/.local/share/icons/loki.png" },
        { keywords: ["daredevil", "dare devil", "matt murdock"], icon: "file:///home/ferram/.local/share/icons/daredevil.png" },
        { keywords: ["star wars", "starwars", "mandalorian", "skywalker", "darth vader", "obi-wan", "ahsoka", "death star", "lightsaber", "boba fett"], pattern: /\b(?:sith|vader|jedi|yoda)\b/i, icon: "file:///home/ferram/.local/share/icons/starwars.png" },
        { keywords: ["porsche", "taycan", "gt3 rs", "911 gt3", "panamera", "cayman", "boxster", "macan"], icon: "file:///home/ferram/.local/share/icons/porsche.png" },
        { keywords: ["thanos", "infinity war", "infinity gauntlet", "endgame", "infinity stones", "the snap", "el guantelete"], icon: "file:///home/ferram/.local/share/icons/gauntlet.png" },
        { keywords: ["avengers", "the avengers"], icon: "file:///home/ferram/.local/share/icons/avengers.png" },
        { keywords: ["spaceappschallenge", "space apps challenge", "heimdall.earth", "heimdall"], pattern: /(?:^|[^a-z0-9])nasa(?:$|[^a-z0-9])/, icon: root.nasaSvgUri },
        { keywords: ["colgate", "colpal"], icon: root.cpSvgUri },
        { keywords: ["troyanos", "uaq"], icon: root.troyanosSvgUri },
        { keywords: ["swagger", "swagger-ui", "api-docs", "/docs", "openapi"], icon: root.swaggerSvgUri },
        { keywords: ["youtube", "youtu.be", "music.youtube"], icon: root.isRetro ? Quickshell.shellPath("icons/youtube-retro.svg") : Quickshell.shellPath("icons/youtube-glass.svg") },
        { keywords: ["whatsapp", "web.whatsapp"], icon: "file:///home/ferram/.local/share/icons/whatsapp.svg" },
        { keywords: ["instagram"], icon: root.instagramSvgUri },
        { keywords: ["chatgpt", "openai"], icon: "file:///home/ferram/.local/share/icons/chatgpt.svg" },
        { keywords: ["codex", "codex.openai"], icon: "file:///home/ferram/.local/share/icons/chatgpt.svg" },
        { keywords: ["claude", "anthropic"], icon: "file:///home/ferram/.local/share/icons/claude.svg" },
        { keywords: ["gemini", "bard.google"], icon: "file:///home/ferram/.local/share/icons/gemini.svg" },
        { keywords: ["muse.ai", "agent.meta.ai"], pattern: /(?:^|[^a-z0-9])muse(?:$|[^a-z0-9])/, icon: root.museSvgUri },
        { keywords: ["meta ai", "meta.ai"], icon: root.metaAiSvgUri },
        { keywords: ["spotify"], icon: root.spotifySvgUri },
        { keywords: ["pgadmin", "postgresql", "postgres", "psql", "5050", "localhost:5050", "localhost:5432", "5432", "dbeaver", "datagrip", "postico", "tableplus"], icon: "file:///home/ferram/.local/share/icons/postgresql.svg" },
        { keywords: ["docker", "lazydocker", "portainer", "hub.docker"], icon: "file:///home/ferram/.local/share/icons/docker.svg" },
        { keywords: ["linkedin", "linked in"], icon: "file:///home/ferram/.local/share/icons/linkedin.svg" },
        { keywords: ["leetcode"], icon: "file:///home/ferram/.local/share/icons/leetcode.svg" },
        { keywords: ["stack overflow", "stackoverflow"], icon: "file:///home/ferram/.local/share/icons/stackoverflow.svg" },
        { keywords: ["reddit"], icon: "file:///home/ferram/.local/share/icons/reddit.svg" },
        { keywords: ["twitter", "x.com", " x - "], icon: "file:///home/ferram/.local/share/icons/x.svg" },
        { keywords: ["twitch"], icon: "file:///home/ferram/.local/share/icons/twitch.svg" },
        { keywords: ["netflix"], icon: "file:///home/ferram/.local/share/icons/netflix.svg" },
        { keywords: ["hbo max", "hbomax", "max.com"], icon: "file:///home/ferram/.local/share/icons/hbo.svg" },
        { keywords: ["disney+", "disneyplus", "disney plus", "disney video"], icon: "file:///home/ferram/.local/share/icons/disney.svg" },
        { keywords: ["prime video", "amazon prime", "primevideo"], icon: "file:///home/ferram/.local/share/icons/prime.svg" },
        { keywords: ["notion"], icon: "file:///home/ferram/.local/share/icons/notion.svg" },
        { keywords: ["discord"], icon: "file:///home/ferram/.local/share/icons/discord.svg" },
        { keywords: ["telegram", "web.telegram"], icon: "file:///home/ferram/.local/share/icons/telegram.svg" },
        { keywords: ["soundcloud"], icon: "file:///home/ferram/.local/share/icons/soundcloud.svg" },
        { keywords: ["google cloud", "cloud.google", "console.cloud", "gcp", "qwiklabs", "cloud shell", "cloudshell", "cloud skills boost", "cloudskillsboost", "vertex ai", "bigquery"], icon: root.gcpUri },
        { keywords: ["amazon web services", "aws.amazon", "console.aws", "aws academy", "awsacademy", "aws console", "aws summit", "aws training", "skillbuilder", "aws certification", "aws cloud"], pattern: /\baws\b/i, icon: root.awsUri },
        { keywords: ["azure", "microsoft azure", "portal.azure", "azure.microsoft", "azure devops", "dev.azure", "az-900", "dp-203", "data factory", "synapse"], icon: root.azureUri },
        { keywords: ["gmail", "mail.google"], icon: "file:///home/ferram/.local/share/icons/gmail.svg" },
        { keywords: ["classroom", "google classroom"], icon: "file:///home/ferram/.local/share/icons/classroom.svg" },
        { keywords: ["google docs", "docs.google", "documentos de google", "documento de google"], icon: "file:///home/ferram/.local/share/icons/docs.svg" },
        { keywords: ["google sheets", "sheets.google", "hojas de cálculo de google", "hoja de cálculo de google", "hojas de calculo"], icon: "file:///home/ferram/.local/share/icons/sheets.svg" },
        { keywords: ["google slides", "slides.google", "presentaciones de google", "presentación de google", "presentacion de google"], icon: "file:///home/ferram/.local/share/icons/slides.svg" },
        { keywords: ["google drive", "drive.google", "mi unidad", "my drive"], icon: "file:///home/ferram/.local/share/icons/drive.svg" },
        { keywords: ["google meet", "meet.google", "meet - "], icon: "file:///home/ferram/.local/share/icons/meet.svg" },
        { keywords: ["google calendar", "calendar.google", "calendario de google"], icon: "file:///home/ferram/.local/share/icons/calendar.svg" },
        { keywords: ["google forms", "forms.google", "formularios de google", "formulario de google"], icon: "file:///home/ferram/.local/share/icons/forms.svg" },
        { keywords: ["google keep", "keep.google"], icon: "file:///home/ferram/.local/share/icons/keep.svg" },
        { keywords: ["google search", "búsqueda de google", "busqueda de google", "google"], icon: root.googleSvgUri },
        { keywords: ["chrome://", "about:blank", "new tab - chromium", "nueva pestaña"], icon: root.chromiumSvgUri }
    ]

    function resolveSpiderIcon(titleLower) {
        if (!titleLower) return "";
        for (let i = 0; i < root.spiderVerseKeywords.length; i++) {
            if (titleLower.indexOf(root.spiderVerseKeywords[i]) !== -1) return root.milesLogoUri;
        }
        for (let i = 0; i < root.spiderKeywords.length; i++) {
            if (titleLower.indexOf(root.spiderKeywords[i]) !== -1) return root.spiderUri;
        }
        return "";
    }

    function isGitHubHost(host) {
        if (!host) return false;
        return host === "github.com" || host.endsWith(".github.com");
    }

    function isGitHubTitle(titleLower) {
        if (!titleLower) return false;
        return titleLower.indexOf("github") !== -1 ||
               titleLower.indexOf("dferram (fernando") !== -1 ||
               titleLower.indexOf("your repositories") !== -1 ||
               titleLower.indexOf("new repository") !== -1 ||
               titleLower.indexOf("· pull request #") !== -1 ||
               titleLower.indexOf("· issue #") !== -1 ||
               titleLower.indexOf("· discussion #") !== -1 ||
               titleLower.indexOf("dferram/") !== -1 ||
               titleLower.indexOf("colgate-palmolive-interns/") !== -1 ||
               titleLower.indexOf("unaq-hackathon/") !== -1 ||
               /^comparing\s+.+\.\.\..+\s+·\s+/.test(titleLower);
    }

    function isMuseTitle(titleLower) {
        if (!titleLower) return false;
        return /(?:^|[^a-z0-9])muse(?:$|[^a-z0-9])/.test(titleLower);
    }

    function isNasaTitle(titleLower) {
        if (!titleLower) return false;
        return /(?:^|[^a-z0-9])nasa(?:$|[^a-z0-9])/.test(titleLower) ||
               titleLower.indexOf("spaceappschallenge") !== -1 ||
               titleLower.indexOf("space apps challenge") !== -1;
    }

    function resolveBrowserUrlIcon(url, host) {
        if (!url && !host) return "";
        let h = (host || "").toLowerCase();
        let u = (url || "").toLowerCase();
        if (root.isGitHubHost(h)) return root.githubSvgUri;
        if (h === "muse.ai" || h.endsWith(".muse.ai") || h === "agent.meta.ai" ||
            u.indexOf("ai.meta.com/muse") !== -1 ||
            u.indexOf("chrome-extension://jnakhhjmpmoohbjgfccbccfoifnmbdjd") !== -1) {
            return root.museSvgUri;
        }
        if (h === "meta.ai" || h.endsWith(".meta.ai")) {
            return root.metaAiSvgUri;
        }
        if (h === "nasa.gov" || h.endsWith(".nasa.gov") ||
            h === "spaceappschallenge.org" || h.endsWith(".spaceappschallenge.org") ||
            h === "heimdall.earth" || h.endsWith(".heimdall.earth")) {
            return root.nasaSvgUri;
        }
        if (h === "stackoverflow.com" || h.endsWith(".stackoverflow.com")) {
            return "file:///home/ferram/.local/share/icons/stackoverflow.svg";
        }
        if (h === "cloud.google.com" || h.endsWith(".cloud.google.com") ||
            h === "qwiklabs.com" || h.endsWith(".qwiklabs.com") ||
            h === "cloudskillsboost.google.com" || h.endsWith(".cloudskillsboost.google.com")) {
            return root.gcpUri;
        }
        if (h === "aws.amazon.com" || h.endsWith(".aws.amazon.com") ||
            h === "amazonwebservices.com" || h.endsWith(".amazonwebservices.com") ||
            h === "skillbuilder.aws" || h.endsWith(".skillbuilder.aws") ||
            h === "awsacademy.com" || h.endsWith(".awsacademy.com")) {
            return root.awsUri;
        }
        if (h === "azure.com" || h.endsWith(".azure.com") ||
            h === "azure.microsoft.com" || h.endsWith(".azure.microsoft.com")) {
            return root.azureUri;
        }
        return "";
    }

    function resolveWebTabIcon(titleLower) {
        if (!titleLower) return "";
        for (let i = 0; i < root.webTabRules.length; i++) {
            let rule = root.webTabRules[i];
            if (rule.pattern && rule.pattern.test(titleLower)) {
                return rule.icon;
            }
            if (rule.keywords) {
                for (let k = 0; k < rule.keywords.length; k++) {
                    if (titleLower.indexOf(rule.keywords[k]) !== -1) {
                        return rule.icon;
                    }
                }
            }
        }
        return "";
    }

    function resolveClientInfo(client) {
        if (!client) return { icon: "", isTerminal: false, isAi: false };
        let cls = client.class || client.initialClass || "";
        if (!cls) return { icon: "", isTerminal: false, isAi: false };

        let lower = cls.toLowerCase();
        let title = client.title || "";
        let titleLower = title.toLowerCase();
        let proc = (client.processName || "").toLowerCase();

        let isTerm = (lower.indexOf("kitty") !== -1 || lower.indexOf("terminal") !== -1 || 
                      lower.indexOf("alacritty") !== -1 || lower.indexOf("foot") !== -1 || 
                      lower.indexOf("wezterm") !== -1 || lower.indexOf("xterm") !== -1);

        // --- 1. Terminal windows: Smart AI & CLI tool detection ---
        if (isTerm) {
            // A. AI Tools in Terminal
            // Devin uses task titles, so prefer the detected CLI process.
            if (proc === "devin" || proc === "devin-cli" ||
                (!proc && /^devin(?:\s|$)/.test(titleLower))) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/devin-desktop.png",
                    isTerminal: true,
                    isAi: true
                };
            }
            // OpenAI Codex CLI -> ChatGPT logo (must be checked before agy: it was being swallowed by it)
            if (proc.indexOf("codex") !== -1 || /(^|[\s\-_/])codex($|[\s\-_/])/.test(titleLower)) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/chatgpt.svg",
                    isTerminal: true,
                    isAi: true
                };
            }
            // Antigravity CLI (agy / antigravity)
            if (proc.indexOf("agy") !== -1 || proc.indexOf("antigravity") !== -1 ||
                titleLower === "agy" || titleLower.startsWith("agy ") || titleLower.indexOf(" agy") !== -1 || titleLower.indexOf("antigravity") !== -1) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/antigravity.png",
                    isTerminal: true,
                    isAi: true
                };
            }
            // Google Gemini CLI
            if (proc.indexOf("gemini") !== -1 || proc.indexOf("bard") !== -1 ||
                titleLower.indexOf("gemini") !== -1 || titleLower.indexOf("bard") !== -1) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/gemini.svg",
                    isTerminal: true,
                    isAi: true
                };
            }
            // Anthropic Claude / Claude Code
            if (proc.indexOf("claude") !== -1 || proc.indexOf("anthropic") !== -1 ||
                titleLower.indexOf("claude") !== -1 || titleLower.indexOf("anthropic") !== -1) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/claude.svg",
                    isTerminal: true,
                    isAi: true
                };
            }
            // ChatGPT / sgpt / OpenAI
            if (proc.indexOf("chatgpt") !== -1 || proc.indexOf("sgpt") !== -1 ||
                titleLower.indexOf("chatgpt") !== -1 || titleLower.indexOf("openai") !== -1 || 
                titleLower.indexOf("sgpt") !== -1 || titleLower === "gpt" || titleLower.startsWith("gpt ")) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/chatgpt.svg",
                    isTerminal: true,
                    isAi: true
                };
            }
            // OpenAI Codex CLI
            if (proc.indexOf("openai-codex") !== -1 || titleLower.indexOf("openai-codex") !== -1) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/chatgpt.svg",
                    isTerminal: true,
                    isAi: true
                };
            }
            // Ollama
            if (proc.indexOf("ollama") !== -1 || titleLower.indexOf("ollama") !== -1) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/ollama.svg",
                    isTerminal: true,
                    isAi: true
                };
            }
            // GitHub Copilot CLI
            if (proc.indexOf("copilot") !== -1 || titleLower.indexOf("copilot") !== -1 || titleLower.indexOf("gh copilot") !== -1) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/copilot.svg",
                    isTerminal: true,
                    isAi: true
                };
            }
            // DeepSeek CLI
            if (proc.indexOf("deepseek") !== -1 || titleLower.indexOf("deepseek") !== -1) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/deepseek.svg",
                    isTerminal: true,
                    isAi: true
                };
            }
            // OpenCode CLI
            if (proc.indexOf("opencode") !== -1 || titleLower.indexOf("opencode") !== -1) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/opencode.png",
                    isTerminal: true,
                    isAi: true
                };
            }
            // Agent Deck — AI agent session manager (runs as `node deck.js`,
            // so it must be checked before the generic Node.js rule below)
            if (proc === "deck" || proc.indexOf("agent-deck") !== -1 ||
                titleLower.indexOf("/deck") !== -1 || titleLower.indexOf("deck.js") !== -1 ||
                titleLower.indexOf("agent messaging") !== -1 ||
                /(?:^|[\s])deck(?:\s|$)/.test(titleLower)) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/deck.png",
                    isTerminal: true,
                    isAi: true
                };
            }
            // Aider / Open-Interpreter / LLM CLI
            if (proc.indexOf("aider") !== -1 || proc.indexOf("interpreter") !== -1 || proc.indexOf("llm") !== -1 ||
                titleLower.indexOf("aider") !== -1 || titleLower.indexOf("interpreter") !== -1 || 
                titleLower.indexOf("llm") !== -1 || titleLower.indexOf("fabric") !== -1 || titleLower.indexOf("mods") !== -1) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/gemini.svg",
                    isTerminal: true,
                    isAi: true
                };
            }

            // B. Other CLI developer tools in Terminal
            // GitHub CLI in Terminal (takes priority over Colgate / Troyanos / Git)
            if (proc === "gh" || proc.startsWith("gh ") || titleLower.startsWith("gh ")) {
                return {
                    icon: root.githubSvgUri,
                    isTerminal: true,
                    isAi: false
                };
            }
            // Colgate-Palmolive context / repo in Terminal
            if (proc.indexOf("colgate") !== -1 || proc.indexOf("colpal") !== -1 ||
                titleLower.indexOf("colgate") !== -1 || titleLower.indexOf("colpal") !== -1 ||
                !!client.isColgate) {
                return {
                    icon: root.cpSvgUri,
                    isTerminal: true,
                    isAi: false
                };
            }
            // Troyanos UAQ context / repo in Terminal
            if (proc.indexOf("troyanos") !== -1 || proc.indexOf("uaq") !== -1 ||
                titleLower.indexOf("troyanos") !== -1 || titleLower.indexOf("uaq") !== -1) {
                return {
                    icon: root.troyanosSvgUri,
                    isTerminal: true,
                    isAi: false
                };
            }
            // Docker & Container tools
            if (proc.indexOf("docker") !== -1 || proc.indexOf("lazydocker") !== -1 || proc.indexOf("podman") !== -1 ||
                titleLower.indexOf("docker") !== -1 || titleLower.indexOf("lazydocker") !== -1 || 
                titleLower.indexOf("podman") !== -1 || titleLower.indexOf("container") !== -1) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/docker.svg",
                    isTerminal: true,
                    isAi: false
                };
            }
            // Lazygit / Git
            if (proc.indexOf("lazygit") !== -1 || proc.indexOf("git") !== -1 ||
                titleLower.indexOf("lazygit") !== -1 || titleLower.startsWith("git ") || titleLower.indexOf(" git") !== -1 ||
                !!client.isGitRepo) {
                return {
                    icon: root.gitSvgUri,
                    isTerminal: true,
                    isAi: false
                };
            }
            // Node.js server / dev process
            if (proc.indexOf("node") !== -1 || proc.indexOf("nodemon") !== -1 || proc.indexOf("npm") !== -1 ||
                proc.indexOf("npx") !== -1 || proc.indexOf("vite") !== -1 || proc.indexOf("next") !== -1 ||
                proc.indexOf("pnpm") !== -1 || proc.indexOf("bun") !== -1 ||
                titleLower.indexOf("node ") !== -1 || titleLower.startsWith("node ") ||
                titleLower.indexOf("npm ") !== -1 || titleLower.startsWith("npm ") ||
                titleLower.indexOf("nodemon") !== -1 || titleLower.indexOf("vite") !== -1) {
                return {
                    icon: root.nodeSvgUri,
                    isTerminal: true,
                    isAi: false
                };
            }
            // Neovim / Vim
            if (proc.indexOf("nvim") !== -1 || proc.indexOf("neovim") !== -1 || proc.indexOf("vim") !== -1 ||
                titleLower.indexOf("nvim") !== -1 || titleLower.indexOf("neovim") !== -1 || titleLower.indexOf("vim") !== -1) {
                let nvimIcon = Quickshell.iconPath("nvim", true) || Quickshell.iconPath("neovim", true) || Quickshell.iconPath("code", true);
                return {
                    icon: nvimIcon,
                    isTerminal: true,
                    isAi: false
                };
            }
            // System Monitors (btop, htop, nvtop)
            if (proc.indexOf("btop") !== -1 || proc.indexOf("htop") !== -1 || proc.indexOf("nvtop") !== -1 ||
                titleLower.indexOf("btop") !== -1 || titleLower.indexOf("htop") !== -1 || titleLower.indexOf("nvtop") !== -1) {
                let btopIcon = Quickshell.iconPath("btop", true) || Quickshell.iconPath("utilities-system-monitor", true);
                return {
                    icon: btopIcon,
                    isTerminal: true,
                    isAi: false
                };
            }
            // Audio visualizer: cava
            if (proc.indexOf("cava") !== -1 || titleLower.indexOf("cava") !== -1) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/soundcloud.svg",
                    isTerminal: true,
                    isAi: false
                };
            }
            // PostgreSQL CLI: psql
            if (proc.indexOf("psql") !== -1 || proc.indexOf("postgres") !== -1 ||
                titleLower.indexOf("psql") !== -1 || titleLower.indexOf("postgres") !== -1) {
                return {
                    icon: "file:///home/ferram/.local/share/icons/postgresql.svg",
                    isTerminal: true,
                    isAi: false
                };
            }

            // Standard terminal (bash, zsh, kitty, etc.): show clean Kitty icon without sub-badge
            return {
                icon: root.kittySvgUri,
                isTerminal: false,
                isAi: false
            };
        }

        // --- 2. GUI Applications ---
        let browserUrl = (client.browserUrl || "").toLowerCase();
        let browserHost = (client.browserHost || "").toLowerCase();
        let isBrowser = (lower.indexOf("chromium") !== -1 || lower.indexOf("chrome") !== -1 || lower.indexOf("brave") !== -1);

        // GitHub takes highest priority for browser windows and GitHub apps
        // (outweighs Colgate, Troyanos, NASA, Git, etc. on any GitHub page).
        if (lower.indexOf("github") !== -1 || root.isGitHubHost(browserHost) ||
            (isBrowser && root.isGitHubTitle(titleLower))) {
            return { icon: root.githubSvgUri, isTerminal: false, isAi: false };
        }

        // Browser URL host detection (e.g., muse.ai tabs with custom titles like "Chat — Viernes", *.nasa.gov)
        if (isBrowser) {
            let urlIcon = root.resolveBrowserUrlIcon(browserUrl, browserHost);
            if (urlIcon) return { icon: urlIcon, isTerminal: false, isAi: false };
        }

        // Formula 1 content (Stremio, Browser, MPV, VLC, etc.)
        if (titleLower.indexOf("formula 1") !== -1 || titleLower.indexOf("formula1") !== -1 ||
            titleLower.indexOf("formula one") !== -1 || titleLower.indexOf("f1 tv") !== -1 ||
            titleLower.indexOf("f1tv") !== -1 || titleLower.indexOf("grand prix") !== -1 ||
            /(?:^|[\s\-_/|(\[])f1(?:$|[\s\-_/|)\].:])/i.test(titleLower) ||
            lower.indexOf("f1") !== -1) {
            return { icon: root.f1SvgUri, isTerminal: false, isAi: false };
        }

        // NBA content (Stremio, Browser, MPV, VLC, etc.)
        if (titleLower.indexOf("nba") !== -1 || titleLower.indexOf("basketball") !== -1 ||
            titleLower.indexOf("nba league pass") !== -1 || titleLower.indexOf("nba.com") !== -1 ||
            /(?:^|[\s\-_/|(\[])nba(?:$|[\s\-_/|)\].:])/i.test(titleLower) ||
            lower.indexOf("nba") !== -1) {
            return { icon: root.nbaSvgUri, isTerminal: false, isAi: false };
        }

        // Spider-Man content (Stremio, streaming PWAs, browser tabs...) takes priority
        let spiderIcon = root.resolveSpiderIcon(titleLower);
        if (spiderIcon) return { icon: spiderIcon, isTerminal: false, isAi: false };

        // Doctor Doom / Doomsday content (same content-brand priority)
        for (let i = 0; i < root.doomKeywords.length; i++) {
            if (titleLower.indexOf(root.doomKeywords[i]) !== -1) {
                return { icon: root.doomUri, isTerminal: false, isAi: false };
            }
        }
        if (/\bdoom\b/i.test(titleLower)) {
            return { icon: root.doomUri, isTerminal: false, isAi: false };
        }

        // Hero/franchise emblems (Iron Man, Thor, Porsche, Avengers, Star Wars, Venom, Deadpool, Black Panther, Loki, Daredevil)
        for (let i = 0; i < root.heroRules.length; i++) {
            let r = root.heroRules[i];
            if (r.pattern && r.pattern.test(titleLower)) {
                return { icon: r.icon, isTerminal: false, isAi: false };
            }
            if (r.keywords) {
                for (let k = 0; k < r.keywords.length; k++) {
                    if (titleLower.indexOf(r.keywords[k]) !== -1) {
                        return { icon: r.icon, isTerminal: false, isAi: false };
                    }
                }
            }
        }
        // Antigravity IDE (GUI)
        if (lower.indexOf("antigravity") !== -1) {
            let agIcon = "file:///home/ferram/.local/share/icons/antigravity.png";
            return { icon: agIcon, isTerminal: false, isAi: true };
        }

        // Visual Studio Code / Code - OSS (GUI)
        if (lower === "code" || lower === "code-oss" || lower === "code-insiders" ||
            lower === "codium" || lower === "vscodium" ||
            lower.indexOf("vscode") !== -1 || lower.indexOf("code-oss") !== -1 ||
            lower.indexOf("visual-studio-code") !== -1) {
            return { icon: root.vscodeSvgUri, isTerminal: false, isAi: false };
        }

        // OpenAI Codex
        if (lower.indexOf("openai-codex") !== -1 || titleLower.indexOf("openai-codex") !== -1) {
            return { icon: "file:///home/ferram/.local/share/icons/chatgpt.svg", isTerminal: false, isAi: true };
        }

        // Docker Desktop / GUI
        if (lower.indexOf("docker") !== -1 || lower.indexOf("lazydocker") !== -1 || lower.indexOf("podman") !== -1 ||
            titleLower.indexOf("docker") !== -1 || titleLower.indexOf("lazydocker") !== -1 || titleLower.indexOf("podman") !== -1 ||
            titleLower.indexOf("container") !== -1) {
            return { icon: "file:///home/ferram/.local/share/icons/docker.svg", isTerminal: false, isAi: false };
        }

        // PostgreSQL & pgAdmin
        if (lower.indexOf("pgadmin") !== -1 || lower.indexOf("postgres") !== -1 || lower.indexOf("psql") !== -1 ||
            lower.indexOf("dbeaver") !== -1 || lower.indexOf("datagrip") !== -1 ||
            titleLower.indexOf("pgadmin") !== -1 || titleLower.indexOf("postgres") !== -1 || titleLower.indexOf("psql") !== -1) {
            return { icon: "file:///home/ferram/.local/share/icons/postgresql.svg", isTerminal: false, isAi: false };
        }

        // LinkedIn
        if (lower.indexOf("linkedin") !== -1 || titleLower.indexOf("linkedin") !== -1) {
            return { icon: "file:///home/ferram/.local/share/icons/linkedin.svg", isTerminal: false, isAi: false };
        }

        // Spotify
        if (lower.indexOf("spotify") !== -1) {
            return { icon: root.spotifySvgUri, isTerminal: false, isAi: false };
        }

        // Stremio
        if (lower.indexOf("stremio") !== -1 || titleLower.indexOf("stremio") !== -1) {
            return { icon: "file:///home/ferram/.local/share/icons/stremio.svg", isTerminal: false, isAi: false };
        }

        // GitHub (fallback for non-browser windows or PWAs)
        if (root.isGitHubTitle(titleLower)) {
            return { icon: root.githubSvgUri, isTerminal: false, isAi: false };
        }

        // Git GUI / Git tools
        if (lower.indexOf("git") !== -1 || titleLower.indexOf("git") !== -1) {
            return { icon: root.gitSvgUri, isTerminal: false, isAi: false };
        }

        // Swagger API
        if (lower.indexOf("swagger") !== -1 || titleLower.indexOf("swagger") !== -1 || titleLower.indexOf("api-docs") !== -1) {
            return { icon: root.swaggerSvgUri, isTerminal: false, isAi: false };
        }

        // Chrome PWA / App Mode
        if (lower.startsWith("chrome-")) {
            let pwaIcon = Quickshell.iconPath(cls, true);
            if (pwaIcon) return { icon: pwaIcon, isTerminal: false, isAi: false };
            let tabIcon = root.resolveWebTabIcon(titleLower);
            if (tabIcon) return { icon: tabIcon, isTerminal: false, isAi: false };
        }

        // Web browser windows: tab detection
        if (lower.indexOf("chromium") !== -1 || lower.indexOf("chrome") !== -1 || lower.indexOf("brave") !== -1) {
            let tabIcon = root.resolveWebTabIcon(titleLower);
            if (tabIcon) return { icon: tabIcon, isTerminal: false, isAi: false };
            return { icon: root.chromiumSvgUri, isTerminal: false, isAi: false };
        }

        // NASA & Muse (non-browser desktop apps or files)
        if (lower.indexOf("nasa") !== -1 || root.isNasaTitle(titleLower)) {
            return { icon: root.nasaSvgUri, isTerminal: false, isAi: false };
        }
        if (lower.indexOf("muse") !== -1 || root.isMuseTitle(titleLower)) {
            return { icon: root.museSvgUri, isTerminal: false, isAi: false };
        }
        if (lower.indexOf("meta ai") !== -1 || titleLower.indexOf("meta ai") !== -1) {
            return { icon: root.metaAiSvgUri, isTerminal: false, isAi: true };
        }

        // Known desktop applications
        if (lower.indexOf("filezilla") !== -1 || titleLower.indexOf("filezilla") !== -1) {
            return { icon: "file:///usr/share/icons/hicolor/scalable/apps/filezilla.svg", isTerminal: false, isAi: false };
        }
        if (lower.indexOf("whatsapp") !== -1 || titleLower.indexOf("whatsapp") !== -1) {
            return { icon: "file:///home/ferram/.local/share/icons/whatsapp.svg", isTerminal: false, isAi: false };
        }
        if (lower.indexOf("instagram") !== -1 || titleLower.indexOf("instagram") !== -1) {
            return { icon: root.instagramSvgUri, isTerminal: false, isAi: false };
        }
        if (lower.indexOf("hypr") !== -1 || lower.indexOf("arch") !== -1) {
            return { icon: "file:///home/ferram/.local/share/icons/arch.svg", isTerminal: false, isAi: false };
        }
        if (lower.indexOf("dolphin") !== -1) {
            return { icon: Quickshell.iconPath("org.kde.dolphin", true) || Quickshell.iconPath("system-file-manager", true), isTerminal: false, isAi: false };
        }
        if (lower.indexOf("devin") !== -1) {
            return { icon: Quickshell.iconPath("devin-desktop", true), isTerminal: false, isAi: true };
        }
        if (lower.indexOf("thunar") !== -1 || lower.indexOf("nautilus") !== -1 || lower.indexOf("file") !== -1) {
            return { icon: Quickshell.iconPath("system-file-manager", true), isTerminal: false, isAi: false };
        }
        if (lower.indexOf("easyeffects") !== -1) {
            return { icon: Quickshell.iconPath("com.github.wwmm.easyeffects", true), isTerminal: false, isAi: false };
        }
        if (lower.indexOf("pavucontrol") !== -1) {
            return { icon: Quickshell.iconPath("multimedia-volume-control", true), isTerminal: false, isAi: false };
        }

        // Direct match with Quickshell.iconPath
        let icon = Quickshell.iconPath(cls, true) || Quickshell.iconPath(lower, true);
        if (icon) return { icon: icon, isTerminal: false, isAi: false };

        return { icon: "file:///home/ferram/.local/share/icons/arch.svg", isTerminal: false, isAi: false };
    }

    function resolveAppIcon(client) {
        return resolveClientInfo(client).icon;
    }

    function updateClientsData(clientsList) {
        if (!clientsList || !Array.isArray(clientsList)) return;

        let map = {};
        for (let i = 0; i < clientsList.length; i++) {
            let c = clientsList[i];
            let wsId = (c.workspace && c.workspace.id !== undefined) ? c.workspace.id : null;
            if (wsId === null || wsId === undefined || wsId <= 0) continue;

            let sz = c.size || [0, 0];
            let area = (sz[0] || 0) * (sz[1] || 0);

            if (!map[wsId]) {
                map[wsId] = {
                    count: 0,
                    lowestFocusId: 999999,
                    activeClient: null,
                    largestArea: -1,
                    largestClient: null,
                    titles: []
                };
            }

            map[wsId].count += 1;
            if (c.title) map[wsId].titles.push(c.title);

            let fId = (c.focusHistoryID !== undefined && c.focusHistoryID !== null) ? c.focusHistoryID : 99999;
            if (fId < map[wsId].lowestFocusId) {
                map[wsId].lowestFocusId = fId;
                map[wsId].activeClient = c;
            }

            // Keep the client occupying the most screen space
            if (area > map[wsId].largestArea) {
                map[wsId].largestArea = area;
                map[wsId].largestClient = c;
            }
        }

        let newInfo = {};
        for (let wsKey in map) {
            let item = map[wsKey];
            let client = item.activeClient || item.largestClient;
            let meta = resolveClientInfo(client);
            newInfo[wsKey] = {
                count: item.count,
                icon: meta.icon,
                isTerminal: meta.isTerminal,
                isAi: meta.isAi,
                appClass: client ? (client.class || client.initialClass || "") : "",
                title: client ? (client.title || "") : "",
                summary: item.titles.join(", ")
            };
        }
        root.workspaceInfo = newInfo;
    }

    Timer {
        id: debounceTimer
        interval: 150
        repeat: false
        onTriggered: {
            if (!clientsProc.running) {
                clientsProc.running = true;
            }
        }
    }

    function refreshClients() {
        debounceTimer.restart();
    }

    Process {
        id: clientsProc
        command: ["/home/ferram/.local/bin/hypr-clients"]
        running: true
        stdout: StdioCollector {
            function handleOutput(raw) {
                let txt = (raw || "").trim();
                if (!txt) return;
                try {
                    let data = JSON.parse(txt);
                    root.updateClientsData(data);
                } catch(e) {
                    // Ignore transient parsing issues
                }
            }
            onTextChanged: handleOutput(text)
            onStreamFinished: handleOutput(text)
        }
    }

    Component.onCompleted: refreshClients()

    // Re-resolve pill icons when the theme flips (retro mode swaps some assets)
    onIsRetroChanged: refreshClients()
    onIsLightChanged: refreshClients()

    // React in real time to Hyprland window and workspace events
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            let name = event.name;
            if (name === "openwindow" || name === "closewindow" || name === "movewindow" ||
                name === "movewindowv2" || name === "changefloatingmode" || name === "fullscreen" ||
                name === "activewindow" || name === "activewindowv2" || name === "workspace" ||
                name === "focusedmon" || name === "windowtitle" || name === "windowtitlev2") {
                root.refreshClients();
            }
        }
    }

    // Periodic safety check
    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: root.refreshClients()
    }

    function wsAccentColor(wsData) {
        if (!wsData) return theme.blue;
        let hay = ((wsData.icon || "") + " " + (wsData.title || "") + " " + (wsData.appClass || "")).toLowerCase();
        if (hay.indexOf("stremio") !== -1) return "#7b5bf5";
        if (hay.indexOf("spotify") !== -1) return "#1db954";
        if (hay.indexOf("youtube") !== -1) return "#ef4444";
        if (hay.indexOf("steam") !== -1) return "#3b82f6";
        if (hay.indexOf("discord") !== -1 || hay.indexOf("vesktop") !== -1) return "#5865f2";
        if (hay.indexOf("code") !== -1 || hay.indexOf("vscode") !== -1) return "#007acc";
        if (hay.indexOf("kitty") !== -1 || hay.indexOf("alacritty") !== -1 || hay.indexOf("terminal") !== -1) return "#22d3ee";
        if (hay.indexOf("chromium") !== -1 || hay.indexOf("chrome") !== -1) return "#4285f4";
        if (hay.indexOf("antigravity") !== -1 || hay.indexOf("agy") !== -1) return "#6366f1";
        if (hay.indexOf("dolphin") !== -1) return "#38bdf8";
        if (hay.indexOf("github") !== -1) return "#a855f7";
        return theme.blue;
    }

    // Unified Frosted Glass Workspaces Island (beveled Aqua metal in retro)
    Rectangle {
        id: dockFrame
        height: 28
        implicitWidth: wsRow.implicitWidth + 8
        anchors.verticalCenter: parent.verticalCenter
        radius: root.isRetro ? 8 : theme.radiusSmall
        color: "transparent"
        border.color: root.isRetro ? (root.isLight ? "#32527e" : "#475569") : "transparent"
        border.width: 1
        clip: true

        // Retro 3D Aqua / iOS 6 bevelled face
        Rectangle {
            visible: root.isRetro
            anchors.fill: parent
            radius: parent.radius
            z: 0
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.isLight ? "#84a6d1" : "#525d6e" }
                GradientStop { position: 0.49; color: root.isLight ? "#5b83b6" : "#2f3846" }
                GradientStop { position: 0.50; color: root.isLight ? "#4870a6" : "#121720" }
                GradientStop { position: 1.0; color: root.isLight ? "#3f6599" : "#232b38" }
            }
        }

        // Retro Aqua glossy top cap
        Rectangle {
            visible: root.isRetro
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: parent.height * 0.48
            radius: parent.radius
            z: 0
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.isLight ? 0.36 : 0.28) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }

        WheelHandler {
            onWheel: (event) => {
                root.scrollWorkspace(event.angleDelta.y);
            }
        }

        Row {
            id: wsRow
            anchors.centerIn: parent
            spacing: 4
            z: 1

            Repeater {
                model: root.workspacesModel

                Rectangle {
                    id: wsPill
                    property int wsId: modelData
                    property bool isCurrent: root.activeWorkspaceId === wsId
                    property bool isFocused: isCurrent && (root.isMonitorFocused || (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id === wsId))

                    property var wsData: root.workspaceInfo[wsId] || null
                    property bool hasClients: wsData !== null && wsData.count > 0
                    property string iconSource: hasClients ? (wsData.icon || "") : ""
                    property bool isTerminalClient: hasClients && !!wsData.isTerminal
                    property bool isAiClient: hasClients && !!wsData.isAi
                    property int clientCount: hasClients ? wsData.count : 0
                    property bool imageError: false
                    property color wsAccent: hasClients ? root.wsAccentColor(wsData) : theme.blue
                    // Assets that are already full retro tiles skip the pill-level iOS 6 treatment
                    readonly property bool iconIsRetroTile: ("" + iconSource).indexOf("-retro") !== -1

                    // Dynamic width for fluid modern feel
                    width: isFocused ? 38 : (isCurrent ? 34 : (hasClients ? (isTerminalClient ? 32 : 30) : 26))
                    height: 24
                    radius: theme.radiusSmall - 2
                    anchors.verticalCenter: parent.verticalCenter

                    Behavior on width {
                        NumberAnimation { duration: 750; easing.type: Easing.InOutQuart }
                    }

                    // iOS 6 app tile background: muted dark accent gradient — the pill itself is the tile
                    gradient: (wsPill.hasClients && wsPill.iconSource !== "" && !wsPill.imageError && !wsPill.iconIsRetroTile) ? wsIconGrad : null
                    Gradient {
                        id: wsIconGrad
                        GradientStop { position: 0.0; color: Qt.darker(wsPill.wsAccent, 1.9) }
                        GradientStop { position: 0.5; color: Qt.darker(wsPill.wsAccent, 2.4) }
                        GradientStop { position: 1.0; color: Qt.darker(wsPill.wsAccent, 3.0) }
                    }

                    color: {
                        if (root.isRetro && wsPill.hasClients && wsPill.iconSource !== "" && !wsPill.imageError) {
                            // In retro the RetroIconTile supplies the face — keep pill translucent
                            if (isFocused) return Qt.rgba(1, 1, 1, root.isLight ? 0.24 : 0.10);
                            if (wsMouse.containsMouse) return Qt.rgba(1, 1, 1, root.isLight ? 0.16 : 0.07);
                            return "transparent";
                        }
                        if (root.isRetro && root.isLight) {
                            if (isFocused) return Qt.rgba(1, 1, 1, 0.24);
                            if (isCurrent) return Qt.rgba(1, 1, 1, 0.14);
                            if (wsMouse.containsMouse) return Qt.rgba(1, 1, 1, 0.16);
                            return Qt.rgba(1, 1, 1, 0.05);
                        }
                        if (isFocused) return Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.28);
                        if (isCurrent) return Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.16);
                        if (wsMouse.containsMouse) return theme.surfaceHover;
                        if (hasClients) return "transparent";
                        return Qt.rgba(255, 255, 255, 0.02);
                    }

                    border.color: {
                        if (root.isRetro && root.isLight) {
                            if (isFocused) return "#ffffff";
                            if (isCurrent) return Qt.rgba(1, 1, 1, 0.65);
                            return Qt.rgba(1, 1, 1, 0.22);
                        }
                        if (isFocused) return theme.blueLight;
                        if (wsPill.hasClients && appIconImg.visible && !wsPill.iconIsRetroTile) return Qt.rgba(1, 1, 1, 0.34);
                        if (isCurrent) return Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.55);
                        if (wsMouse.containsMouse) return theme.border;
                        return "transparent";
                    }
                    border.width: 1
                    clip: true

                    Behavior on color { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                    Behavior on border.color { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }

                    scale: wsMouse.containsMouse ? 1.03 : 1.0
                    Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }

                    // Luminous glowing bottom capsule indicator for active workspace
                    Rectangle {
                        id: activeIndicator
                        visible: wsPill.isCurrent
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 1.5
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: wsPill.isFocused ? 14 : 7
                        height: 2
                        radius: 1
                        color: (root.isRetro && root.isLight) ? "#ffffff" : (wsPill.isFocused ? theme.blueLight : theme.blue)

                        Behavior on width {
                            NumberAnimation { duration: 750; easing.type: Easing.InOutQuart }
                        }
                    }

                    // 1. App Icon — glyph sits directly on the pill face (the pill IS the iOS 6 tile).
                    //    Baked tiles (instagram-retro etc.) fill the whole pill, clipped to its radius.
                    Image {
                        id: appIconImg
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: wsPill.isCurrent ? -1 : 0
                        // One fixed icon size for everything in retro (18px); glass keeps legacy sizes
                        width: root.isRetro ? 18 : 22
                        height: root.isRetro ? 18 : (wsPill.iconIsRetroTile ? 20 : 18)
                        source: wsPill.iconSource
                        sourceSize: Qt.size(64, 64)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: false
                        visible: wsPill.hasClients && wsPill.iconSource !== "" && !wsPill.imageError

                        scale: wsPill.isFocused ? 1.08 : (wsMouse.containsMouse ? 1.05 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }

                        onStatusChanged: {
                            if (status === Image.Error) {
                                wsPill.imageError = true;
                            } else if (status === Image.Ready) {
                                wsPill.imageError = false;
                            }
                        }
                    }

                    // iOS 6 curved specular cap over the whole tile (retro) /
                    // flat sheen band (glass — non-baked only)
                    Image {
                        visible: root.isRetro && appIconImg.visible
                        anchors.fill: parent
                        fillMode: Image.Stretch
                        smooth: true
                        source: "data:image/svg+xml;utf8," +
                                "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100' preserveAspectRatio='none'>" +
                                "<defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'>" +
                                "<stop offset='0' stop-color='%23ffffff' stop-opacity='0.30'/>" +
                                "<stop offset='0.62' stop-color='%23ffffff' stop-opacity='0.07'/>" +
                                "<stop offset='1' stop-color='%23ffffff' stop-opacity='0.0'/></linearGradient></defs>" +
                                "<ellipse cx='50' cy='-38' rx='70' ry='95' fill='url(%23g)'/></svg>"
                    }

                    Rectangle {
                        visible: !root.isRetro && appIconImg.visible && !wsPill.iconIsRetroTile
                        anchors.fill: parent
                        radius: wsPill.radius
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.20) }
                            GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.06) }
                            GradientStop { position: 0.52; color: Qt.rgba(1, 1, 1, 0.0) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
                        }
                    }

                    // iOS 6 selected segment: pressed look — dark inner lip on top,
                    // faint light edge on the bottom (retro only)
                    Rectangle {
                        visible: root.isRetro && wsPill.isCurrent
                        opacity: wsPill.isFocused ? 1.0 : 0.65
                        anchors.fill: parent
                        radius: parent.radius
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.42) }
                            GradientStop { position: 0.3; color: Qt.rgba(0, 0, 0, 0.16) }
                            GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.0) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.07) }
                        }
                    }

                    // 2. Workspace Number / Minimal indicator (shown when no icon available)
                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: wsPill.isCurrent ? -0.5 : 0.5
                        text: wsPill.wsId
                        visible: !appIconImg.visible
                        color: {
                            if (root.isRetro && root.isLight) {
                                if (wsPill.isFocused || wsPill.isCurrent || wsMouse.containsMouse || wsPill.hasClients) return "#ffffff";
                                return Qt.rgba(1, 1, 1, 0.72);
                            }
                            if (wsPill.isFocused) return theme.text;
                            if (wsPill.isCurrent) return theme.blueLight;
                            if (wsMouse.containsMouse) return theme.text;
                            if (wsPill.hasClients) return theme.textSub;
                            return Qt.rgba(theme.textMuted.r, theme.textMuted.g, theme.textMuted.b, 0.6);
                        }
                        font.family: theme.fontFamily
                        font.pixelSize: wsPill.isCurrent ? 11 : 10
                        font.weight: wsPill.isCurrent ? Font.Bold : (wsPill.hasClients ? Font.DemiBold : Font.Normal)
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter

                        scale: wsPill.isFocused ? 1.06 : 1.0
                        Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }
                    }

                    // 3. Multi-window Badge (dot marker when more than 1 window is open)
                    Rectangle {
                        visible: wsPill.clientCount > 1
                        scale: wsPill.clientCount > 1 ? 1.0 : 0.0
                        Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }

                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 0.5
                        anchors.rightMargin: 0.5
                        width: 9
                        height: 9
                        radius: 4.5
                        color: (root.isRetro && root.isLight) ? "#ffffff" : (wsPill.isFocused ? theme.blueLight : theme.blue)
                        border.color: theme.bgDark
                        border.width: 1
                    }

                    // 4. Terminal Sub-badge (mini Kitty logo for apps/AIs running inside terminal)
                    Image {
                        id: termBadge
                        visible: wsPill.isTerminalClient
                        scale: wsPill.isTerminalClient ? 1.0 : 0.0
                        Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }

                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.bottomMargin: -2.5
                        anchors.leftMargin: -2.5
                        width: 17
                        height: 17
                        source: root.kittySvgUri
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: false
                        z: 3
                    }

                    // Workspace indicator (visual only; switching is strictly via keyboard shortcuts)
                    MouseArea {
                        id: wsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.ArrowCursor
                        acceptedButtons: Qt.NoButton
                    }
                }
            }
        }
    }
}
