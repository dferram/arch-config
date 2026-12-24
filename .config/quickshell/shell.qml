import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Qt5Compat.GraphicalEffects
import "components"
import "theme"

ShellRoot {
    id: shell

    // Central OSD Event Broker for smooth cross-component synchronization
    QtObject {
        id: osdService
        property string osdType: "volume"
        property int level: 50
        property bool isMuted: false
        property string customText: ""
        signal triggered()

        function show(type, val, muted, text) {
            osdType = type;
            level = Math.max(0, Math.min(100, val !== undefined ? val : 50));
            isMuted = !!muted;
            customText = text || "";
            triggered();
        }
    }

    // Shared Multi-Screen Timer Service (persisted via hypr-reminders)
    QtObject {
        id: sharedTimerService
        property var timers: []
        property var recents: []
        property real currentNowMs: Date.now()

        readonly property var soundOptions: [
            { id: "alarm", label: "Alarm", path: "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga" },
            { id: "bell", label: "Bell", path: "/usr/share/sounds/freedesktop/stereo/bell.oga" },
            { id: "complete", label: "Complete", path: "/usr/share/sounds/freedesktop/stereo/complete.oga" },
            { id: "message", label: "Chime", path: "/usr/share/sounds/freedesktop/stereo/message-new-instant.oga" },
            { id: "f1", label: "F1 Radio", path: "/home/ferram/.local/share/sounds/f1.oga" },
            { id: "silent", label: "Stop Playing", path: "" }
        ]

        function getSoundLabel(soundId) {
            let k = (soundId || "alarm").toLowerCase();
            for (let i = 0; i < soundOptions.length; i++) {
                if (soundOptions[i].id === k) return soundOptions[i].label;
            }
            return "Alarm";
        }

        property string customTimerSoundPath: ""
        property bool hasCustomTimerSound: false

        function playSound(soundId) {
            let k = (soundId || "alarm").toLowerCase();
            if (k === "silent") return;
            let p = "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga";
            if (hasCustomTimerSound) {
                if (!customTimerSoundPath || customTimerSoundPath === "none") return;
                p = customTimerSoundPath;
            } else {
                for (let i = 0; i < soundOptions.length; i++) {
                    if (soundOptions[i].id === k) {
                        p = soundOptions[i].path;
                        break;
                    }
                }
            }
            if (!p) return;
            timerSoundProc.running = false;
            timerSoundProc.command = ["pw-play", p];
            timerSoundProc.running = true;
        }

        readonly property int runningCount: {
            let c = 0;
            for (let i = 0; i < timers.length; i++) {
                if (timers[i].running) c++;
            }
            return c;
        }

        readonly property int finishedCount: {
            let c = 0;
            for (let i = 0; i < timers.length; i++) {
                if (timers[i].finished) c++;
            }
            return c;
        }

        function getRemainingSec(t) {
            if (!t || t.finished) return 0;
            if (!t.running || !t.endEpochMs) return Math.max(0, Math.floor(t.remainingSec || 0));
            return Math.max(0, Math.ceil((t.endEpochMs - currentNowMs) / 1000));
        }

        readonly property string barBadgeText: {
            if (finishedCount > 0) return "Done";
            let minRem = -1;
            for (let i = 0; i < timers.length; i++) {
                let t = timers[i];
                if (t.running) {
                    let rem = getRemainingSec(t);
                    if (rem > 0 && (minRem < 0 || rem < minRem)) minRem = rem;
                }
            }
            if (minRem >= 0) return formatDuration(minRem);
            return "";
        }

        function formatDuration(sec) {
            let s = Math.max(0, Math.floor(sec));
            let h = Math.floor(s / 3600);
            let m = Math.floor((s % 3600) / 60);
            let r = s % 60;
            let rr = (r < 10 ? "0" : "") + r;
            if (h > 0) {
                let mm = (m < 10 ? "0" : "") + m;
                return h + ":" + mm + ":" + rr;
            }
            return m + ":" + rr;
        }

        function persist() {
            saveTimersProc.running = false;
            let payload = { timers: timers, recents: recents };
            saveTimersProc.command = ["/home/ferram/.local/bin/hypr-reminders", "timers-save", "--data", JSON.stringify(payload)];
            saveTimersProc.running = true;
        }

        function recordRecent(label, totalSec, soundId) {
            let cleanLabel = (label || "").trim() || "Timer";
            let sId = soundId || "alarm";
            let filtered = recents.filter(r => !(r.label === cleanLabel && r.totalSec === totalSec));
            filtered.unshift({
                id: "rec_" + Date.now() + "_" + Math.floor(Math.random() * 1000),
                label: cleanLabel,
                totalSec: totalSec,
                sound: sId
            });
            recents = filtered.slice(0, 6);
        }

        function addTimer(label, totalSeconds, autoStart, soundId) {
            let sec = Math.max(1, Math.floor(totalSeconds));
            let cleanLabel = (label || "").trim() || "Timer";
            let sId = soundId || "alarm";
            let nowMs = Date.now();
            currentNowMs = nowMs;
            let item = {
                id: "tmr_" + nowMs + "_" + Math.floor(Math.random() * 1000),
                label: cleanLabel,
                totalSec: sec,
                remainingSec: sec,
                running: !!autoStart,
                finished: false,
                sound: sId,
                endEpochMs: autoStart ? (nowMs + sec * 1000) : 0
            };
            let next = timers.slice();
            next.unshift(item);
            timers = next;
            persist();
        }

        function removeRecent(recId) {
            recents = recents.filter(r => r.id !== recId);
            persist();
        }

        function toggleTimer(id) {
            let nowMs = Date.now();
            currentNowMs = nowMs;
            let next = [];
            for (let i = 0; i < timers.length; i++) {
                let t = Object.assign({}, timers[i]);
                if (t.id === id) {
                    if (t.finished) {
                        t.remainingSec = t.totalSec;
                        t.finished = false;
                        t.running = true;
                        t.endEpochMs = nowMs + t.totalSec * 1000;
                    } else if (t.running) {
                        t.remainingSec = Math.max(0, Math.ceil((t.endEpochMs - nowMs) / 1000));
                        t.running = false;
                        t.endEpochMs = 0;
                    } else {
                        if (t.remainingSec <= 0) t.remainingSec = t.totalSec;
                        t.running = true;
                        t.endEpochMs = nowMs + t.remainingSec * 1000;
                    }
                }
                next.push(t);
            }
            timers = next;
            persist();
        }

        function resetTimer(id) {
            currentNowMs = Date.now();
            let next = [];
            for (let i = 0; i < timers.length; i++) {
                let t = Object.assign({}, timers[i]);
                if (t.id === id) {
                    t.running = false;
                    t.finished = false;
                    t.remainingSec = t.totalSec;
                    t.endEpochMs = 0;
                }
                next.push(t);
            }
            timers = next;
            persist();
        }

        function addMinutes(id, mins) {
            let delta = mins * 60;
            let nowMs = Date.now();
            currentNowMs = nowMs;
            let next = [];
            for (let i = 0; i < timers.length; i++) {
                let t = Object.assign({}, timers[i]);
                if (t.id === id) {
                    let curRem = t.running ? Math.max(0, Math.ceil((t.endEpochMs - nowMs) / 1000)) : (t.remainingSec || 0);
                    t.totalSec = Math.max(1, t.totalSec + delta);
                    t.remainingSec = Math.max(1, curRem + delta);
                    t.finished = false;
                    if (t.running) {
                        t.endEpochMs = nowMs + t.remainingSec * 1000;
                    }
                }
                next.push(t);
            }
            timers = next;
            persist();
        }

        function removeTimer(id) {
            let next = timers.filter(t => t.id !== id);
            timers = next;
            persist();
        }

        function notifyFinished(t) {
            timerNotifyProc.running = false;
            timerNotifyProc.command = [
                "notify-send", "-a", "Timer",
                "-i", "/home/ferram/.local/share/icons/calendar-3d.svg",
                "-u", "critical",
                "-t", "12000",
                "Timer Finished: " + t.label,
                formatDuration(t.totalSec) + " countdown completed"
            ];
            timerNotifyProc.running = true;

            playSound(t.sound || "alarm");
        }

        function tick() {
            let nowMs = Date.now();
            currentNowMs = nowMs;
            let changed = false;
            let finishedItems = [];
            let next = [];
            for (let i = 0; i < timers.length; i++) {
                let t = Object.assign({}, timers[i]);
                if (t.running) {
                    let rem = Math.max(0, Math.ceil((t.endEpochMs - nowMs) / 1000));
                    if (rem <= 0) {
                        t.running = false;
                        t.finished = true;
                        t.remainingSec = 0;
                        t.endEpochMs = 0;
                        changed = true;
                        finishedItems.push(t);
                    }
                }
                next.push(t);
            }
            if (changed) {
                timers = next;
                for (let j = 0; j < finishedItems.length; j++) {
                    notifyFinished(finishedItems[j]);
                }
                persist();
            }
        }
    }

    Timer {
        id: timerServiceTicker
        interval: 500
        repeat: true
        running: sharedTimerService.runningCount > 0
        onTriggered: sharedTimerService.tick()
    }

    Process {
        id: timerSoundCfgProc
        command: ["cat", Quickshell.env("HOME") + "/.config/hypr/notification-sounds.json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    if (d && ("timer" in d)) {
                        sharedTimerService.hasCustomTimerSound = true;
                        sharedTimerService.customTimerSoundPath = d["timer"] || "";
                    }
                } catch(e) {}
            }
        }
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        onTriggered: if (!timerSoundCfgProc.running) timerSoundCfgProc.running = true
    }

    Process {
        id: loadTimersProc
        command: ["/home/ferram/.local/bin/hypr-reminders", "timers-list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let parsed = JSON.parse(txt);
                    let rawTimers = Array.isArray(parsed) ? parsed : (Array.isArray(parsed.timers) ? parsed.timers : []);
                    let nowMs = Date.now();
                    let restored = [];
                    for (let i = 0; i < rawTimers.length; i++) {
                        let t = Object.assign({}, rawTimers[i]);
                        if (t.running && t.endEpochMs > 0) {
                            let rem = Math.max(0, Math.ceil((t.endEpochMs - nowMs) / 1000));
                            t.remainingSec = rem;
                            if (rem <= 0) {
                                t.running = false;
                                t.finished = true;
                                t.endEpochMs = 0;
                            }
                        }
                        restored.push(t);
                    }
                    sharedTimerService.currentNowMs = nowMs;
                    sharedTimerService.timers = restored;
                    sharedTimerService.recents = [];
                } catch(e) {}
            }
        }
    }

    Process { id: saveTimersProc }
    Process { id: timerNotifyProc }
    Process {
        id: timerSoundProc
        command: ["pw-play", "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"]
    }
    // Desktop Notification Daemon with Dynamic App Colors & Moving LED Border
    NotificationOverlay {
        osdService: osdService
        widgetTheme: shell.widgetTheme
        widgetColorMode: shell.widgetColorMode
    }

    // Top-Center Dynamic Island Liquid Glass OSD for Volume & Brightness
    OsdOverlay {
        osdService: osdService
        widgetTheme: shell.widgetTheme
        widgetColorMode: shell.widgetColorMode
    }

    // Lock screen: OLED flip clock -> control panel on click / typing (Super+L)
    LockScreen {}

    // Laptop-only standby clock (keeps external monitor playback uninterrupted)
    property bool laptopStandby: false

    StandbyClockOverlay {
        active: shell.laptopStandby
        widgetTheme: shell.widgetTheme
        onDismissed: shell.laptopStandby = false
    }

    IpcHandler {
        target: "standby"
        function activate() { shell.laptopStandby = true; }
        function deactivate() { shell.laptopStandby = false; }
        function toggle() { shell.laptopStandby = !shell.laptopStandby; }
        function isActive(): bool { return shell.laptopStandby; }
    }

    // Spotlight / Raycast-style Liquid Obsidian App Launcher (Super+R)
    AppLauncher {
        widgetTheme: shell.widgetTheme
        widgetColorMode: shell.widgetColorMode
    }

    // Red "Blocked" corner badge while Kitty terminal_opacity submap is active
    PanelWindow {
        id: opacityLockOverlay
        property bool active: false
        property real badgeX: -1
        property real badgeY: 48

        visible: active
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell:opacityLock"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        function updatePosition() {
            let x = -1;
            let y = 48;
            try {
                if (typeof Hyprland !== "undefined" && Hyprland.activeToplevel && Hyprland.activeToplevel.lastIpcObject) {
                    let ipc = Hyprland.activeToplevel.lastIpcObject;
                    if (ipc.at && ipc.size && ipc.size[0] > 0) {
                        x = ipc.at[0] + ipc.size[0] - blockedPill.width - 14;
                        y = ipc.at[1] + 12;
                    }
                }
            } catch (e) {}
            badgeX = x;
            badgeY = y;
        }

        Rectangle {
            id: blockedPill
            x: opacityLockOverlay.badgeX >= 0 ? opacityLockOverlay.badgeX : (parent.width - width - 20)
            y: opacityLockOverlay.badgeY
            width: blockedRow.implicitWidth + 18
            height: 26
            radius: 8
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#ef4444" }
                GradientStop { position: 1.0; color: "#991b1b" }
            }
            border.color: "#fca5a5"
            border.width: 1

            Row {
                id: blockedRow
                anchors.centerIn: parent

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Blocked"
                    color: "#ffffff"
                    font.family: "Inter"
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }
            }
        }

        IpcHandler {
            target: "opacityLock"
            function open() {
                opacityLockOverlay.updatePosition();
                opacityLockOverlay.active = true;
            }
            function close() {
                opacityLockOverlay.active = false;
            }
        }
    }

    IpcHandler {
        target: "osd"
        function trigger(type: string, level: int, muted: bool, text: string) {
            osdService.show(type, level, muted, text);
        }
    }

    // Dynamic Top Bar & Desktop Widgets visibility state and IPC controllers
    property bool barVisible: true
    property bool widgetsVisible: true
    property bool showGridGuide: false
    readonly property string barVisibleCachePath: Quickshell.env("HOME") + "/.cache/quickshell-bar-visible"
    readonly property string widgetsVisibleCachePath: Quickshell.env("HOME") + "/.cache/quickshell-widgets-visible"

    function setBarVisibleState(v) {
        shell.barVisible = v;
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + (v ? "true" : "false") + "' > '" + shell.barVisibleCachePath + "'"]);
    }

    function setWidgetsVisibleState(v) {
        shell.widgetsVisible = v;
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + (v ? "true" : "false") + "' > '" + shell.widgetsVisibleCachePath + "'"]);
    }

    Process {
        id: loadBarVisibleProc
        command: ["sh", "-c", "cat '" + shell.barVisibleCachePath + "' 2>/dev/null || cat ~/.local/state/hypr-bar 2>/dev/null"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let v = text.trim().toLowerCase();
                if (v === "false" || v === "hidden") shell.barVisible = false;
                else if (v === "true" || v === "visible") shell.barVisible = true;
            }
        }
    }

    Process {
        id: loadWidgetsVisibleProc
        command: ["sh", "-c", "cat '" + shell.widgetsVisibleCachePath + "' 2>/dev/null || cat ~/.local/state/hypr-bar 2>/dev/null"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let v = text.trim().toLowerCase();
                if (v === "false" || v === "hidden") shell.widgetsVisible = false;
                else if (v === "true" || v === "visible") shell.widgetsVisible = true;
            }
        }
    }

    IpcHandler {
        target: "bar"
        function toggle() {
            shell.setBarVisibleState(!shell.barVisible);
        }
        function open() {
            shell.setBarVisibleState(true);
        }
        function close() {
            shell.setBarVisibleState(false);
        }
        function setVisible(v: bool) {
            shell.setBarVisibleState(v);
        }
        function isVisible(): bool {
            return shell.barVisible;
        }
    }

    // Dynamic Desktop Widgets IPC controller
    IpcHandler {
        target: "widgets"
        function toggle() {
            shell.setWidgetsVisibleState(!shell.widgetsVisible);
        }
        function open() {
            shell.setWidgetsVisibleState(true);
        }
        function close() {
            shell.setWidgetsVisibleState(false);
        }
        function setVisible(v: bool) {
            shell.setWidgetsVisibleState(v);
        }
        function isVisible(): bool {
            return shell.widgetsVisible;
        }
        function toggleGrid() {
            shell.showGridGuide = !shell.showGridGuide;
        }
        function setGrid(v: bool) {
            shell.showGridGuide = v;
        }
        function isGridVisible(): bool {
            return shell.showGridGuide;
        }
        function reloadGrid() {
            shell.showGridGuide = shell.showGridGuide; // tickle
            shell.gridReloadTick = shell.gridReloadTick + 1;
        }
    }

    property int gridReloadTick: 0
    property string widgetTheme: "glass"
    readonly property string widgetThemeCachePath: Quickshell.env("HOME") + "/.cache/quickshell-widget-theme"
    property string widgetColorMode: "dark"
    readonly property string widgetColorModeCachePath: Quickshell.env("HOME") + "/.cache/quickshell-widget-color-mode"

    Process {
        id: loadWidgetThemeProc
        command: ["cat", shell.widgetThemeCachePath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let v = text.trim();
                if (v === "glass" || v === "retro") {
                    shell.widgetTheme = v;
                    if (v === "glass" && shell.widgetColorMode === "light") shell.setWidgetColorMode("dark");
                } else {
                    shell.widgetTheme = "glass";
                }
            }
        }
    }

    Process {
        id: loadWidgetColorModeProc
        command: ["cat", shell.widgetColorModeCachePath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let v = text.trim();
                if (shell.widgetTheme === "retro" && (v === "dark" || v === "light")) {
                    shell.widgetColorMode = v;
                } else {
                    shell.widgetColorMode = "dark";
                }
            }
        }
    }

    function setWidgetTheme(mode) {
        if (mode !== "glass" && mode !== "retro") return;
        shell.widgetTheme = mode;
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + mode + "' > '" + shell.widgetThemeCachePath + "'"]);
        if (mode === "glass" && shell.widgetColorMode === "light") {
            shell.setWidgetColorMode("dark");
        }
    }

    // Live theme control for external tools (Settings hub): qs ipc call theme setTheme glass
    IpcHandler {
        target: "theme"
        function setTheme(mode: string) { shell.setWidgetTheme(mode); }
        function setColorMode(mode: string) { shell.setWidgetColorMode(mode); }
        function getTheme(): string { return shell.widgetTheme; }
        function getColorMode(): string { return shell.widgetColorMode; }
    }

    function setWidgetColorMode(mode) {
        if (mode !== "dark" && mode !== "light") return;
        if (shell.widgetTheme !== "retro") mode = "dark";
        shell.widgetColorMode = mode;
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + mode + "' > '" + shell.widgetColorModeCachePath + "' && ST=\"$HOME/.local/bin/system-theme\"; [ -x \"$ST\" ] || ST=\"$HOME/Personal/dotfiles/.local/bin/system-theme\"; [ -x \"$ST\" ] && \"$ST\" '" + mode + "' || true"]);
    }

    // Full-screen freeze overlay during area/edit screenshot selection or screen freeze
    property bool freezeActive: false
    property bool freezeGrabInput: false
    property string freezeToken: ""

    // Safety watchdog so a failed/aborted screenshot can never leave the screen frozen
    Timer {
        id: freezeWatchdog
        interval: 10000
        repeat: false
        running: shell.freezeActive && !shell.freezeGrabInput
        onTriggered: {
            shell.freezeActive = false;
            shell.freezeToken = "";
        }
    }

    IpcHandler {
        target: "freeze"
        function open(tok: string) {
            shell.freezeGrabInput = false;
            shell.freezeToken = (tok && tok.length > 0) ? tok : String(Date.now());
            shell.freezeActive = true;
        }
        function lock() {
            shell.freezeGrabInput = true;
            shell.freezeToken = "";
            shell.freezeActive = true;
        }
        function close() {
            shell.freezeActive = false;
            shell.freezeGrabInput = false;
            shell.freezeToken = "";
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            FreezeOverlay {
                active: shell.freezeActive
                grabInput: shell.freezeGrabInput
                token: shell.freezeToken
            }
        }
    }

    // Apple Sonoma Desktop Widgets Overlay (Workspace 1 on laptop, Workspace 6 on external display)
    Variants {
        model: Quickshell.screens

        delegate: Component {
            DesktopWidgetsOverlay {
                modelData: modelData
                enabled: shell.widgetsVisible
                showGridGuide: shell.showGridGuide
                widgetTheme: shell.widgetTheme
                widgetColorMode: shell.widgetColorMode
                timerService: sharedTimerService
            }
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: barWindow
                required property var modelData
                screen: modelData

                visible: shell.barVisible

                onVisibleChanged: {
                    if (!visible) currentPopup = "";
                }

                // Layer shell anchors
                anchors {
                    top: true
                    left: true
                    right: true
                }

                // Margins for modern floating bar
                margins {
                    top: 0
                    left: 0
                    right: 0
                }

                // Bar height
                implicitHeight: 34

                // Window background is transparent for rounded floating effect
                color: "transparent"

                // Accept keyboard focus when popups with text input are open
                focusable: currentPopup === "clock" || currentPopup === "wifi"

                // Shared active popup state + color/theme mode for this bar
                property string currentPopup: ""
                readonly property bool isLight: shell.widgetColorMode === "light"
                readonly property bool isRetro: shell.widgetTheme === "retro"

                function togglePopup(id) {
                    if (currentPopup === id) {
                        currentPopup = "";
                    } else {
                        currentPopup = id;
                    }
                }

                Theme {
                    id: theme
                    isLight: barWindow.isLight
                }

                // Background click area to dismiss active popups
                MouseArea {
                    anchors.fill: parent
                    z: 0
                    onClicked: barWindow.currentPopup = ""
                }

                // Left Island: Arch Badge + Workspaces + Media
                RectangularGlow {
                    anchors.fill: leftIsland
                    anchors.topMargin: 3
                    glowRadius: 12
                    spread: 0.05
                    color: Qt.rgba(0, 0, 0, 0.35)
                    cornerRadius: leftIsland.radius + glowRadius
                }

                Rectangle {
                    id: leftIsland
                    anchors.left: parent.left
                    anchors.leftMargin: -12
                    anchors.top: parent.top
                    anchors.topMargin: -12
                    height: parent.height + 12
                    width: leftSection.implicitWidth + 14
                    radius: barWindow.isRetro ? 11 : theme.radius
                    color: barWindow.isRetro ? "transparent" : theme.bgGlass
                    border.color: barWindow.isRetro ? (barWindow.isLight ? "#43648f" : "#475569") : theme.border
                    border.width: barWindow.isRetro ? 1.5 : 1
                    clip: true

                    Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                    // Retro Aqua Brushed Metal Base + Top Specular Sheen
                    Rectangle {
                        visible: barWindow.isRetro
                        anchors.fill: parent
                        radius: parent.radius
                        z: 0
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: barWindow.isLight ? "#9ebae0" : "#424c5c" }
                            GradientStop { position: 0.49; color: barWindow.isLight ? "#6e93c2" : "#242c38" }
                            GradientStop { position: 0.50; color: barWindow.isLight ? "#5b81b3" : "#0e131b" }
                            GradientStop { position: 1.0; color: barWindow.isLight ? "#4c70a1" : "#1c232e" }
                        }
                    }

                    // Specular Liquid Glass inner sheen (Glass) / Curved Aqua Gloss (Retro)
                    Rectangle {
                        anchors.top: parent.top
                        anchors.topMargin: 12
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: barWindow.isRetro ? parent.height * 0.48 : parent.height
                        radius: parent.radius
                        z: 0
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: barWindow.isRetro ? Qt.rgba(1, 1, 1, barWindow.isLight ? 0.46 : 0.34) : Qt.rgba(1, 1, 1, 0.09) }
                            GradientStop { position: 0.45; color: barWindow.isRetro ? Qt.rgba(1, 1, 1, barWindow.isLight ? 0.25 : 0.10) : Qt.rgba(1, 1, 1, 0.015) }
                            GradientStop { position: 1.0; color: barWindow.isRetro ? Qt.rgba(1, 1, 1, 0.02) : Qt.rgba(1, 1, 1, 0.04) }
                        }
                    }

                    Row {
                        id: leftSection
                        z: 1
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 6
                        spacing: 10

                        HostBadge {
                            parentWindow: barWindow
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }

                        // iOS 6 engraved groove (retro) / subtle divider (glass)
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: barWindow.isRetro ? 1 : 0
                            Rectangle { width: 1; height: barWindow.isRetro ? 17 : 16; color: barWindow.isRetro ? (barWindow.isLight ? Qt.rgba(0.15, 0.25, 0.4, 0.5) : Qt.rgba(0, 0, 0, 0.6)) : theme.borderSubtle }
                            Rectangle { visible: barWindow.isRetro; width: 1; height: 17; color: Qt.rgba(1, 1, 1, barWindow.isLight ? 0.5 : 0.14) }
                        }

                        WorkspacesWidget {
                            anchors.verticalCenter: parent.verticalCenter
                            targetScreen: barWindow.screen ? barWindow.screen : modelData
                            isLight: barWindow.isLight
                            isRetro: barWindow.isRetro
                        }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: barWindow.isRetro ? 1 : 0
                            Rectangle { width: 1; height: barWindow.isRetro ? 17 : 16; color: barWindow.isRetro ? (barWindow.isLight ? Qt.rgba(0.15, 0.25, 0.4, 0.5) : Qt.rgba(0, 0, 0, 0.6)) : theme.borderSubtle }
                            Rectangle { visible: barWindow.isRetro; width: 1; height: 17; color: Qt.rgba(1, 1, 1, barWindow.isLight ? 0.5 : 0.14) }
                        }

                        MediaWidget {
                            parentWindow: barWindow
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }
                    }
                }

                // Center Island: Clock
                RectangularGlow {
                    anchors.fill: centerIsland
                    anchors.topMargin: 3
                    glowRadius: 12
                    spread: 0.05
                    color: Qt.rgba(0, 0, 0, 0.35)
                    cornerRadius: centerIsland.radius + glowRadius
                }

                Rectangle {
                    id: centerIsland
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: -12
                    height: parent.height + 12
                    width: centerSection.implicitWidth + 20
                    radius: barWindow.isRetro ? 11 : theme.radius
                    color: barWindow.isRetro ? "transparent" : theme.bgGlass
                    border.color: barWindow.isRetro ? (barWindow.isLight ? "#43648f" : "#475569") : theme.border
                    border.width: barWindow.isRetro ? 1.5 : 1
                    clip: true

                    Rectangle {
                        visible: barWindow.isRetro
                        anchors.fill: parent
                        radius: parent.radius
                        z: 0
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: barWindow.isLight ? "#9ebae0" : "#424c5c" }
                            GradientStop { position: 0.49; color: barWindow.isLight ? "#6e93c2" : "#242c38" }
                            GradientStop { position: 0.50; color: barWindow.isLight ? "#5b81b3" : "#0e131b" }
                            GradientStop { position: 1.0; color: barWindow.isLight ? "#4c70a1" : "#1c232e" }
                        }
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.topMargin: 12
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: barWindow.isRetro ? parent.height * 0.48 : parent.height
                        radius: parent.radius
                        z: 0
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: barWindow.isRetro ? Qt.rgba(1, 1, 1, barWindow.isLight ? 0.46 : 0.34) : Qt.rgba(1, 1, 1, 0.09) }
                            GradientStop { position: 0.45; color: barWindow.isRetro ? Qt.rgba(1, 1, 1, barWindow.isLight ? 0.25 : 0.10) : Qt.rgba(1, 1, 1, 0.015) }
                            GradientStop { position: 1.0; color: barWindow.isRetro ? Qt.rgba(1, 1, 1, 0.02) : Qt.rgba(1, 1, 1, 0.04) }
                        }
                    }

                    Row {
                        id: centerSection
                        z: 1
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 6
                        spacing: 14

                        WeatherWidget {
                            parentWindow: barWindow
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: barWindow.isRetro ? 1 : 0
                            Rectangle { width: 1; height: barWindow.isRetro ? 17 : 16; color: barWindow.isRetro ? (barWindow.isLight ? Qt.rgba(0.15, 0.25, 0.4, 0.5) : Qt.rgba(0, 0, 0, 0.6)) : theme.borderSubtle }
                            Rectangle { visible: barWindow.isRetro; width: 1; height: 17; color: Qt.rgba(1, 1, 1, barWindow.isLight ? 0.5 : 0.14) }
                        }

                        ClockWidget {
                            parentWindow: barWindow
                            activePopupId: barWindow.currentPopup
                            timerService: sharedTimerService
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }
                    }
                }

                // Right Island: System Widgets
                RectangularGlow {
                    anchors.fill: rightIsland
                    anchors.topMargin: 3
                    glowRadius: 12
                    spread: 0.05
                    color: Qt.rgba(0, 0, 0, 0.35)
                    cornerRadius: rightIsland.radius + glowRadius
                }

                Rectangle {
                    id: rightIsland
                    anchors.right: parent.right
                    anchors.rightMargin: -12
                    anchors.top: parent.top
                    anchors.topMargin: -12
                    height: parent.height + 12
                    width: rightSection.implicitWidth + 20
                    radius: barWindow.isRetro ? 11 : theme.radius
                    color: barWindow.isRetro ? "transparent" : theme.bgGlass
                    border.color: barWindow.isRetro ? (barWindow.isLight ? "#43648f" : "#475569") : theme.border
                    border.width: barWindow.isRetro ? 1.5 : 1
                    clip: true

                    Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                    Rectangle {
                        visible: barWindow.isRetro
                        anchors.fill: parent
                        radius: parent.radius
                        z: 0
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: barWindow.isLight ? "#9ebae0" : "#424c5c" }
                            GradientStop { position: 0.49; color: barWindow.isLight ? "#6e93c2" : "#242c38" }
                            GradientStop { position: 0.50; color: barWindow.isLight ? "#5b81b3" : "#0e131b" }
                            GradientStop { position: 1.0; color: barWindow.isLight ? "#4c70a1" : "#1c232e" }
                        }
                    }

                    // Specular Liquid Glass inner sheen (Glass) / Curved Aqua Gloss (Retro)
                    Rectangle {
                        anchors.top: parent.top
                        anchors.topMargin: 12
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: barWindow.isRetro ? parent.height * 0.48 : parent.height
                        radius: parent.radius
                        z: 0
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: barWindow.isRetro ? Qt.rgba(1, 1, 1, barWindow.isLight ? 0.46 : 0.34) : Qt.rgba(1, 1, 1, 0.09) }
                            GradientStop { position: 0.45; color: barWindow.isRetro ? Qt.rgba(1, 1, 1, barWindow.isLight ? 0.25 : 0.10) : Qt.rgba(1, 1, 1, 0.015) }
                            GradientStop { position: 1.0; color: barWindow.isRetro ? Qt.rgba(1, 1, 1, 0.02) : Qt.rgba(1, 1, 1, 0.04) }
                        }
                    }

                    Row {
                        id: rightSection
                        z: 1
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 6
                        spacing: 14

                        SysResourceWidget {
                            parentWindow: barWindow
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }

                        // iOS 6 engraved groove separators between tray segments (retro)
                        Row {
                            visible: barWindow.isRetro
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Rectangle { width: 1; height: 17; color: barWindow.isLight ? Qt.rgba(0.15, 0.25, 0.4, 0.5) : Qt.rgba(0, 0, 0, 0.6) }
                            Rectangle { width: 1; height: 17; color: Qt.rgba(1, 1, 1, barWindow.isLight ? 0.5 : 0.14) }
                        }

                        StorageWidget {
                            parentWindow: barWindow
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }

                        Row {
                            visible: barWindow.isRetro
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Rectangle { width: 1; height: 17; color: barWindow.isLight ? Qt.rgba(0.15, 0.25, 0.4, 0.5) : Qt.rgba(0, 0, 0, 0.6) }
                            Rectangle { width: 1; height: 17; color: Qt.rgba(1, 1, 1, barWindow.isLight ? 0.5 : 0.14) }
                        }

                        BluetoothWidget {
                            parentWindow: barWindow
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }

                        Row {
                            visible: barWindow.isRetro
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Rectangle { width: 1; height: 17; color: barWindow.isLight ? Qt.rgba(0.15, 0.25, 0.4, 0.5) : Qt.rgba(0, 0, 0, 0.6) }
                            Rectangle { width: 1; height: 17; color: Qt.rgba(1, 1, 1, barWindow.isLight ? 0.5 : 0.14) }
                        }

                        WifiWidget {
                            parentWindow: barWindow
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }

                        Row {
                            visible: barWindow.isRetro
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Rectangle { width: 1; height: 17; color: barWindow.isLight ? Qt.rgba(0.15, 0.25, 0.4, 0.5) : Qt.rgba(0, 0, 0, 0.6) }
                            Rectangle { width: 1; height: 17; color: Qt.rgba(1, 1, 1, barWindow.isLight ? 0.5 : 0.14) }
                        }

                        BatteryWidget {
                            parentWindow: barWindow
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }
                    }
                }
            }
        }
    }
}
