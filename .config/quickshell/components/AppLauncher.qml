import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../theme"

// ==============================================================================
// APP LAUNCHER (Spotlight / Raycast Style Liquid Obsidian Glass)
// Replaces hyprlauncher with a modern, fluid, beautifully integrated launcher.
// IPC:  qs ipc call launcher toggle
//       qs ipc call launcher open
//       qs ipc call launcher close
// ==============================================================================
PanelWindow {
    id: launcherWindow

    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    readonly property bool isRetro: widgetTheme === "retro"
    readonly property bool isLight: widgetColorMode === "light"

    Theme { id: theme; isLight: launcherWindow.isLight }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:launcher"
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: isOpen || closingAnim

    // State
    property bool isOpen: false
    property bool closingAnim: false
    property var allApps: []
    property var filteredApps: []
    property int selectedIndex: 0
    property string calcResult: ""

    function open() {
        closeCleanupTimer.stop();
        closingAnim = false;
        isOpen = true;
        searchInput.text = "";
        selectedIndex = 0;
        filterList("");
        if (!scanProc.running) {
            scanProc.running = true;
        }
        openTimer.restart();
    }

    function close() {
        if (!isOpen) return;
        closingAnim = true;
        isOpen = false;
        searchInput.text = "";
        calcResult = "";
        closeCleanupTimer.restart();
    }

    Timer {
        id: closeCleanupTimer
        interval: 260
        repeat: false
        onTriggered: launcherWindow.closingAnim = false
    }

    property bool showPrefixHelp: false
    property int selectedPrefixIndex: 0
    readonly property var prefixCommands: [
        { prefix: "yt:",   key: "yt",   name: "YouTube",          desc: "Search videos",            color: "#ef4444" },
        { prefix: "g:",    key: "g",    name: "Google",           desc: "Search the web",           color: "#3b82f6" },
        { prefix: "gh:",   key: "gh",   name: "GitHub",           desc: "Search repositories",      color: "#a855f7" },
        { prefix: "arch:", key: "arch", name: "ArchWiki",         desc: "Search Arch Linux docs",   color: "#1793d1" },
        { prefix: "aur:",  key: "aur",  name: "AUR",              desc: "Search Arch AUR packages", color: "#0ea5e9" },
        { prefix: "so:",   key: "so",   name: "Stack Overflow",   desc: "Search Q&A",               color: "#f48024" },
        { prefix: "npm:",  key: "npm",  name: "npm",              desc: "Search JS packages",       color: "#cb3837" },
        { prefix: "py:",   key: "py",   name: "PyPI",             desc: "Search Python packages",   color: "#3776ab" },
        { prefix: "tr:",   key: "tr",   name: "Google Translate", desc: "Translate to Spanish",     color: "#2563eb" },
        { prefix: "maps:", key: "maps", name: "Google Maps",      desc: "Search places & routes",   color: "#22c55e" }
    ]

    function toggle() {
        if (isOpen) close();
        else open();
    }

    Timer {
        id: openTimer
        interval: 30
        onTriggered: searchInput.forceActiveFocus()
    }

    // Process to scan installed desktop apps
    Process {
        id: scanProc
        command: ["python3", Quickshell.shellPath("scripts/app-launcher-scanner.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(text);
                    launcherWindow.allApps = Array.isArray(res) ? res : [];
                    launcherWindow.filterList(searchInput.text);
                } catch (e) {
                    console.warn("Error parsing launcher apps:", e);
                }
            }
        }
    }

    function engineForKey(key) {
        let retro = launcherWindow.isRetro;
        let retroYt = "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='%23ff5a5a'/><stop offset='0.5' stop-color='%23dc2626'/><stop offset='1' stop-color='%237f1d1d'/></linearGradient></defs><rect x='1' y='3' width='22' height='18' rx='5' fill='url(%23g)' stroke='%23ffffff' stroke-opacity='0.35'/><path d='M1 8c0-2.8 2.2-5 5-5h12c2.8 0 5 2.2 5 5v2c-7 2-15 2-22 0V8z' fill='%23ffffff' fill-opacity='0.28'/><polygon points='10,8.5 16.5,12 10,15.5' fill='%23ffffff'/></svg>";
        let retroGoogle = "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='%2360a5fa'/><stop offset='0.55' stop-color='%232563eb'/><stop offset='1' stop-color='%231e3a8a'/></linearGradient></defs><rect x='1' y='1' width='22' height='22' rx='5' fill='url(%23g)' stroke='%23ffffff' stroke-opacity='0.35'/><path d='M1 6c0-2.8 2.2-5 5-5h12c2.8 0 5 2.2 5 5v4c-7 2-15 2-22 0V6z' fill='%23ffffff' fill-opacity='0.28'/><text x='12' y='17' text-anchor='middle' font-family='Georgia,serif' font-size='16' font-weight='bold' fill='%23ffffff'>g</text></svg>";
        let retroGithub = "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='%23475569'/><stop offset='0.55' stop-color='%231e293b'/><stop offset='1' stop-color='%23090d14'/></linearGradient></defs><rect x='1' y='1' width='22' height='22' rx='5' fill='url(%23g)' stroke='%23ffffff' stroke-opacity='0.35'/><path d='M1 6c0-2.8 2.2-5 5-5h12c2.8 0 5 2.2 5 5v4c-7 2-15 2-22 0V6z' fill='%23ffffff' fill-opacity='0.24'/><path d='M12 5.2a6.8 6.8 0 0 0-2.15 13.25c.34.06.46-.15.46-.33v-1.16c-1.88.41-2.28-.9-2.28-.9-.31-.78-.75-.99-.75-.99-.62-.42.05-.41.05-.41.68.05 1.04.7 1.04.7.61 1.04 1.6.74 1.99.57.06-.44.24-.74.43-.91-1.5-.17-3.08-.75-3.08-3.34 0-.74.26-1.34.7-1.82-.07-.17-.3-.86.07-1.8 0 0 .57-.18 1.87.7a6.5 6.5 0 0 1 3.4 0c1.3-.88 1.87-.7 1.87-.7.37.94.14 1.63.07 1.8.44.48.7 1.08.7 1.82 0 2.6-1.58 3.17-3.09 3.33.24.21.46.62.46 1.25v1.85c0 .18.12.4.47.33A6.8 6.8 0 0 0 12 5.2z' fill='%23ffffff'/></svg>";
        let retroSo = "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='%23fb923c'/><stop offset='0.55' stop-color='%23ea580c'/><stop offset='1' stop-color='%239a3412'/></linearGradient></defs><rect x='1' y='1' width='22' height='22' rx='5' fill='url(%23g)' stroke='%23ffffff' stroke-opacity='0.35'/><path d='M1 6c0-2.8 2.2-5 5-5h12c2.8 0 5 2.2 5 5v4c-7 2-15 2-22 0V6z' fill='%23ffffff' fill-opacity='0.26'/><path d='M16.5 18.2v-3.8h1.3V19.5H6.2v-5.1h1.3v3.8h9zM8.8 16.9h6.4v-1.3H8.8v1.3zm.2-2.9l6.3 1.3.3-1.2-6.3-1.3-.3 1.2zm.8-3l5.8 2.7.5-1.2-5.8-2.7-.5 1.2zm1.6-2.9l4.9 4.1.8-1-4.9-4.1-.8 1zM14.6 5l-1 .8 3.8 5.1 1-.8L14.6 5z' fill='%23ffffff'/></svg>";
        let retroMaps = "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='%23fde68a'/><stop offset='1' stop-color='%23f59e0b'/></linearGradient></defs><rect x='1' y='1' width='22' height='22' rx='5' fill='%2386efac' stroke='%23ffffff' stroke-opacity='0.45'/><path d='M1 14 L23 8 L23 12 L1 18 Z' fill='url(%23g)'/><path d='M8 1 L12 1 L17 23 L13 23 Z' fill='%23ffffff' fill-opacity='0.85'/><circle cx='15.5' cy='8.5' r='3.6' fill='%23ef4444' stroke='%23ffffff' stroke-width='1.2'/><circle cx='15.5' cy='8.5' r='1.3' fill='%23ffffff'/><path d='M1 6c0-2.8 2.2-5 5-5h12c2.8 0 5 2.2 5 5v4c-7 2-15 2-22 0V6z' fill='%23ffffff' fill-opacity='0.28'/></svg>";
        let retroNpm = "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='%23f87171'/><stop offset='0.55' stop-color='%23cb3837'/><stop offset='1' stop-color='%237f1d1d'/></linearGradient></defs><rect x='1' y='1' width='22' height='22' rx='5' fill='url(%23g)' stroke='%23ffffff' stroke-opacity='0.35'/><path d='M1 6c0-2.8 2.2-5 5-5h12c2.8 0 5 2.2 5 5v4c-7 2-15 2-22 0V6z' fill='%23ffffff' fill-opacity='0.26'/><text x='12' y='15.5' text-anchor='middle' font-family='monospace' font-size='9.5' font-weight='bold' fill='%23ffffff'>npm</text></svg>";
        let retroPypi = "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='%2360a5fa'/><stop offset='0.55' stop-color='%233776ab'/><stop offset='1' stop-color='%231e3a8a'/></linearGradient></defs><rect x='1' y='1' width='22' height='22' rx='5' fill='url(%23g)' stroke='%23ffffff' stroke-opacity='0.35'/><path d='M1 6c0-2.8 2.2-5 5-5h12c2.8 0 5 2.2 5 5v4c-7 2-15 2-22 0V6z' fill='%23ffffff' fill-opacity='0.26'/><text x='12' y='16' text-anchor='middle' font-family='sans-serif' font-size='11' font-weight='bold' fill='%23fde047'>Py</text></svg>";
        let retroTranslate = "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='%2338bdf8'/><stop offset='0.55' stop-color='%232563eb'/><stop offset='1' stop-color='%231e3a8a'/></linearGradient></defs><rect x='1' y='1' width='22' height='22' rx='5' fill='url(%23g)' stroke='%23ffffff' stroke-opacity='0.35'/><path d='M1 6c0-2.8 2.2-5 5-5h12c2.8 0 5 2.2 5 5v4c-7 2-15 2-22 0V6z' fill='%23ffffff' fill-opacity='0.26'/><text x='12' y='16' text-anchor='middle' font-family='sans-serif' font-size='11' font-weight='bold' fill='%23ffffff'>A文</text></svg>";
        let retroArch = "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='%2338bdf8'/><stop offset='0.55' stop-color='%231793d1'/><stop offset='1' stop-color='%230c4a6e'/></linearGradient></defs><rect x='1' y='1' width='22' height='22' rx='5' fill='url(%23g)' stroke='%23ffffff' stroke-opacity='0.35'/><path d='M1 6c0-2.8 2.2-5 5-5h12c2.8 0 5 2.2 5 5v4c-7 2-15 2-22 0V6z' fill='%23ffffff' fill-opacity='0.26'/><path d='M12 5 L6.5 18.5 L9.8 17 L12 12 L14.2 17 L17.5 18.5 Z' fill='%23ffffff'/></svg>";

        const engines = {
            "yt":   { name: "YouTube",          color: "#ef4444", icon: retro ? retroYt : "file:///home/ferram/.local/share/icons/youtube.svg", home: "https://www.youtube.com", url: "https://www.youtube.com/results?search_query=" },
            "g":    { name: "Google",           color: "#3b82f6", icon: retro ? retroGoogle : "file:///home/ferram/.local/share/icons/google.svg", home: "https://www.google.com", url: "https://www.google.com/search?q=" },
            "gh":   { name: "GitHub",           color: "#a855f7", icon: retro ? retroGithub : "file:///home/ferram/.local/share/icons/github.svg", home: "https://github.com", url: "https://github.com/search?q=" },
            "arch": { name: "ArchWiki",         color: "#1793d1", icon: retro ? retroArch : "file:///home/ferram/.local/share/icons/arch.svg", home: "https://wiki.archlinux.org", url: "https://wiki.archlinux.org/index.php?search=" },
            "aur":  { name: "AUR",              color: "#0ea5e9", icon: retro ? retroArch : "file:///home/ferram/.local/share/icons/arch.svg", home: "https://aur.archlinux.org", url: "https://aur.archlinux.org/packages?K=" },
            "so":   { name: "Stack Overflow",   color: "#f48024", icon: retro ? retroSo : "file:///home/ferram/.local/share/icons/stackoverflow.svg", home: "https://stackoverflow.com", url: "https://stackoverflow.com/search?q=" },
            "npm":  { name: "npm",              color: "#cb3837", icon: retro ? retroNpm : "file:///home/ferram/.local/share/icons/github.svg", home: "https://www.npmjs.com", url: "https://www.npmjs.com/search?q=" },
            "py":   { name: "PyPI",             color: "#3776ab", icon: retro ? retroPypi : "file:///home/ferram/.local/share/icons/github.svg", home: "https://pypi.org", url: "https://pypi.org/search/?q=" },
            "tr":   { name: "Google Translate", color: "#2563eb", icon: retro ? retroTranslate : "file:///home/ferram/.local/share/icons/google.svg", home: "https://translate.google.com", url: "https://translate.google.com/?sl=auto&tl=es&text=" },
            "maps": { name: "Google Maps",      color: "#22c55e", icon: retro ? retroMaps : "file:///home/ferram/.local/share/icons/google.svg", home: "https://www.google.com/maps", url: "https://www.google.com/maps/search/" }
        };
        return engines[key] || null;
    }

    // Web search prefix state
    readonly property var activeWebSearch: {
        let raw = searchInput ? searchInput.text : "";
        let m = raw.match(/^\s*(yt|g|gh|arch|aur|so|npm|py|tr|maps):(.*)$/i);
        if (!m) return null;
        let key = m[1].toLowerCase();
        let q = m[2].trim();
        let e = engineForKey(key);
        if (!e) return null;
        return {
            key: key,
            name: e.name,
            color: e.color,
            icon: e.icon,
            query: q,
            targetUrl: q.length > 0 ? (e.url + encodeURIComponent(q)) : e.home
        };
    }

    readonly property var visualWebSearch: {
        if (activeWebSearch) return activeWebSearch;
        if (showPrefixHelp && searchInput && searchInput.text.trim().length === 0 && selectedPrefixIndex >= 0 && selectedPrefixIndex < prefixCommands.length) {
            return engineForKey(prefixCommands[selectedPrefixIndex].key);
        }
        return null;
    }

    // Process to launch application
    Process {
        id: launchProc
    }

    function launchSelected() {
        if (launchProc.running) {
            launchProc.running = false;
        }

        if (activeWebSearch) {
            Quickshell.execDetached(["/usr/bin/chromium", activeWebSearch.targetUrl]);
            close();
            return;
        }

        if (calcResult !== "") {
            // Copy calculation result to clipboard without shell interpolation
            launchProc.command = ["wl-copy", calcResult];
            launchProc.running = true;
            close();
            return;
        }

        if (filteredApps.length === 0 || selectedIndex < 0 || selectedIndex >= filteredApps.length) return;
        let item = filteredApps[selectedIndex];
        launchProc.command = [
            "python3",
            Quickshell.shellPath("scripts/app-launcher-scanner.py"),
            "launch",
            item.id || "",
            item.exec || "",
            item.terminal ? "true" : "false"
        ];
        launchProc.running = true;
        close();
    }

    // Simple, safe math expression evaluator
    function evaluateMath(expr) {
        let clean = expr.trim();
        // Check if expression looks like math: e.g. "12 + 5", "100 * 1.16", "2^8", "sqrt(144)"
        if (!/^[0-9\.\s\+\-\*\/\%\(\)\^]+$/.test(clean) && !/^sqrt\([0-9\.]+\)$/i.test(clean)) {
            return "";
        }
        // Must contain at least one operator
        if (!/[\+\-\*\/\%\^]|sqrt/i.test(clean)) {
            return "";
        }
        try {
            let sanitized = clean.replace(/\^/g, "**");
            sanitized = sanitized.replace(/sqrt\(([0-9\.]+)\)/gi, "Math.sqrt($1)");
            // Evaluate safely using Function
            let val = Function('"use strict"; return (' + sanitized + ')')();
            if (typeof val === "number" && !isNaN(val) && isFinite(val)) {
                // Round nicely if floating point
                if (Math.abs(val - Math.round(val)) < 0.000001) return String(Math.round(val));
                return String(parseFloat(val.toFixed(4)));
            }
        } catch (e) {}
        return "";
    }

    function fuzzyScore(text, query) {
        if (!text || !query) return -1;
        let ti = 0;
        let qi = 0;
        let consecutive = 0;
        let bonus = 0;
        while (ti < text.length && qi < query.length) {
            if (text[ti] === query[qi]) {
                consecutive++;
                bonus += consecutive * 2;
                if (ti === 0 || text[ti - 1] === " " || text[ti - 1] === "-") bonus += 4;
                qi++;
            } else {
                consecutive = 0;
            }
            ti++;
        }
        return qi === query.length ? Math.max(10, 35 + bonus - Math.floor(text.length * 0.25)) : -1;
    }

    function filterList(query) {
        let q = query.trim().toLowerCase();
        selectedIndex = 0;

        if (/^\s*(yt|g|gh|arch|so):/i.test(query)) {
            calcResult = "";
            filteredApps = [];
            return;
        }

        // Check math
        calcResult = evaluateMath(query);

        if (q === "") {
            filteredApps = [];
            return;
        }

        let tokens = q.split(/\s+/).filter(t => t.length > 0);
        let matches = [];
        for (let i = 0; i < allApps.length; i++) {
            let app = allApps[i];
            let name = (app.name || "").toLowerCase();
            let comment = (app.comment || "").toLowerCase();
            let keywords = (app.keywords || "").toLowerCase();
            let execCmd = (app.exec || "").toLowerCase();
            let haystack = name + " " + keywords + " " + comment + " " + execCmd;
            let frecency = app.frecency || 0;

            let score = -1;
            if (name.startsWith(q)) {
                score = 120 - name.length;
            } else if (name.indexOf(q) !== -1) {
                score = 85 - name.indexOf(q);
            } else if (keywords.indexOf(q) !== -1) {
                score = 65;
            } else if (execCmd.startsWith(q) || execCmd.indexOf(q) !== -1) {
                score = 55;
            } else if (comment.indexOf(q) !== -1) {
                score = 40;
            } else if (tokens.length > 1 && tokens.every(t => haystack.indexOf(t) !== -1)) {
                score = 50;
            } else {
                score = fuzzyScore(name, q);
            }

            if (score > 0) {
                matches.push({ app: app, score: score + frecency });
            }
        }

        matches.sort((a, b) => b.score - a.score);
        let result = [];
        for (let i = 0; i < Math.min(12, matches.length); i++) {
            result.push(matches[i].app);
        }
        filteredApps = result;
    }

    // Icon resolver
    function resolveIcon(raw) {
        if (!raw) return "file:///home/ferram/.local/share/icons/arch.svg";
        let lower = raw.toLowerCase();

        // Custom high quality icons in ~/.local/share/icons
        if (lower.indexOf("spotify") !== -1) {
            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'><circle cx='12' cy='12' r='11.2' fill='%23ffffff'/><path fill-rule='evenodd' clip-rule='evenodd' d='M12 0C5.373 0 0 5.373 0 12s5.373 12 12 12 12-5.373 12-12S18.627 0 12 0zm5.521 17.34c-.24.359-.66.48-1.021.24-2.82-1.74-6.36-2.101-10.561-1.141-.418.122-.779-.179-.899-.539-.12-.421.18-.78.54-.9 4.56-1.021 8.52-.6 11.64 1.32.42.18.479.659.301 1.02zm1.44-3.3c-.301.42-.841.6-1.262.3-3.239-1.98-8.159-2.58-11.939-1.38-.479.12-1.02-.12-1.14-.6-.12-.48.12-1.021.6-1.141C9.6 9.9 15 10.561 18.72 12.84c.361.181.54.78.241 1.2zm.12-3.36C15.24 8.4 8.82 8.16 5.16 9.301c-.6.179-1.2-.181-1.38-.721-.18-.601.18-1.2.72-1.381 4.26-1.26 11.28-1.02 15.721 1.621.539.3.719 1.02.419 1.56-.299.421-1.02.599-1.559.3z' fill='%231db954'/></svg>";
        }
        if (lower.indexOf("chrome") !== -1 || lower.indexOf("chromium") !== -1) return "file:///home/ferram/.local/share/icons/chromium.svg";
        if (lower.indexOf("discord") !== -1 || lower.indexOf("vesktop") !== -1) return "file:///home/ferram/.local/share/icons/discord.svg";
        if (lower.indexOf("kitty") !== -1) return "file:///home/ferram/.local/share/icons/kitty.svg";
        if (lower.indexOf("arch") !== -1) return "file:///home/ferram/.local/share/icons/arch.svg";
        if (lower.indexOf("whatsapp") !== -1) return "file:///home/ferram/.local/share/icons/whatsapp.svg";
        if (lower.indexOf("instagram") !== -1) return "file:///home/ferram/.local/share/icons/instagram.svg";
        if (lower.indexOf("antigravity") !== -1) return "file:///home/ferram/.local/share/icons/antigravity.png";
        if (lower.indexOf("stremio") !== -1) return "file:///home/ferram/.local/share/icons/stremio.svg";

        if (raw.startsWith("/") || raw.startsWith("file://")) return raw;

        // Quickshell icon lookup
        let qPath = Quickshell.iconPath(raw, true);
        if (qPath) return qPath;

        return "file:///home/ferram/.local/share/icons/arch.svg";
    }

    function resolveAppAccent(app) {
        if (!app) return theme.blue;
        let hay = ((app.name || "") + " " + (app.icon || "") + " " + (app.exec || "")).toLowerCase();
        if (hay.indexOf("stremio") !== -1) return "#7b5bf5";
        if (hay.indexOf("spotify") !== -1) return "#1db954";
        if (hay.indexOf("youtube") !== -1) return "#ef4444";
        if (hay.indexOf("steam") !== -1) return "#3b82f6";
        if (hay.indexOf("marvel") !== -1 || hay.indexOf("rivals") !== -1) return "#eab308";
        if (hay.indexOf("vlc") !== -1 || hay.indexOf("blender") !== -1) return "#f97316";
        if (hay.indexOf("discord") !== -1 || hay.indexOf("vesktop") !== -1) return "#5865f2";
        if (hay.indexOf("code") !== -1 || hay.indexOf("vscode") !== -1) return "#007acc";
        if (hay.indexOf("kitty") !== -1 || hay.indexOf("alacritty") !== -1 || hay.indexOf("terminal") !== -1) return "#22d3ee";
        if (hay.indexOf("chromium") !== -1 || hay.indexOf("chrome") !== -1) return "#4285f4";
        if (hay.indexOf("whatsapp") !== -1) return "#25d366";
        if (hay.indexOf("instagram") !== -1) return "#e1306c";
        if (hay.indexOf("github") !== -1) return "#a855f7";
        if (hay.indexOf("antigravity") !== -1) return "#6366f1";
        if (hay.indexOf("devin") !== -1) return "#10b981";
        if (hay.indexOf("dolphin") !== -1) return "#38bdf8";
        if (hay.indexOf("obs") !== -1) return "#64748b";
        return theme.blue;
    }

    // 1. Fullscreen Backdrop (Click outside to close)
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45)
        opacity: launcherWindow.isOpen ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        MouseArea {
            anchors.fill: parent
            enabled: launcherWindow.isOpen
            onClicked: launcherWindow.close()
        }
    }

    // 2. Central Spotlight Card
    Rectangle {
        id: card
        width: 580
        implicitHeight: contentColumn.implicitHeight
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.22)

        color: launcherWindow.isRetro
            ? "transparent"
            : (launcherWindow.isLight ? Qt.rgba(245/255, 248/255, 255/255, 0.62) : Qt.rgba(12/255, 15/255, 22/255, 0.56))
        border.color: launcherWindow.visualWebSearch
            ? launcherWindow.visualWebSearch.color
            : (launcherWindow.isRetro
                ? "transparent"
                : Qt.rgba(255, 255, 255, launcherWindow.isLight ? 0.55 : 0.18))
        Behavior on border.color { ColorAnimation { duration: 150 } }
        border.width: launcherWindow.isRetro ? 0 : 1
        radius: launcherWindow.isRetro ? 18 : 16
        clip: true

        // Mac OS X Aqua / Brushed Metal backdrop in Retro mode
        WidgetThemeBackdrop {
            widgetTheme: launcherWindow.widgetTheme
            widgetColorMode: launcherWindow.widgetColorMode
            retroHeaderHeight: 54
            retroHeaderTop: launcherWindow.visualWebSearch
                ? Qt.darker(launcherWindow.visualWebSearch.color, 1.25)
                : (launcherWindow.isLight ? "#5b9bf2" : "#3b5978")
            retroHeaderBot: launcherWindow.visualWebSearch
                ? Qt.darker(launcherWindow.visualWebSearch.color, 1.85)
                : (launcherWindow.isLight ? "#2a69c7" : "#1e324a")
        }

        // Liquid Glass specular sheen in Glass mode
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            visible: !launcherWindow.isRetro
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(255, 255, 255, launcherWindow.isLight ? 0.32 : 0.12) }
                GradientStop { position: 0.35; color: Qt.rgba(255, 255, 255, 0.02) }
                GradientStop { position: 1.0; color: Qt.rgba(255, 255, 255, 0.04) }
            }
        }

        opacity: launcherWindow.isOpen ? 1.0 : 0.0
        scale: launcherWindow.isOpen ? 1.0 : 0.96
        transform: Translate {
            y: launcherWindow.isOpen ? 0 : -10
            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        Column {
            id: contentColumn
            width: parent.width

            // --- A. Search Input Row ---
            Item {
                width: parent.width
                height: 54

                // Subtle platform accent wash when a web search prefix (yt:, g:, gh:, ...) is active or highlighted
                Rectangle {
                    anchors.fill: parent
                    radius: card.radius
                    visible: !launcherWindow.isRetro && launcherWindow.visualWebSearch !== null
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop {
                            position: 0.0
                            color: launcherWindow.visualWebSearch
                                ? Qt.rgba(Qt.color(launcherWindow.visualWebSearch.color).r, Qt.color(launcherWindow.visualWebSearch.color).g, Qt.color(launcherWindow.visualWebSearch.color).b, 0.22)
                                : "transparent"
                        }
                        GradientStop { position: 0.55; color: "transparent" }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    spacing: 12

                    // Magnifying glass OR active/highlighted web-search platform logo
                    Item {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 24

                        Text {
                            anchors.centerIn: parent
                            visible: launcherWindow.visualWebSearch === null
                            text: "󰍉"
                            font.family: "GeistMono Nerd Font Propo"
                            font.pixelSize: 17
                            color: launcherWindow.isRetro ? "#ffffff" : (searchInput.text.length > 0 ? theme.blueLight : theme.blue)
                        }

                        Image {
                            anchors.centerIn: parent
                            visible: launcherWindow.visualWebSearch !== null
                            width: 22
                            height: 22
                            source: launcherWindow.visualWebSearch ? launcherWindow.visualWebSearch.icon : ""
                            sourceSize.width: 44
                            sourceSize.height: 44
                            fillMode: Image.PreserveAspectFit
                            mipmap: true
                            smooth: true
                        }
                    }

                    // Search input
                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        color: launcherWindow.isRetro ? "#ffffff" : theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 15
                        font.weight: Font.Medium
                        clip: true
                        selectByMouse: true
                        selectionColor: theme.blueDeep

                        Text {
                            anchors.fill: parent
                            visible: searchInput.text.length === 0
                            text: "Search apps or calculate…"
                            color: launcherWindow.isRetro ? Qt.rgba(1, 1, 1, 0.72) : theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 15
                        }

                        onTextChanged: {
                            if (text.trim().length > 0) {
                                launcherWindow.showPrefixHelp = false;
                            }
                            launcherWindow.filterList(text);
                        }

                        Keys.onPressed: event => {
                            let moveDown = (event.key === Qt.Key_Down) ||
                                           (event.key === Qt.Key_Tab) ||
                                           ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_J || event.key === Qt.Key_N));
                            let moveUp = (event.key === Qt.Key_Up) ||
                                         (event.key === Qt.Key_Backtab) ||
                                         ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_K || event.key === Qt.Key_P));

                            if (event.key === Qt.Key_Escape) {
                                if (launcherWindow.showPrefixHelp) {
                                    launcherWindow.showPrefixHelp = false;
                                } else {
                                    launcherWindow.close();
                                }
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_U) {
                                searchInput.text = "";
                                event.accepted = true;
                            } else if (moveDown) {
                                if (launcherWindow.showPrefixHelp && searchInput.text.trim().length === 0) {
                                    if (launcherWindow.selectedPrefixIndex < launcherWindow.prefixCommands.length - 1) {
                                        launcherWindow.selectedPrefixIndex++;
                                        prefixListView.positionViewAtIndex(launcherWindow.selectedPrefixIndex, ListView.Contain);
                                    }
                                } else if (launcherWindow.selectedIndex < launcherWindow.filteredApps.length - 1) {
                                    launcherWindow.selectedIndex++;
                                    appListView.positionViewAtIndex(launcherWindow.selectedIndex, ListView.Contain);
                                }
                                event.accepted = true;
                            } else if (moveUp) {
                                if (launcherWindow.showPrefixHelp && searchInput.text.trim().length === 0) {
                                    if (launcherWindow.selectedPrefixIndex > 0) {
                                        launcherWindow.selectedPrefixIndex--;
                                        prefixListView.positionViewAtIndex(launcherWindow.selectedPrefixIndex, ListView.Contain);
                                    }
                                } else if (launcherWindow.selectedIndex > 0) {
                                    launcherWindow.selectedIndex--;
                                    appListView.positionViewAtIndex(launcherWindow.selectedIndex, ListView.Contain);
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                if (searchInput.text.trim().length === 0) {
                                    if (launcherWindow.showPrefixHelp) {
                                        let chosen = launcherWindow.prefixCommands[launcherWindow.selectedPrefixIndex];
                                        launcherWindow.showPrefixHelp = false;
                                        if (chosen) {
                                            searchInput.text = chosen.prefix + " ";
                                        }
                                    } else {
                                        launcherWindow.selectedPrefixIndex = 0;
                                        launcherWindow.showPrefixHelp = true;
                                    }
                                } else {
                                    launcherWindow.launchSelected();
                                }
                                event.accepted = true;
                            } else if (launcherWindow.showPrefixHelp && searchInput.text.trim().length === 0 && event.text.length > 0 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                                let chosen = launcherWindow.prefixCommands[launcherWindow.selectedPrefixIndex];
                                launcherWindow.showPrefixHelp = false;
                                if (chosen) {
                                    searchInput.text = chosen.prefix + " " + event.text;
                                    searchInput.cursorPosition = searchInput.text.length;
                                    event.accepted = true;
                                }
                            }
                        }
                    }
                }
            }

            // Divider line
            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(1, 1, 1, 0.08)
                visible: (appListView.height > 0) || (mathCard.visible) || (webSearchCard.visible) || (prefixHelpCard.visible)
            }

            // --- A0. Empty-Input Enter: Search Prefix Cheat Sheet ---
            Item {
                id: prefixHelpCard
                visible: launcherWindow.showPrefixHelp && searchInput.text.trim().length === 0
                width: parent.width
                height: visible ? (prefixListView.height + 20) : 0

                ColumnLayout {
                    id: prefixHelpCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    ListView {
                        id: prefixListView
                        Layout.fillWidth: true
                        height: Math.min(276, count * 38)
                        clip: true
                        spacing: 4
                        model: launcherWindow.prefixCommands
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool isSelected: index === launcherWindow.selectedPrefixIndex
                            width: prefixListView.width
                            height: 34
                            radius: 8
                            color: (isSelected || prefMa.containsMouse)
                                ? (launcherWindow.isLight ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.10))
                                : (launcherWindow.isLight ? Qt.rgba(0, 0, 0, 0.03) : Qt.rgba(1, 1, 1, 0.03))
                            border.color: (isSelected || prefMa.containsMouse) ? modelData.color : "transparent"
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                Rectangle {
                                    width: 56
                                    height: 22
                                    radius: 5
                                    color: Qt.rgba(Qt.color(modelData.color).r, Qt.color(modelData.color).g, Qt.color(modelData.color).b, 0.22)
                                    border.color: modelData.color
                                    border.width: 1
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.prefix
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.weight: Font.Bold
                                        color: launcherWindow.isLight ? "#0f172a" : "#ffffff"
                                    }
                                }

                                Text {
                                    text: modelData.name
                                    font.family: theme.fontFamily
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    color: launcherWindow.isLight ? "#0f172a" : "#ffffff"
                                }

                                Text {
                                    text: modelData.desc
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    color: launcherWindow.isLight ? "#475569" : theme.textDim
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: prefMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: launcherWindow.selectedPrefixIndex = index
                                onClicked: {
                                    launcherWindow.showPrefixHelp = false;
                                    searchInput.text = modelData.prefix + " ";
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            // --- B0. Direct Web Search Card (yt:, g:, gh:, arch:, rd:, wk:) ---
            Item {
                id: webSearchCard
                visible: launcherWindow.activeWebSearch !== null
                width: parent.width
                height: 58

                readonly property color accentCol: launcherWindow.activeWebSearch ? Qt.color(launcherWindow.activeWebSearch.color) : theme.blue

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 8
                    radius: 10
                    color: Qt.rgba(webSearchCard.accentCol.r, webSearchCard.accentCol.g, webSearchCard.accentCol.b, 0.16)
                    border.color: Qt.rgba(webSearchCard.accentCol.r, webSearchCard.accentCol.g, webSearchCard.accentCol.b, 0.55)
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Image {
                            Layout.alignment: Qt.AlignVCenter
                            width: 20
                            height: 20
                            source: launcherWindow.activeWebSearch ? launcherWindow.activeWebSearch.icon : ""
                            sourceSize.width: 40
                            sourceSize.height: 40
                            fillMode: Image.PreserveAspectFit
                            mipmap: true
                            smooth: true
                        }

                        Column {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: launcherWindow.activeWebSearch
                                    ? (launcherWindow.activeWebSearch.query.length > 0
                                        ? ("Search " + launcherWindow.activeWebSearch.name + ": \"" + launcherWindow.activeWebSearch.query + "\"")
                                        : ("Open " + launcherWindow.activeWebSearch.name))
                                    : ""
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.Bold
                            }
                            Text {
                                text: "Press Enter to open in Chromium"
                                color: Qt.lighter(webSearchCard.accentCol, 1.3)
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: launcherWindow.launchSelected()
                    }
                }
            }

            // --- B. Live Math / Calculation Result Card ---
            Item {
                id: mathCard
                visible: launcherWindow.calcResult !== ""
                width: parent.width
                height: 58

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 8
                    radius: 10
                    color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.16)
                    border.color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.48)
                    border.width: 1

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰪚"
                            font.family: "GeistMono Nerd Font Propo"
                            font.pixelSize: 17
                            color: theme.blueLight
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Text {
                                text: "= " + launcherWindow.calcResult
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 15
                                font.weight: Font.Bold
                            }
                            Text {
                                text: "Copy result"
                                color: theme.blueLight
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: launcherWindow.launchSelected()
                    }
                }
            }

            // --- C. Applications List ---
            ListView {
                id: appListView
                width: parent.width
                topMargin: 6
                bottomMargin: 6
                height: {
                    if (searchInput.text.trim().length === 0) {
                        return launcherWindow.filteredApps.length > 0 ? Math.min(312, count * 50 + 12) : 0;
                    }
                    if (launcherWindow.activeWebSearch !== null) return 0;
                    if (launcherWindow.filteredApps.length === 0 && launcherWindow.calcResult === "") return 108;
                    return Math.min(362, count * 50 + 12);
                }
                visible: height > 0
                clip: true
                model: launcherWindow.filteredApps
                boundsBehavior: Flickable.StopAtBounds

                Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }

                delegate: Item {
                    id: itemDelegate
                    required property var modelData
                    required property int index

                    width: appListView.width
                    height: 50
                    readonly property bool isSelected: index === launcherWindow.selectedIndex
                    readonly property color appAccent: launcherWindow.resolveAppAccent(modelData)

                    Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        anchors.topMargin: 1
                        anchors.bottomMargin: 1
                        radius: 10

                        color: itemDelegate.isSelected ? Qt.rgba(itemDelegate.appAccent.r, itemDelegate.appAccent.g, itemDelegate.appAccent.b, 0.20)
                             : itemMouse.containsMouse ? theme.surfaceHover
                             : "transparent"
                        border.color: itemDelegate.isSelected ? Qt.rgba(itemDelegate.appAccent.r, itemDelegate.appAccent.g, itemDelegate.appAccent.b, 0.55) : "transparent"
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 100 } }
                        Behavior on border.color { ColorAnimation { duration: 100 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 12
                            spacing: 12

                            // Clean Icon Container (iOS 6 Glossy Squircle in Retro)
                            Rectangle {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                radius: launcherWindow.isRetro ? 9 : 8
                                clip: true
                                color: itemDelegate.isSelected
                                    ? Qt.rgba(itemDelegate.appAccent.r, itemDelegate.appAccent.g, itemDelegate.appAccent.b, 0.22)
                                    : (launcherWindow.isRetro ? (launcherWindow.isLight ? "#cbd5e1" : "#1a2434") : Qt.rgba(1, 1, 1, 0.06))
                                gradient: launcherWindow.isRetro ? appIconGrad : null
                                border.color: itemDelegate.isSelected
                                    ? Qt.rgba(itemDelegate.appAccent.r, itemDelegate.appAccent.g, itemDelegate.appAccent.b, 0.65)
                                    : (launcherWindow.isRetro ? Qt.rgba(255, 255, 255, launcherWindow.isLight ? 0.55 : 0.25) : "transparent")
                                border.width: 1

                                Gradient {
                                    id: appIconGrad
                                    GradientStop {
                                        position: 0.0
                                        color: itemDelegate.isSelected
                                            ? Qt.darker(itemDelegate.appAccent, 2.35)
                                            : (launcherWindow.isLight ? "#e2e8f0" : "#253145")
                                    }
                                    GradientStop {
                                        position: 1.0
                                        color: itemDelegate.isSelected
                                            ? Qt.darker(itemDelegate.appAccent, 3.60)
                                            : (launcherWindow.isLight ? "#94a3b8" : "#0e141e")
                                    }
                                }

                                Image {
                                    anchors.centerIn: parent
                                    width: 20
                                    height: 20
                                    source: launcherWindow.resolveIcon(modelData.icon)
                                    fillMode: Image.PreserveAspectFit
                                    sourceSize.width: 40
                                    sourceSize.height: 40
                                    mipmap: true
                                    smooth: true
                                }

                                // iOS 6 glossy top glass highlight
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: parent.height * 0.46
                                    radius: parent.radius
                                    visible: launcherWindow.isRetro
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: Qt.rgba(255, 255, 255, 0.30) }
                                        GradientStop { position: 1.0; color: Qt.rgba(255, 255, 255, 0.04) }
                                    }
                                }
                            }

                            // App Text (Name + Comment/Exec)
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name || ""
                                    color: itemDelegate.isSelected ? theme.text : theme.textSub
                                    font.family: theme.fontFamily
                                    font.pixelSize: 13
                                    font.weight: itemDelegate.isSelected ? Font.DemiBold : Font.Medium
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.comment ? modelData.comment : (modelData.exec || "")
                                    color: itemDelegate.isSelected ? Qt.lighter(itemDelegate.appAccent, 1.35) : theme.textDim
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: launcherWindow.selectedIndex = index
                        onClicked: {
                            launcherWindow.selectedIndex = index;
                            launcherWindow.launchSelected();
                        }
                    }
                }

                // Empty state
                Item {
                    anchors.fill: parent
                    visible: searchInput.text.trim().length > 0 && launcherWindow.filteredApps.length === 0 && launcherWindow.calcResult === "" && launcherWindow.activeWebSearch === null

                    Column {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "󰍉"
                            font.family: "GeistMono Nerd Font Propo"
                            font.pixelSize: 22
                            color: theme.textDim
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "No applications found"
                            color: theme.textMuted
                            font.family: theme.fontFamily
                            font.pixelSize: 13
                        }
                    }
                }
            }

            // --- D. Minimal Footer ---
            Rectangle {
                width: parent.width
                height: 28
                color: Qt.rgba(1, 1, 1, 0.03)
                visible: launcherWindow.filteredApps.length > 0

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.07)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    text: searchInput.text.trim().length === 0
                        ? (launcherWindow.filteredApps.length + " recent")
                        : (launcherWindow.filteredApps.length + (launcherWindow.filteredApps.length === 1 ? " app" : " apps"))
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                }
            }
        }
    }

    // IPC Endpoint: qs ipc call launcher toggle
    IpcHandler {
        target: "launcher"
        function toggle() { launcherWindow.toggle(); }
        function open() { launcherWindow.open(); }
        function close() { launcherWindow.close(); }
        function isOpen(): bool { return launcherWindow.isOpen; }
    }
}
