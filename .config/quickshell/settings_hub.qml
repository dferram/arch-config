import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Qt5Compat.GraphicalEffects
import "theme"

ShellRoot {
    FloatingWindow {
        id: win
        title: "Settings"
        implicitWidth: 1280
        implicitHeight: 860
        visible: true
        color: "#060708"

        // Static palette — deliberately NOT imported from Theme.qml so this
        // window's qs -p instance is never in the hot-reload path when
        // hypr-wallpaper rewrites the theme (that respawned a new process
        // every apply, piling up zombie windows).
        QtObject {
            id: theme
            property color blue: "#42b2bf"
            property color blueLight: "#7fd2db"
            property color textDim: "#9aa4b3"
            property string fontFamily: "sans-serif"
        }

        property string widgetTheme: "glass"
        readonly property bool isRetro: widgetTheme === "retro"
        property string widgetColorMode: "dark"
        readonly property bool isLight: widgetColorMode === "light"
        property string lockClockMode: "auto"
        property string glassClockStyle: "tahoe"
        property bool clockBgBlur: true
        property bool widgetWallpaperBlur: true
        property bool hasAvatar: false
        property int avatarVersion: 0
        property string currentPage: "wallpaper"
        onCurrentPageChanged: {
            pageSaveProc.command = ["sh", "-c", "printf '%s' '" + win.currentPage + "' > ~/.cache/quickshell-settings-page"];
            pageSaveProc.running = false;
            pageSaveProc.running = true;
        }
        property string statusMsg: ""

        // ---------------- Data state ----------------
        property var wallList: []
        property var wallSections: []
        property string currentWall: ""
        property bool slideEnabled: false
        property int slideMins: 15
        property var wallSelection: []
        property bool hasExternal: false
        property string primaryName: "eDP-1"
        property string externalName: "HDMI-A-1"
        property string externalDesc: "External Monitor"
        property string currentPosition: "right"
        property bool dndOn: false
        property bool nightOn: false
        property int nightTemp: 4200
        property string hostName: "—"
        property string kernelVer: "—"
        property string deviceModel: "—"
        property string uptimeStr: "—"
        property int cpuPct: 0
        property int memPct: 0
        property int diskPct: 0
        property string memText: ""
        property string diskText: ""
        property string powerProfile: "balanced"
        property int updatesPending: -1
        property bool idleLockOn: true

        readonly property var navItems: [
            { id: "appearance",    label: "Appearance",      icon: "󰏘", color: "#a78bfa" },
            { id: "wallpaper",     label: "Wallpaper",       icon: "󰸉", color: "#38bdf8" },
            { id: "displays",      label: "Displays",        icon: "󰍹", color: "#22d3ee" },
            { id: "sound",         label: "Sound & Alerts",  icon: "󰂞", color: "#f59e0b" },
            { id: "system",        label: "System",          icon: "󰒓", color: "#94a3b8" }
        ]

        readonly property var layouts: [
            { id: "left",   label: "Left",   glyph: "󰍺" },
            { id: "right",  label: "Right",  glyph: "󰍹" },
            { id: "top",    label: "Above",  glyph: "󰶼" },
            { id: "bottom", label: "Below",  glyph: "󰶹" },
            { id: "mirror", label: "Mirror", glyph: "󰹑" }
        ]

        function surfColor(a) {
            if (isLight) return Qt.rgba(0, 0, 0, a * 0.85);
            return isRetro ? Qt.rgba(1, 1, 1, a + 0.015) : Qt.rgba(1, 1, 1, a);
        }
        // isLight only happens in Retro (Glass is dark only)
        function textMain() { return isLight ? "#0f172a" : "#f8fafc"; }
        function textMuted() { return isLight ? "#475569" : "#9aa4b3"; }
        function cardBg() {
            if (isRetro) return isLight ? "#f4f6fa" : Qt.rgba(1, 1, 1, 0.055);
            return isLight ? Qt.rgba(1, 1, 1, 0.62) : Qt.rgba(1, 1, 1, 0.048);
        }
        function cardBorder() {
            if (isRetro) return isLight ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(1, 1, 1, 0.14);
            return isLight ? Qt.rgba(255, 255, 255, 0.72) : Qt.rgba(255, 255, 255, 0.12);
        }
        function flash(msg) { statusMsg = msg; clearTimer.restart(); }
        Timer { id: clearTimer; interval: 2600; onTriggered: win.statusMsg = "" }

        // ---------------- Actions ----------------
        function applyLockClockMode(m) {
            win.lockClockMode = m;
            Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + m + "' > ~/.cache/quickshell-lock-clock-mode"]);
            flash("Lock clock: " + m);
        }
        function applyGlassClockStyle(st) {
            win.glassClockStyle = st;
            Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + st + "' > ~/.cache/quickshell-lock-clock-style"]);
            flash("Clock font updated");
        }
        function setClockBgBlur(on) {
            win.clockBgBlur = on;
            Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + (on ? "on" : "off") + "' > ~/.cache/quickshell-lock-clock-blur"]);
            flash(on ? "Lock screen blur on" : "Lock screen blur off");
        }
        function setWidgetWallpaperBlur(on) {
            win.widgetWallpaperBlur = on;
            Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + (on ? "on" : "off") + "' > ~/.cache/quickshell-widget-wallpaper-blur"]);
            flash(on ? "Widget wallpaper blur on" : "Widget wallpaper blur off");
        }
        function pickUserAvatar() {
            avatarPickProc.running = true;
        }
        function clearUserAvatar() {
            avatarRemoveProc.running = true;
        }
        function setIdleLock(on) {
            win.idleLockOn = on;
            Quickshell.execDetached(["sh", "-c", on ? "(pgrep -x hypridle >/dev/null || setsid -f hypridle >/dev/null 2>&1)" : "pkill -x hypridle >/dev/null 2>&1 || true"]);
            flash(on ? "Idle lock enabled" : "Idle lock paused");
        }
        function applyTheme(mode) {
            win.widgetTheme = mode;
            if (mode === "glass") win.widgetColorMode = "dark";
            Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + mode + "' > ~/.cache/quickshell-widget-theme && qs ipc call theme setTheme " + mode + " 2>/dev/null || true"]);
            flash("Theme applied");
        }
        function applyColorMode(mode) {
            win.widgetColorMode = mode;
            Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + mode + "' > ~/.cache/quickshell-widget-color-mode && qs ipc call theme setColorMode " + mode + " 2>/dev/null || true"]);
            flash("Color mode applied");
        }
        // Group the flat wallpaper list into folder sections under ~/Pictures/Wallpapers
        function rebuildWallSections(list) {
            let root = Quickshell.env("HOME") + "/Pictures/Wallpapers/";
            let groups = {};
            let order = [];
            for (let i = 0; i < list.length; i++) {
                let p = list[i];
                let sec = "Other";
                if (p.indexOf(root) === 0) {
                    let rel = p.substring(root.length);
                    let idx = rel.lastIndexOf("/");
                    sec = idx === -1 ? "" : rel.substring(0, idx);
                }
                if (groups[sec] === undefined) { groups[sec] = []; order.push(sec); }
                groups[sec].push(p);
            }
            order.sort(function(a, b) {
                if (a === "") return -1;
                if (b === "") return 1;
                return a < b ? -1 : (a > b ? 1 : 0);
            });
            let secs = [];
            for (let s = 0; s < order.length; s++) {
                let name = order[s] === "" ? "Wallpapers" : order[s].split("/").join("  ›  ");
                secs.push({ "name": name, "items": groups[order[s]] });
            }
            win.wallSections = secs;
        }
        function applyWall(path) {
            win.currentWall = path;
            Quickshell.execDetached([Paths.bin + "hypr-wallpaper", path]);
            flash("Applying wallpaper…");
        }
        function randomWall() {
            Quickshell.execDetached([Paths.bin + "hypr-wallpaper", "random"]);
            flash("Random wallpaper…");
            wallRefreshTimer.restart();
        }
        Timer {
            id: wallRefreshTimer
            interval: 1800
            onTriggered: { currentWallProc.running = false; currentWallProc.running = true; }
        }
        function applyPosition(pos) {
            win.currentPosition = pos;
            applyDispProc.command = [Paths.bin + "hypr-display-manager", "--set", pos];
            applyDispProc.running = false;
            applyDispProc.running = true;
            flash("Layout applied");
        }
        function setDnd(on) {
            win.dndOn = on;
            Quickshell.execDetached([Paths.bin + "hypr-dnd", on ? "on" : "off"]);
        }
        function setNight(on) {
            win.nightOn = on;
            Quickshell.execDetached([Paths.bin + "hypr-night-mode", on ? "on" : "off"]);
        }
        function setNightTemp(k) {
            win.nightTemp = k;
            Quickshell.execDetached([Paths.bin + "hypr-night-mode", "temp", String(k)]);
        }
        function setPower(p) {
            win.powerProfile = p;
            setPowerProc.command = ["powerprofilesctl", "set", p];
            setPowerProc.running = false;
            setPowerProc.running = true;
            flash("Power profile: " + p);
        }
        function refreshSystem() {
            sysInfoProc.running = false; sysInfoProc.running = true;
            updatesProc.running = false; updatesProc.running = true;
            powerProc.running = false; powerProc.running = true;
        }
        function saveRotation() {
            let mins = Math.max(1, parseInt(win.slideMins, 10) || 15);
            win.slideMins = mins;
            let d = { "enabled": win.slideEnabled, "interval_min": mins, "list": win.wallSelection, "index": -1 };
            saveRotProc.command = ["python3", "-c",
                "import json,os,sys\n" +
                "p=os.path.expanduser('~/.local/state');os.makedirs(p,exist_ok=True)\n" +
                "conf=p+'/wallpaper-rotation.json';bak=conf+'.bak'\n" +
                "d=json.loads(sys.argv[1])\n" +
                "for src in (conf,bak):\n" +
                "  try:\n" +
                "    old=json.load(open(src))\n" +
                "    if isinstance(old,dict) and isinstance(old.get('index'),int): d['index']=old['index']; break\n" +
                "  except Exception: pass\n" +
                "for target in (conf,bak):\n" +
                "  tmp=target+'.tmp'\n" +
                "  with open(tmp,'w') as f: json.dump(d,f); f.flush(); os.fsync(f.fileno())\n" +
                "  os.replace(tmp,target)",
                JSON.stringify(d)];
            saveRotProc.running = false;
            saveRotProc.running = true;
        }
        function setSlide(on) {
            win.slideEnabled = on;
            win.saveRotation();
            flash(on ? "Slideshow on — pick wallpapers below" : "Slideshow off");
        }
        function toggleWallSelection(p) {
            let sel = win.wallSelection.slice();
            let i = sel.indexOf(p);
            if (i === -1) sel.push(p); else sel.splice(i, 1);
            win.wallSelection = sel;
            win.saveRotation();
        }
        // Whole-folder toggle: select every thumbnail in a section (or drop them all)
        function sectionAllSelected(items) {
            for (let i = 0; i < items.length; i++)
                if (win.wallSelection.indexOf(items[i]) === -1) return false;
            return items.length > 0;
        }
        function toggleSectionSelection(items) {
            let sel = win.wallSelection.slice();
            if (win.sectionAllSelected(items)) {
                sel = sel.filter(function(p) { return items.indexOf(p) === -1; });
            } else {
                for (let i = 0; i < items.length; i++)
                    if (sel.indexOf(items[i]) === -1) sel.push(items[i]);
            }
            win.wallSelection = sel;
            win.saveRotation();
        }
        function selectAllWalls() {
            win.wallSelection = win.wallList.slice();
            win.saveRotation();
        }

        // ---------------- Processes ----------------
        Process {
            id: themeCat
            command: ["cat", Quickshell.env("HOME") + "/.cache/quickshell-widget-theme"]
            running: true
            stdout: StdioCollector { onStreamFinished: { let v = text.trim(); if (v === "glass" || v === "retro") win.widgetTheme = v; } }
        }
        Process {
            id: paletteProc
            command: ["cat", Quickshell.env("HOME") + "/.config/quickshell/theme/Theme.qml"]
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    function grab(name, dflt) {
                        let m = text.match(new RegExp('property (?:color|string) ' + name + ':([^\\n]+)'));
                        if (!m) return dflt;
                        let q = m[1].match(/"([^"]+)"/g);
                        return q && q.length ? q[q.length - 1].replace(/"/g, '') : dflt;
                    }
                    theme.blue = grab('blue', theme.blue);
                    theme.blueLight = grab('blueLight', theme.blueLight);
                    theme.textDim = grab('textDim', theme.textDim);
                    theme.fontFamily = grab('fontFamily', theme.fontFamily);
                }
            }
        }
        Process {
            id: colorCat
            command: ["cat", Quickshell.env("HOME") + "/.cache/quickshell-widget-color-mode"]
            running: true
            stdout: StdioCollector { onStreamFinished: { let v = text.trim(); if (v === "dark" || v === "light") win.widgetColorMode = v; } }
        }
        Process {
            id: themeStateProc
            command: ["sh", "-c", "qs ipc call theme getTheme; qs ipc call theme getColorMode"]
            stdout: StdioCollector {
                onStreamFinished: {
                    let l = text.trim().split("\n");
                    if (l[0] === "glass" || l[0] === "retro") win.widgetTheme = l[0];
                    if (l[1] === "dark" || l[1] === "light") win.widgetColorMode = l[1];
                }
            }
        }
        Timer {
            interval: 1500
            repeat: true
            running: win.currentPage === "appearance"
            triggeredOnStart: true
            onTriggered: themeStateProc.running = true
        }
        Process {
            id: wallListProc
            command: [Paths.bin + "hypr-wallpaper", "list"]
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    let out = [];
                    let lines = text.trim().split("\n");
                    for (let i = 0; i < lines.length; i++) {
                        let p = lines[i].trim();
                        if (p.length > 0) out.push(p);
                    }
                    win.wallList = out;
                    win.rebuildWallSections(out);
                }
            }
        }
        Process {
            id: currentWallProc
            command: ["sh", "-c", "grep -m1 'path\\s*=' ~/.config/hypr/hyprpaper.conf 2>/dev/null | sed 's/.*=\\s*//'"]
            running: true
            stdout: StdioCollector { onStreamFinished: win.currentWall = text.trim() }
        }
        Process {
            id: dispStatusProc
            command: [Paths.bin + "hypr-display-manager", "--status"]
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        let d = JSON.parse(text.trim());
                        win.hasExternal = !!d.connected;
                        if (d.primary && d.primary.name) win.primaryName = d.primary.name;
                        if (d.external) {
                            win.externalName = d.external.name || "HDMI-A-1";
                            win.externalDesc = d.external.model || d.external.name || "External Monitor";
                        }
                        if (d.position) win.currentPosition = d.position;
                    } catch(e) {}
                }
            }
        }
        Process { id: applyDispProc }
        Process {
            id: dndCat
            command: [Paths.bin + "hypr-dnd", "status"]
            running: true
            stdout: StdioCollector { onStreamFinished: win.dndOn = (text.trim() === "on") }
        }
        Process {
            id: nightStatusProc
            command: [Paths.bin + "hypr-night-mode", "status"]
            running: true
            stdout: StdioCollector { onStreamFinished: win.nightOn = (text.trim() === "on") }
        }
        Process {
            id: nightTempProc
            command: [Paths.bin + "hypr-night-mode", "temp"]
            running: true
            stdout: StdioCollector { onStreamFinished: { let v = parseInt(text.trim(), 10); if (!isNaN(v)) win.nightTemp = v; } }
        }
        Process { id: saveRotProc }
        Process {
            id: idleLockCheckProc
            command: ["sh", "-c", "pgrep -x hypridle >/dev/null && echo 1 || echo 0"]
            running: true
            stdout: StdioCollector { onStreamFinished: win.idleLockOn = (text.trim() === "1") }
        }
        Process {
            id: lockClockLoadProc
            command: ["sh", "-c", "printf '%s|%s|%s|%s' \"$(cat ~/.cache/quickshell-lock-clock-mode 2>/dev/null || echo auto)\" \"$(cat ~/.cache/quickshell-lock-clock-style 2>/dev/null || echo tahoe)\" \"$(cat ~/.cache/quickshell-lock-clock-blur 2>/dev/null || echo on)\" \"$(cat ~/.cache/quickshell-widget-wallpaper-blur 2>/dev/null || echo on)\""]
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    let parts = text.trim().split("|");
                    if (parts.length >= 1 && (parts[0] === "auto" || parts[0] === "glass" || parts[0] === "retro")) win.lockClockMode = parts[0];
                    if (parts.length >= 2 && parts[1] !== "") win.glassClockStyle = parts[1];
                    if (parts.length >= 3 && (parts[2] === "on" || parts[2] === "off")) win.clockBgBlur = (parts[2] === "on");
                    if (parts.length >= 4) win.widgetWallpaperBlur = (parts[3] !== "off");
                }
            }
        }
        // User avatar (~/.face) — picked via zenity, copied so the lock screen
        // and this preview always read the same file.
        Process {
            id: avatarCheckProc
            command: ["sh", "-c", "test -f ~/.face && echo 1 || echo 0"]
            running: true
            stdout: StdioCollector { onStreamFinished: win.hasAvatar = (text.trim() === "1") }
        }
        Process {
            id: avatarPickProc
            command: ["zenity", "--file-selection", "--title=Choose user avatar", "--file-filter=Images | *.png *.jpg *.jpeg *.webp *.PNG *.JPG *.JPEG *.WEBP"]
            stdout: StdioCollector {
                onStreamFinished: {
                    let p = text.trim();
                    if (p.length > 0) {
                        avatarCopyProc.command = ["cp", "--", p, Quickshell.env("HOME") + "/.face"];
                        avatarCopyProc.running = true;
                    }
                }
            }
        }
        Process {
            id: avatarCopyProc
            onRunningChanged: {
                if (!running && avatarCopyProc.command.length > 0) {
                    win.avatarVersion += 1;
                    avatarCheckProc.running = true;
                    win.flash("Avatar updated");
                }
            }
        }
        Process {
            id: avatarRemoveProc
            command: ["rm", "-f", Quickshell.env("HOME") + "/.face"]
            onRunningChanged: {
                if (!running) {
                    win.avatarVersion += 1;
                    avatarCheckProc.running = true;
                    win.flash("Avatar removed — monogram fallback active");
                }
            }
        }
        Process { id: pageSaveProc }
        Process {
            id: pageCat
            command: ["cat", Quickshell.env("HOME") + "/.cache/quickshell-settings-page"]
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    let v = text.trim();
                    for (let i = 0; i < win.navItems.length; i++)
                        if (win.navItems[i].id === v) { win.currentPage = v; return; }
                }
            }
        }
        Process {
            id: rotCat
            command: ["sh", "-c", "cat ~/.local/state/wallpaper-rotation.json 2>/dev/null || cat ~/.local/state/wallpaper-rotation.json.bak 2>/dev/null"]
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        let d = JSON.parse(text.trim());
                        win.slideEnabled = !!d.enabled;
                        if (d.interval_min) win.slideMins = Math.max(1, parseInt(d.interval_min, 10) || 15);
                        if (Array.isArray(d.list)) win.wallSelection = d.list;
                    } catch(e) {}
                }
            }
        }
        Process {
            id: sysInfoProc
            // Tagged fields — bare `hostname` doesn't exist on this box (use uname -n)
            command: ["sh", "-c", "echo \"H|$(uname -n)\"; echo \"K|$(uname -r)\"; echo \"M|$(cat /sys/class/dmi/id/product_name 2>/dev/null)\"; echo \"U|$(uptime -p 2>/dev/null | sed 's/^up //')\""]
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    let l = text.trim().split("\n");
                    for (let i = 0; i < l.length; i++) {
                        let sep = l[i].indexOf("|");
                        if (sep === -1) continue;
                        let tag = l[i].substring(0, sep);
                        let val = l[i].substring(sep + 1).trim();
                        if (val === "") continue;
                        if (tag === "H") win.hostName = val;
                        else if (tag === "K") win.kernelVer = "Linux " + val;
                        else if (tag === "M") win.deviceModel = val;
                        else if (tag === "U") win.uptimeStr = val;
                    }
                }
            }
        }
        Process {
            id: resProc
            running: true
            command: ["python3", "-c",
                "import time,shutil,json\n" +
                "def s():\n" +
                "    f=open('/proc/stat').readline().split()[1:]\n" +
                "    return sum(map(int,f)),int(f[3])\n" +
                "a=s();time.sleep(0.2);b=s()\n" +
                "cpu=round(100*(1-(b[1]-a[1])/(b[0]-a[0])))\n" +
                "m=open('/proc/meminfo').read().split()\n" +
                "mt=float(m[m.index('MemTotal:')+1]);ma=float(m[m.index('MemAvailable:')+1])\n" +
                "d=shutil.disk_usage('/')\n" +
                "print(json.dumps({'cpu':cpu,'mem':round(100*(1-ma/mt)),'disk':round(100*d.used/d.total),'memgb':round((mt-ma)/1048576,1),'memtot':round(mt/1048576,1),'diskfree':round(d.free/1073741824)}))"]
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        let d = JSON.parse(text.trim());
                        win.cpuPct = d.cpu; win.memPct = d.mem; win.diskPct = d.disk;
                        win.memText = d.memgb + " / " + d.memtot + " GB";
                        win.diskText = d.diskfree + " GB free";
                    } catch(e) {}
                }
            }
        }
        Timer {
            interval: 4000
            repeat: true
            running: true
            onTriggered: { resProc.running = false; resProc.running = true; }
        }
        Process {
            id: powerProc
            command: ["powerprofilesctl", "get"]
            running: true
            stdout: StdioCollector { onStreamFinished: { let v = text.trim(); if (v) win.powerProfile = v; } }
        }
        Process { id: setPowerProc }
        Process {
            id: updatesProc
            command: ["sh", "-c", "checkupdates 2>/dev/null | wc -l"]
            running: true
            stdout: StdioCollector { onStreamFinished: { let v = parseInt(text.trim(), 10); win.updatesPending = isNaN(v) ? -1 : v; } }
        }

        // ---------------- Inline components ----------------
        component GlassSwitch: Rectangle {
            property bool checked: false
            signal toggled(bool on)
            width: 54; height: 32; radius: 16
            color: checked
                ? (win.isRetro ? "#2d6cb5" : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.88))
                : (win.isLight ? Qt.rgba(0, 0, 0, 0.14) : Qt.rgba(1, 1, 1, 0.14))
            border.color: checked ? Qt.rgba(1, 1, 1, 0.42) : (win.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.18))
            border.width: 1
            Behavior on color { ColorAnimation { duration: 160 } }
            Rectangle {
                width: 24; height: 24; radius: 12
                y: 4
                x: checked ? parent.width - width - 4 : 4
                color: "#ffffff"
                border.color: Qt.rgba(0, 0, 0, 0.12)
                border.width: 1
                Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.toggled(!parent.checked) }
        }

        component ActionBtn: Rectangle {
            property string label: "Open"
            property string glyph: ""
            signal activated()
            width: btnRow.implicitWidth + 26; height: 32; radius: win.isRetro ? 8 : 16
            gradient: Gradient {
                GradientStop { position: 0.0; color: btnMa.containsMouse ? Qt.rgba(1, 1, 1, win.isLight ? 0.85 : 0.16) : Qt.rgba(1, 1, 1, win.isLight ? 0.72 : 0.10) }
                GradientStop { position: 1.0; color: btnMa.containsMouse ? Qt.rgba(1, 1, 1, win.isLight ? 0.65 : 0.09) : Qt.rgba(1, 1, 1, win.isLight ? 0.50 : 0.04) }
            }
            border.color: win.cardBorder()
            border.width: 1
            Row {
                id: btnRow
                anchors.centerIn: parent
                spacing: 7
                Text { visible: glyph !== ""; text: glyph; color: win.textMain(); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                Text { text: label; color: win.textMain(); font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea { id: btnMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.activated() }
        }

        component SettingRow: Rectangle {
            property string title: ""
            property string sub: ""
            default property alias content: rowContent.data
            Layout.fillWidth: true
            height: 62
            radius: win.isRetro ? 10 : 15
            color: win.cardBg()
            border.color: win.cardBorder()
            border.width: 1
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 12
                Column {
                    Layout.fillWidth: true
                    spacing: 2
                    Text { text: title; color: (win.isRetro && win.isLight) ? "#0f172a" : win.textMain(); font.family: theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold }
                    Text { visible: sub !== ""; text: sub; color: win.textMuted(); font.family: theme.fontFamily; font.pixelSize: 11 }
                }
                RowLayout { id: rowContent; spacing: 8 }
            }
        }

        component PageHeader: Column {
            property string title: ""
            property string sub: ""
            property color titleColor: win.textMain()
            spacing: 3
            Text { text: title; color: titleColor; font.family: theme.fontFamily; font.pixelSize: 23; font.weight: Font.Bold }
            Text { visible: sub !== ""; text: sub; color: win.textMuted(); font.family: theme.fontFamily; font.pixelSize: 12 }
        }

        component MeterBar: Item {
            property string label: ""
            property string valueText: ""
            property int pct: 0
            property color barColor: theme.blue
            Layout.fillWidth: true
            height: 36
            Column {
                anchors.fill: parent
                spacing: 6
                RowLayout {
                    width: parent.width
                    Text { text: label; color: theme.textDim; font.family: theme.fontFamily; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.1 }
                    Item { Layout.fillWidth: true }
                    Text { Layout.alignment: Qt.AlignRight; text: valueText; color: win.isLight ? "#334155" : "#e2e8f0"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.weight: Font.Bold }
                }
                Rectangle {
                    width: parent.width
                    height: 7
                    radius: 3.5
                    color: win.surfColor(0.08)
                    Rectangle {
                        width: Math.max(7, parent.width * Math.min(100, Math.max(0, pct)) / 100)
                        height: parent.height
                        radius: 3.5
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: barColor }
                            GradientStop { position: 1.0; color: Qt.rgba(barColor.r, barColor.g, barColor.b, 0.55) }
                        }
                        Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }

        component SectionLabel: Row {
            id: secLbl
            property string text: ""
            spacing: 8
            Text { text: secLbl.text; color: theme.textDim; font.family: theme.fontFamily; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.4 }
            Rectangle { height: 1; width: 60; color: win.surfColor(0.08); anchors.verticalCenter: parent.verticalCenter }
        }

        // ============================= UI =============================
        Rectangle {
            anchors.fill: parent
            radius: win.isRetro ? 10 : 18
            color: (win.isLight && !win.isRetro) ? Qt.rgba(0.92, 0.94, 0.97, 0.86) : Qt.rgba(0.032, 0.036, 0.042, 0.88)
            border.color: win.isRetro ? Qt.rgba(1, 1, 1, 0.16) : (win.isLight ? Qt.rgba(1, 1, 1, 0.65) : Qt.rgba(1, 1, 1, 0.16))
            border.width: 1
            clip: true

            // Liquid Glass translucent gradient overlay
            Rectangle {
                visible: !win.isRetro
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: win.isLight ? Qt.rgba(1, 1, 1, 0.45) : Qt.rgba(1, 1, 1, 0.07) }
                    GradientStop { position: 0.35; color: win.isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.18) : Qt.rgba(1, 1, 1, 0.02) }
                    GradientStop { position: 1.0; color: win.isLight ? Qt.rgba(0.85, 0.89, 0.95, 0.25) : Qt.rgba(0, 0, 0, 0.22) }
                }
            }

            // Retro brushed-metal backing when the global theme is retro — neutral graphite
            Rectangle {
                visible: win.isRetro
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: win.isLight ? "#e6ecf3" : "#1f2124" }
                    GradientStop { position: 0.5; color: win.isLight ? "#d9e1ec" : "#121417" }
                    GradientStop { position: 1.0; color: win.isLight ? "#cbd5e3" : "#08090b" }
                }
            }

            // Glass top specular hairline
            Rectangle {
                visible: !win.isRetro
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, win.isLight ? 0.85 : 0.32) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // -------------------- Sidebar --------------------
                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 240
                    color: win.isRetro
                        ? (win.isLight ? Qt.rgba(0, 0, 0, 0.04) : Qt.rgba(0, 0, 0, 0.22))
                        : (win.isLight ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(0, 0, 0, 0.18))

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 5

                        Row {
                            spacing: 10
                            Layout.bottomMargin: 14

                            Rectangle {
                                width: 36; height: 36; radius: win.isRetro ? 8 : 11
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: win.isRetro ? "#4b7fb5" : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.90) }
                                    GradientStop { position: 1.0; color: win.isRetro ? "#244970" : Qt.rgba(theme.blue.r * 0.55, theme.blue.g * 0.55, theme.blue.b * 0.65, 0.90) }
                                }
                                border.color: Qt.rgba(1, 1, 1, 0.28)
                                border.width: 1
                                Text { anchors.centerIn: parent; text: "󰒓"; color: "#fff"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18 }
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Text { text: "Settings"; color: (win.isRetro && win.isLight) ? "#0f172a" : win.textMain(); font.family: theme.fontFamily; font.pixelSize: 17; font.weight: Font.Bold }
                                Text { text: win.isRetro ? "Retro Control" : "Liquid Glass"; color: win.textMuted(); font.family: theme.fontFamily; font.pixelSize: 10 }
                            }
                        }

                        Repeater {
                            model: win.navItems
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isSel: win.currentPage === modelData.id
                                Layout.fillWidth: true
                                height: 42
                                radius: win.isRetro ? 8 : 11
                                color: isSel
                                    ? (win.isRetro
                                        ? "#2d6cb5"
                                        : (win.isLight ? Qt.rgba(1, 1, 1, 0.65) : Qt.rgba(1, 1, 1, 0.13)))
                                    : (navMa.containsMouse ? win.surfColor(0.06) : "transparent")
                                border.color: isSel ? (win.isLight && !win.isRetro ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.18)) : "transparent"
                                border.width: isSel ? 1 : 0

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    spacing: 10

                                    Rectangle {
                                        width: 26; height: 26; radius: 7
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: (win.isRetro && isSel) ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(modelData.color.r, modelData.color.g, modelData.color.b, 0.20)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.icon
                                            color: (win.isRetro && isSel) ? "#ffffff" : modelData.color
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 14
                                        }
                                    }
                                    Text {
                                        text: modelData.label
                                        color: isSel
                                            ? ((win.isLight && !win.isRetro) ? "#0f172a" : "#ffffff")
                                            : ((win.isLight && !win.isRetro) ? "#334155" : (win.isRetro && win.isLight ? "#1e293b" : "#cbd5e1"))
                                        font.family: theme.fontFamily
                                        font.pixelSize: 13
                                        font.weight: isSel ? Font.Bold : Font.Medium
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: navMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.currentPage = modelData.id
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Rectangle {
                            visible: win.statusMsg !== ""
                            Layout.fillWidth: true
                            height: 30
                            radius: win.isRetro ? 7 : 15
                            color: Qt.rgba(0.29, 0.87, 0.50, 0.12)
                            border.color: Qt.rgba(0.29, 0.87, 0.50, 0.30)
                            border.width: 1
                            Layout.bottomMargin: 2
                            Text {
                                anchors.centerIn: parent
                                text: win.statusMsg
                                color: "#4ade80"
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                // Divider
                Rectangle { Layout.fillHeight: true; width: 1; color: win.surfColor(0.07) }

                // -------------------- Content --------------------
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    StackLayout {
                        anchors.fill: parent
                        anchors.margins: 26
                        currentIndex: {
                            for (let i = 0; i < win.navItems.length; i++)
                                if (win.navItems[i].id === win.currentPage) return i;
                            return 0;
                        }

                        // ================= Appearance =================
                        ColumnLayout {
                            spacing: 14

                            PageHeader { title: "Appearance"; sub: "Skin and color mode of the desktop" }

                            Repeater {
                                model: ["skin", "mode"]
                                delegate: SettingRow {
                                    id: appRow
                                    required property string modelData
                                    readonly property bool isSkin: modelData === "skin"
                                    readonly property bool usable: isSkin || win.isRetro
                                    readonly property string current: isSkin ? win.widgetTheme : (win.isRetro ? win.widgetColorMode : "dark")
                                    title: isSkin ? "Skin" : "Mode"
                                    sub: isSkin ? "Look of the whole desktop" : (win.isRetro ? "Light or dark surfaces" : "Glass is dark only")

                                    // Segmented control
                                    Rectangle {
                                        implicitWidth: segments.width
                                        implicitHeight: 28
                                        radius: win.isRetro ? 6 : 9.5
                                        color: win.isRetro ? "transparent" : win.surfColor(0.08)
                                        opacity: appRow.usable ? 1.0 : 0.45

                                        Row {
                                            id: segments
                                            Repeater {
                                                model: appRow.isSkin
                                                    ? [{ id: "retro", label: "Retro" }, { id: "glass", label: "Glass" }]
                                                    : [{ id: "light", label: "Light" }, { id: "dark", label: "Dark" }]
                                                delegate: Rectangle {
                                                    id: seg
                                                    required property var modelData
                                                    required property int index
                                                    readonly property bool isSel: appRow.current === modelData.id
                                                    readonly property real endRadius: win.isRetro ? 6 : 9.5
                                                    width: 76; height: 28
                                                    topLeftRadius: index === 0 ? endRadius : 0
                                                    bottomLeftRadius: index === 0 ? endRadius : 0
                                                    topRightRadius: index === 1 ? endRadius : 0
                                                    bottomRightRadius: index === 1 ? endRadius : 0
                                                    color: isSel ? Qt.rgba(1, 1, 1, 0.22) : "transparent"
                                                    gradient: win.isRetro ? retroGloss : null

                                                    Gradient {
                                                        id: retroGloss
                                                        GradientStop { position: 0.0; color: seg.isSel ? "#4a73a8" : (win.isLight ? "#ffffff" : "#3a4657") }
                                                        GradientStop { position: 0.49; color: seg.isSel ? "#355a8c" : (win.isLight ? "#eef1f6" : "#2a3546") }
                                                        GradientStop { position: 0.5; color: seg.isSel ? "#294975" : (win.isLight ? "#e2e6ec" : "#212b3a") }
                                                        GradientStop { position: 1.0; color: seg.isSel ? "#325585" : (win.isLight ? "#d6dde8" : "#1b2432") }
                                                    }
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: seg.modelData.label
                                                        color: seg.isSel ? "#ffffff" : (win.isRetro ? (win.isLight ? "#0f172a" : "#cbd5e1") : win.textMuted())
                                                        font.family: theme.fontFamily
                                                        font.pixelSize: 11
                                                        font.weight: Font.Bold
                                                    }
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        enabled: appRow.usable
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (appRow.isSkin) win.applyTheme(seg.modelData.id);
                                                            else win.applyColorMode(seg.modelData.id);
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Frame and divider
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: parent.radius
                                            color: "transparent"
                                            border.width: 1
                                            border.color: win.isRetro ? (win.isLight ? "#8d9bb0" : "#0f1722") : win.cardBorder()
                                        }
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 1
                                            height: parent.height
                                            color: win.isRetro ? (win.isLight ? "#8d9bb0" : "#0f1722") : win.cardBorder()
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // ================= Wallpaper =================
                        ColumnLayout {
                            spacing: 14

                            RowLayout {
                                Layout.fillWidth: true
                                PageHeader {
                                    title: "Wallpaper"
                                    sub: win.slideEnabled ? "Slideshow on — tap thumbnails to add/remove them" : "Click to apply — accents are extracted automatically"
                                    Layout.fillWidth: true
                                }
                                ActionBtn {
                                    label: "Random"
                                    glyph: "󰒝"
                                    Layout.alignment: Qt.AlignVCenter
                                    onActivated: win.randomWall()
                                }
                            }

                            // Slideshow controls
                            Rectangle {
                                Layout.fillWidth: true
                                height: 52
                                radius: win.isRetro ? 10 : 15
                                color: win.cardBg()
                                border.color: win.slideEnabled ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.45) : win.cardBorder()
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 14
                                    spacing: 10

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Slideshow"
                                        color: (win.isRetro && win.isLight) ? "#0f172a" : win.textMain()
                                        font.family: theme.fontFamily
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }

                                    // Interval chips + custom minutes input (visible while enabled)
                                    Row {
                                        visible: win.slideEnabled
                                        spacing: 4
                                        Layout.alignment: Qt.AlignVCenter

                                        Repeater {
                                            model: [
                                                { label: "10m", v: 10 }, { label: "15m", v: 15 },
                                                { label: "30m", v: 30 }, { label: "1h", v: 60 },
                                                { label: "3h", v: 180 }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool isSel: win.slideMins === modelData.v
                                                width: 32; height: 22; radius: win.isRetro ? 6 : 11
                                                color: isSel ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.65) : win.surfColor(0.08)
                                                border.color: isSel ? Qt.rgba(1, 1, 1, 0.28) : "transparent"
                                                border.width: 1
                                                Text { anchors.centerIn: parent; text: modelData.label; color: isSel ? "#ffffff" : win.textMuted(); font.family: theme.fontFamily; font.pixelSize: 9; font.weight: Font.Bold }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.slideMins = modelData.v; win.saveRotation(); } }
                                            }
                                        }

                                        // Custom minutes stepper + input
                                        Rectangle {
                                            width: 82; height: 22; radius: win.isRetro ? 6 : 11
                                            color: win.surfColor(0.08)
                                            border.color: customMinInput.activeFocus ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.65) : win.cardBorder()
                                            border.width: 1

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 4
                                                anchors.rightMargin: 4
                                                spacing: 2

                                                Text {
                                                    text: "−"
                                                    color: win.textMuted()
                                                    font.pixelSize: 11
                                                    font.weight: Font.Bold
                                                    Layout.preferredWidth: 14
                                                    horizontalAlignment: Text.AlignHCenter
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            win.slideMins = Math.max(1, win.slideMins - 5);
                                                            win.saveRotation();
                                                        }
                                                    }
                                                }

                                                TextInput {
                                                    id: customMinInput
                                                    Layout.fillWidth: true
                                                    text: String(win.slideMins)
                                                    color: win.textMain()
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 10
                                                    font.weight: Font.Bold
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    validator: IntValidator { bottom: 1; top: 1440 }
                                                    selectByMouse: true
                                                    function commitMins() {
                                                        let v = parseInt(text, 10);
                                                        if (!isNaN(v) && v >= 1) {
                                                            win.slideMins = v;
                                                            win.saveRotation();
                                                        } else {
                                                            text = String(win.slideMins);
                                                        }
                                                    }
                                                    onAccepted: { commitMins(); focus = false; }
                                                    onActiveFocusChanged: { if (!activeFocus) commitMins(); }
                                                }

                                                Text {
                                                    text: "m"
                                                    color: win.textMuted()
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: 9
                                                }

                                                Text {
                                                    text: "+"
                                                    color: win.textMuted()
                                                    font.pixelSize: 11
                                                    font.weight: Font.Bold
                                                    Layout.preferredWidth: 14
                                                    horizontalAlignment: Text.AlignHCenter
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            win.slideMins = Math.min(1440, win.slideMins + 5);
                                                            win.saveRotation();
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        visible: win.slideEnabled
                                        text: "All"
                                        color: theme.textDim
                                        font.family: theme.fontFamily
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                        Layout.alignment: Qt.AlignVCenter
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.selectAllWalls() }
                                    }

                                    Text {
                                        visible: win.slideEnabled && win.wallSelection.length > 0
                                        text: "Clear"
                                        color: theme.textDim
                                        font.family: theme.fontFamily
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                        Layout.alignment: Qt.AlignVCenter
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.wallSelection = []; win.saveRotation(); } }
                                    }

                                    GlassSwitch {
                                        checked: win.slideEnabled
                                        Layout.alignment: Qt.AlignVCenter
                                        onToggled: (on) => win.setSlide(on)
                                    }
                                }
                            }

                            // Wallpapers grouped by folder — one header + grid per section
                            Flickable {
                                id: wallFlick
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                contentWidth: width
                                contentHeight: wallSectionsCol.height
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                Column {
                                    id: wallSectionsCol
                                    width: wallFlick.width
                                    spacing: 18

                                    Repeater {
                                        model: win.wallSections

                                        delegate: Column {
                                            required property var modelData
                                            width: wallSectionsCol.width
                                            spacing: 9

                                            // Folder header: icon + name + count
                                            Row {
                                                spacing: 8
                                                Rectangle {
                                                    width: 22; height: 22; radius: 6
                                                    color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.16)
                                                    Text { anchors.centerIn: parent; text: "󰉏"; color: theme.blueLight; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                                                }
                                                Text {
                                                    text: modelData.name
                                                    color: win.textMain()
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: 13
                                                    font.weight: Font.Bold
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                                Text {
                                                    text: modelData.items.length + (modelData.items.length === 1 ? " image" : " images")
                                                    color: win.textMuted()
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: 10
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                // Whole-folder select chip (slideshow mode)
                                                Rectangle {
                                                    visible: win.slideEnabled
                                                    readonly property bool allIn: win.sectionAllSelected(modelData.items)
                                                    width: secSelAllLbl.implicitWidth + 16
                                                    height: 24
                                                    radius: 12
                                                    color: allIn ? Qt.rgba(0.29, 0.87, 0.50, 0.16) : win.surfColor(0.08)
                                                    border.color: allIn ? Qt.rgba(0.29, 0.87, 0.50, 0.45) : win.cardBorder()
                                                    border.width: 1
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    Text { id: secSelAllLbl; anchors.centerIn: parent; text: parent.allIn ? "󰄬 All" : "Select all"; color: parent.allIn ? "#4ade80" : win.textMuted(); font.family: theme.fontFamily; font.pixelSize: 9; font.weight: Font.Bold }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.toggleSectionSelection(modelData.items) }
                                                }
                                            }

                                            Grid {
                                                id: secGrid
                                                width: parent.width
                                                readonly property int cols: Math.max(4, Math.floor(width / 190))
                                                readonly property real cellW: Math.floor((width - (cols - 1) * 10) / cols)
                                                columns: cols
                                                columnSpacing: 10
                                                rowSpacing: 10

                                                Repeater {
                                                    model: modelData.items

                                                    delegate: Item {
                                                        required property string modelData
                                                        width: secGrid.cellW
                                                        height: Math.floor(secGrid.cellW * 0.62)
                                                        readonly property string wallPath: modelData
                                                        readonly property bool isCurrent: wallPath === win.currentWall || (win.currentWall !== "" && wallPath.indexOf(win.currentWall) !== -1)
                                                        readonly property bool isSelected: win.slideEnabled && win.wallSelection.indexOf(wallPath) !== -1

                                                        Rectangle {
                                                            anchors.fill: parent
                                                            radius: 12
                                                            color: "#101214"
                                                            border.color: parent.isCurrent ? theme.blue : (parent.isSelected ? "#4ade80" : Qt.rgba(1, 1, 1, 0.08))
                                                            border.width: (parent.isCurrent || parent.isSelected) ? 2 : 1
                                                            clip: true

                                                            Image {
                                                                anchors.fill: parent
                                                                source: "file://" + parent.parent.wallPath
                                                                fillMode: Image.PreserveAspectCrop
                                                                asynchronous: true
                                                                sourceSize: Qt.size(300, 190)
                                                                opacity: 0.92
                                                            }

                                                            Rectangle {
                                                                anchors.fill: parent
                                                                color: thumbMa.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                                                            }

                                                            // "In rotation" check (slideshow mode)
                                                            Rectangle {
                                                                visible: parent.parent.isSelected
                                                                anchors.left: parent.left
                                                                anchors.top: parent.top
                                                                anchors.margins: 7
                                                                width: 20; height: 20; radius: 10
                                                                color: "#16a34a"
                                                                Text { anchors.centerIn: parent; text: "󰄬"; color: "#fff"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                                            }

                                                            Rectangle {
                                                                visible: parent.parent.isCurrent
                                                                anchors.right: parent.right
                                                                anchors.top: parent.top
                                                                anchors.margins: 7
                                                                width: 20; height: 20; radius: 10
                                                                color: theme.blue
                                                                Text { anchors.centerIn: parent; text: "󰄬"; color: "#fff"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                                            }
                                                        }

                                                        MouseArea {
                                                            id: thumbMa
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: win.slideEnabled ? win.toggleWallSelection(parent.wallPath) : win.applyWall(parent.wallPath)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ================= Displays =================
                        ColumnLayout {
                            spacing: 14

                            PageHeader { title: "Displays"; sub: "External monitor arrangement" }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 86
                                radius: 15
                                color: win.surfColor(0.045)
                                border.color: win.surfColor(0.08)
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 14

                                    Rectangle {
                                        width: 48; height: 48; radius: 12
                                        color: win.hasExternal ? Qt.rgba(56/255, 189/255, 248/255, 0.16) : win.surfColor(0.05)
                                        border.color: win.hasExternal ? "#38bdf8" : "#334155"
                                        border.width: 1
                                        Text { anchors.centerIn: parent; text: win.hasExternal ? "󰍺" : "󰍹"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 22; color: win.hasExternal ? "#38bdf8" : "#94a3b8" }
                                    }
                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 3
                                        Text { text: win.hasExternal ? win.externalDesc : "Built-in Display Only"; color: win.textMain(); font.family: theme.fontFamily; font.pixelSize: 14; font.weight: Font.Bold }
                                        Text {
                                            text: win.hasExternal ? (win.primaryName + "  +  " + win.externalName + "  (" + win.currentPosition.toUpperCase() + ")") : (win.primaryName + " active • connect HDMI/USB-C")
                                            color: theme.textDim; font.family: theme.fontFamily; font.pixelSize: 11
                                        }
                                    }
                                    ActionBtn { label: "Refresh"; glyph: "󰑐"; onActivated: { dispStatusProc.running = false; dispStatusProc.running = true; } }
                                }
                            }

                            SectionLabel { text: "EXTERNAL MONITOR POSITION" }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 3
                                columnSpacing: 10
                                rowSpacing: 10

                                Repeater {
                                    model: win.layouts
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isActive: win.currentPosition === modelData.id
                                        Layout.fillWidth: true
                                        height: 54
                                        radius: 12
                                        color: isActive ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.22) : (posMa.containsMouse ? win.surfColor(0.08) : win.surfColor(0.045))
                                        border.color: isActive ? theme.blue : win.surfColor(0.09)
                                        border.width: 1

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 9
                                            Text { text: modelData.glyph; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 17; color: isActive ? theme.blueLight : "#cbd5e1"; anchors.verticalCenter: parent.verticalCenter }
                                            Text { text: modelData.label; color: isActive ? "#ffffff" : "#cbd5e1"; font.family: theme.fontFamily; font.pixelSize: 13; font.weight: isActive ? Font.Bold : Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                                        }
                                        MouseArea { id: posMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.applyPosition(modelData.id) }
                                    }
                                }
                            }

                            SettingRow {
                                title: "Laptop Standby Clock"
                                sub: "Show lockscreen clock on laptop while watching on external monitor"
                                ActionBtn {
                                    label: "Activate"
                                    glyph: "󰍹"
                                    onActivated: {
                                        Quickshell.execDetached(["qs", "ipc", "call", "standby", "activate"]);
                                        win.flash("Laptop standby clock active");
                                    }
                                }
                            }

                            SettingRow {
                                title: "Lock Screen Blur"
                                sub: "Blur the wallpaper or cover art behind the password field"
                                GlassSwitch {
                                    checked: win.clockBgBlur
                                    onToggled: (on) => win.setClockBgBlur(on)
                                }
                            }

                            SettingRow {
                                title: "Widget Wallpaper Blur"
                                sub: "Blur the wallpaper on workspaces that have widgets"
                                GlassSwitch {
                                    checked: win.widgetWallpaperBlur
                                    onToggled: (on) => win.setWidgetWallpaperBlur(on)
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // ================= Sound & Alerts =================
                        ColumnLayout {
                            spacing: 14

                            PageHeader { title: "Sound & Alerts"; sub: "Per-category alert tones with fallback inheritance" }

                            SettingRow {
                                title: "Sound & Alert Preferences"
                                sub: "Battery, calendar categories, notifications and more"
                                ActionBtn { label: "Open"; glyph: "󰂞"; onActivated: Quickshell.execDetached([Paths.bin + "notif-sounds"]) }
                            }
                            SettingRow {
                                title: "Do Not Disturb"
                                sub: "Silences social & non-essential notifications"
                                GlassSwitch { checked: win.dndOn; onToggled: (on) => win.setDnd(on) }
                            }
                            SettingRow {
                                title: "Night Light"
                                sub: win.nightOn ? "Warming the display at " + win.nightTemp + "K" : "Warm the display after dark"
                                Row {
                                    visible: win.nightOn
                                    spacing: 5
                                    Layout.alignment: Qt.AlignVCenter
                                    Repeater {
                                        model: [3000, 4200, 5500, 6500]
                                        delegate: Rectangle {
                                            required property int modelData
                                            readonly property bool isSel: Math.abs(win.nightTemp - modelData) < 150
                                            width: 46; height: 24; radius: win.isRetro ? 6 : 12
                                            color: isSel ? Qt.rgba(0.96, 0.62, 0.04, 0.55) : win.surfColor(0.08)
                                            border.color: isSel ? Qt.rgba(1, 1, 1, 0.28) : "transparent"
                                            border.width: 1
                                            Text { anchors.centerIn: parent; text: modelData / 1000.0 + "K"; color: isSel ? "#ffffff" : win.textMuted(); font.family: theme.fontFamily; font.pixelSize: 9; font.weight: Font.Bold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.setNightTemp(modelData) }
                                        }
                                    }
                                }
                                GlassSwitch { checked: win.nightOn; onToggled: (on) => win.setNight(on) }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // ================= System =================
                        Flickable {
                            id: sysFlick
                            contentWidth: width
                            contentHeight: sysCol.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: sysCol
                            width: sysFlick.width
                            spacing: 14

                            PageHeader { title: "System"; sub: "Device info & lockscreen customization"; Layout.fillWidth: true }

                            // Device info card
                            Rectangle {
                                Layout.fillWidth: true
                                height: 70
                                radius: win.isRetro ? 10 : 14
                                color: win.cardBg()
                                border.color: win.cardBorder()
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 12

                                    Rectangle {
                                        width: 40; height: 40; radius: win.isRetro ? 8 : 11
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: win.isRetro ? "#4b7fb5" : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.85) }
                                            GradientStop { position: 1.0; color: win.isRetro ? "#244970" : Qt.rgba(theme.blue.r * 0.5, theme.blue.g * 0.5, theme.blue.b * 0.6, 0.85) }
                                        }
                                        Text { anchors.centerIn: parent; text: "󰌢"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 19; color: "#fff" }
                                    }
                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { text: win.deviceModel; color: win.textMain(); font.family: theme.fontFamily; font.pixelSize: 13; font.weight: Font.Bold }
                                        Text { text: win.hostName + "  •  " + win.kernelVer; color: win.textMuted(); font.family: theme.fontFamily; font.pixelSize: 10 }
                                    }
                                    Column {
                                        spacing: 2
                                        Layout.alignment: Qt.AlignRight
                                        Text { text: "UPTIME"; color: win.textMuted(); font.family: theme.fontFamily; font.pixelSize: 8; font.weight: Font.Bold; font.letterSpacing: 1.2; horizontalAlignment: Text.AlignRight; anchors.right: parent.right }
                                        Text { text: win.uptimeStr; color: win.textMain(); font.family: theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold; anchors.right: parent.right }
                                    }
                                }
                            }

                            // Live resource meters (resProc refreshes every 4s)
                            Rectangle {
                                Layout.fillWidth: true
                                height: 152
                                radius: win.isRetro ? 10 : 15
                                color: win.cardBg()
                                border.color: win.cardBorder()
                                border.width: 1

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 10

                                    MeterBar { label: "CPU"; pct: win.cpuPct; valueText: win.cpuPct + "%"; barColor: theme.blue }
                                    MeterBar { label: "MEMORY"; pct: win.memPct; valueText: win.memText; barColor: "#a78bfa" }
                                    MeterBar { label: "DISK"; pct: win.diskPct; valueText: win.diskText; barColor: "#4ade80" }
                                }
                            }

                            SettingRow {
                                title: "Power Profile"
                                sub: "powerprofilesctl — CPU governor & battery life"
                                Row {
                                    spacing: 5
                                    Layout.alignment: Qt.AlignVCenter
                                    Repeater {
                                        model: [
                                            { id: "power-saver", label: "Saver" },
                                            { id: "balanced", label: "Balanced" },
                                            { id: "performance", label: "Performance" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool isSel: win.powerProfile === modelData.id
                                            width: pwrLbl.implicitWidth + 18; height: 26; radius: win.isRetro ? 6 : 13
                                            color: isSel ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.65) : win.surfColor(0.08)
                                            border.color: isSel ? Qt.rgba(1, 1, 1, 0.28) : "transparent"
                                            border.width: 1
                                            Text { id: pwrLbl; anchors.centerIn: parent; text: modelData.label; color: isSel ? "#fff" : win.textMuted(); font.family: theme.fontFamily; font.pixelSize: 10; font.weight: Font.Bold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.setPower(modelData.id) }
                                        }
                                    }
                                }
                            }

                            SettingRow {
                                title: "System Updates"
                                sub: win.updatesPending < 0 ? "Pending package updates unknown" : (win.updatesPending === 0 ? "System is up to date" : win.updatesPending + " packages pending")
                                ActionBtn { label: "Refresh"; glyph: "󰑐"; onActivated: win.refreshSystem() }
                            }

                            // Lock Screen Clock (independent of widget theme)
                            Rectangle {
                                Layout.fillWidth: true
                                height: win.lockClockMode === "retro" ? 56 : 94
                                radius: win.isRetro ? 10 : 14
                                color: win.cardBg()
                                border.color: win.cardBorder()
                                border.width: 1

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 8

                                    RowLayout {
                                        width: parent.width
                                        spacing: 8
                                        Text {
                                            Layout.fillWidth: true
                                            text: "LOCK SCREEN CLOCK"
                                            color: win.textMuted()
                                            font.family: theme.fontFamily
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                            font.letterSpacing: 1.2
                                        }
                                        Row {
                                            spacing: 5
                                            Repeater {
                                                model: [
                                                    { id: "auto",  label: "Auto" },
                                                    { id: "glass", label: "Glass" },
                                                    { id: "retro", label: "Retro" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    readonly property bool isSel: win.lockClockMode === modelData.id
                                                    width: 46; height: 22; radius: win.isRetro ? 6 : 11
                                                    color: isSel ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.65) : win.surfColor(0.08)
                                                    border.color: isSel ? Qt.rgba(1, 1, 1, 0.28) : "transparent"
                                                    border.width: 1
                                                    Text { anchors.centerIn: parent; text: modelData.label; color: isSel ? "#fff" : win.textMuted(); font.family: theme.fontFamily; font.pixelSize: 10; font.weight: Font.Bold }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.applyLockClockMode(modelData.id) }
                                                }
                                            }
                                        }
                                    }

                                    Flow {
                                        visible: win.lockClockMode !== "retro"
                                        width: parent.width
                                        spacing: 5
                                        Repeater {
                                            model: [
                                                { id: "tahoe",        label: "Tahoe" },
                                                { id: "ios_bold",     label: "iOS Bold" },
                                                { id: "rounded",      label: "Rounded" },
                                                { id: "baloo",        label: "Baloo" },
                                                { id: "liberation",   label: "Liberation" },
                                                { id: "noto",         label: "Noto" },
                                                { id: "quicksand",    label: "Quicksand" },
                                                { id: "syncopate",    label: "Syncopate" },
                                                { id: "plex",         label: "Plex" },
                                                { id: "cascadia",     label: "Cascadia" },
                                                { id: "geist",        label: "Geist" },
                                                { id: "iosevka",      label: "Iosevka" },
                                                { id: "zed",          label: "Zed" },
                                                { id: "martian",      label: "Martian" },
                                                { id: "ios_thin",     label: "Thin" },
                                                { id: "tall",         label: "Tall" },
                                                { id: "freesans",     label: "Geometric" },
                                                { id: "serif",        label: "Serif" },
                                                { id: "serif_italic", label: "Italic" },
                                                { id: "serif_light",  label: "Classic" },
                                                { id: "outline",      label: "Outline" },
                                                { id: "rails",        label: "Rails" },
                                                { id: "mono",         label: "Mono" },
                                                { id: "fira",         label: "Code" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool isSel: win.glassClockStyle === modelData.id
                                                width: fontChipLbl.implicitWidth + 14; height: 22; radius: win.isRetro ? 6 : 11
                                                color: isSel ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.65) : win.surfColor(0.08)
                                                border.color: isSel ? Qt.rgba(1, 1, 1, 0.28) : "transparent"
                                                border.width: 1
                                                Text { id: fontChipLbl; anchors.centerIn: parent; text: modelData.label; color: isSel ? "#fff" : win.textMuted(); font.family: theme.fontFamily; font.pixelSize: 9; font.weight: Font.Bold }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.applyGlassClockStyle(modelData.id) }
                                            }
                                        }
                                    }
                                }
                            }

                            SettingRow {
                                title: "User Avatar"
                                sub: "Shown on the lock screen above the password field (~/.face)"

                                // Circular preview — image if ~/.face exists, monogram otherwise
                                Item {
                                    width: 34
                                    height: 34

                                    Rectangle {
                                        id: avatarPreviewCircle
                                        anchors.fill: parent
                                        radius: width / 2
                                        color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.18)
                                        border.color: win.cardBorder()
                                        border.width: 1
                                    }
                                    Image {
                                        anchors.fill: parent
                                        visible: win.hasAvatar
                                        source: win.hasAvatar ? "file://" + Quickshell.env("HOME") + "/.face?v=" + win.avatarVersion : ""
                                        fillMode: Image.PreserveAspectCrop
                                        cache: false
                                        layer.enabled: true
                                        layer.effect: OpacityMask {
                                            maskSource: Rectangle { width: 34; height: 34; radius: 17 }
                                        }
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: !win.hasAvatar
                                        text: "F"
                                        color: theme.blueLight
                                        font.family: theme.fontFamily
                                        font.pixelSize: 14
                                        font.weight: Font.Bold
                                    }
                                }
                                ActionBtn {
                                    label: "Choose…"
                                    glyph: ""
                                    onActivated: win.pickUserAvatar()
                                }
                                ActionBtn {
                                    visible: win.hasAvatar
                                    label: "Remove"
                                    glyph: ""
                                    onActivated: win.clearUserAvatar()
                                }
                            }

                            SettingRow {
                                title: "Auto-Lock on Idle"
                                sub: "Pause hypridle when watching media or presenting"
                                GlassSwitch {
                                    checked: win.idleLockOn
                                    onToggled: (on) => win.setIdleLock(on)
                                }
                            }

                            SettingRow {
                                title: "Quickshell"
                                sub: "Restart shell widgets"
                                ActionBtn {
                                    label: "Restart"
                                    glyph: "󰜉"
                                    onActivated: Quickshell.execDetached(["sh", "-c", "systemctl --user restart quickshell || (qs kill >/dev/null 2>&1; setsid -f qs >/dev/null 2>&1)"])
                                }
                            }
                        }
                        }
                    }
                }
            }
        }

        // Close on Escape (focused grabber)
        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Qt.quit()
        }
    }
}
