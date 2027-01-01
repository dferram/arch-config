import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Qt5Compat.GraphicalEffects
import "components"
import "theme"
import "components/PomodoroLogic.js" as PomodoroLogic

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

    // Shared Weather Service (wttr.in) — feeds the clock popup's weather row
    WeatherService {
        id: sharedWeatherService
    }

    // Shared Media Artwork & Dynamic Palette Service
    MediaService {
        id: sharedMediaService
    }

    // Shared System Telemetry Service (CPU/RAM, Storage, Bluetooth, Wi-Fi, Battery)
    SystemTelemetryService {
        id: sharedTelemetryService
        active: (shell.barVisible || shell.widgetsVisible) && !lockScreen.engaged
    }

    // Shared Multi-Screen Timer Service (persisted via hypr-reminders)
    QtObject {
        id: sharedTimerService
        property var timers: []
        property var recents: []
        property var focusLog: ({ date: "", count: 0 })
        property real currentNowMs: Date.now()

        readonly property var soundOptions: [
            { id: "alarm", label: "Alarm", path: "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga" },
            { id: "bell", label: "Bell", path: "/usr/share/sounds/freedesktop/stereo/bell.oga" },
            { id: "complete", label: "Complete", path: "/usr/share/sounds/freedesktop/stereo/complete.oga" },
            { id: "message", label: "Chime", path: "/usr/share/sounds/freedesktop/stereo/message-new-instant.oga" },
            { id: "f1", label: "F1 Radio", path: Paths.sounds + "f1.oga" },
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
            let payload = { timers: timers, recents: recents, focusLog: focusLog };
            saveTimersProc.command = [Paths.bin + "hypr-reminders", "timers-save", "--data", JSON.stringify(payload)];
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

        function addTimer(label, totalSeconds, autoStart, soundId, kind) {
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
                kind: kind || "custom",
                endEpochMs: autoStart ? (nowMs + sec * 1000) : 0
            };
            let next = PomodoroLogic.isPhase(item) ? timers.filter(t => !PomodoroLogic.isPhase(t)) : timers.slice();
            if (!PomodoroLogic.isPhase(item)) recordRecent(cleanLabel, sec, sId);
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
            let title = "Timer Finished: " + t.label;
            let body = formatDuration(t.totalSec) + " countdown completed";
            if (t.kind === "focus") {
                let next = PomodoroLogic.nextKind("focus", PomodoroLogic.focusCount(focusLog, currentNowMs));
                title = "Focus finished";
                body = "Take a " + PomodoroLogic.durations[next] / 60 + "-minute break";
            } else if (PomodoroLogic.isPhase(t)) {
                title = "Break finished";
                body = "Ready for the next focus session";
            }
            timerNotifyProc.running = false;
            timerNotifyProc.command = [
                "notify-send", "-a", "Timer",
                "-i", Paths.home + "/.local/share/icons/calendar-3d.svg",
                "-u", "critical",
                "-t", "12000",
                title,
                body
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
                        if (t.kind === "focus") focusLog = PomodoroLogic.addFocus(focusLog, t.endEpochMs);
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

    property var notifSoundConfig: ({})
    FileView {
        id: soundCfgView
        path: Paths.home + "/.config/hypr/notification-sounds.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                let d = JSON.parse(text());
                if (d && typeof d === "object") {
                    shell.notifSoundConfig = d;
                    if ("timer" in d) {
                        sharedTimerService.hasCustomTimerSound = true;
                        sharedTimerService.customTimerSoundPath = d["timer"] || "";
                    }
                }
            } catch(e) {}
        }
    }

    Process {
        id: loadTimersProc
        command: [Paths.bin + "hypr-reminders", "timers-list"]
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
                    let log = parsed.focusLog || sharedTimerService.focusLog;
                    let counted = false;
                    for (let i = 0; i < rawTimers.length; i++) {
                        let t = Object.assign({}, rawTimers[i]);
                        if (t.running && t.endEpochMs > 0) {
                            let rem = Math.max(0, Math.ceil((t.endEpochMs - nowMs) / 1000));
                            t.remainingSec = rem;
                            if (rem <= 0) {
                                if (t.kind === "focus") {
                                    log = PomodoroLogic.addFocus(log, t.endEpochMs);
                                    counted = true;
                                }
                                t.running = false;
                                t.finished = true;
                                t.endEpochMs = 0;
                            }
                        }
                        restored.push(t);
                    }
                    sharedTimerService.currentNowMs = nowMs;
                    sharedTimerService.timers = restored;
                    sharedTimerService.recents = Array.isArray(parsed.recents) ? parsed.recents.slice(0, 6) : [];
                    sharedTimerService.focusLog = log;
                    if (counted) sharedTimerService.persist();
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
        externalSoundConfig: shell.notifSoundConfig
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
    LockScreen {
        id: lockScreen
        mediaService: sharedMediaService
    }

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

    // Background AI quota poll: the script says when the next reset lands,
    // so the timer reschedules itself instead of running every minute
    Process {
        id: aiQuotaPoll
        command: ["python3", Quickshell.shellPath("scripts/ai-quota.py"), "--notify"]
        stdout: StdioCollector {
            onStreamFinished: {
                var sec = 1800;
                try {
                    var p = JSON.parse(text).modelQuota.nextPollSec;
                    if (typeof p === "number" && p >= 30) sec = p;
                } catch (e) {}
                aiQuotaTimer.interval = sec * 1000;
                aiQuotaTimer.restart();
            }
        }
    }
    Timer {
        id: aiQuotaTimer
        interval: 15000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: if (!aiQuotaPoll.running) aiQuotaPoll.running = true
    }

    // Background checks: notify about down sites and system problems without the widgets on screen
    Process {
        id: deployPoll
        command: ["python3", Quickshell.shellPath("scripts/deploy-status.py"), "get", "--notify"]
    }
    Process {
        id: healthPoll
        command: ["python3", Quickshell.shellPath("scripts/health-status.py"), "get", "--notify"]
    }
    Timer {
        interval: 300000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            if (!deployPoll.running) deployPoll.running = true;
            if (!healthPoll.running) healthPoll.running = true;
        }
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

    CaptureState {
        id: captureState
    }

    IpcHandler {
        target: "capture"
        function open(token: string, edit: string) { captureState.open(token, edit); }
        function close() { captureState.cancel(); }
        function isOpen(): bool { return captureState.active; }
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            CaptureOverlay {
                capture: captureState
                isRetro: shell.widgetTheme === "retro"
                isLight: shell.widgetColorMode === "light"
            }
        }
    }

    RecordingState {
        id: recordingState
    }

    // Apple Sonoma Desktop Widgets Overlay (Workspace 1 on laptop, Workspace 6 on external display)
    Variants {
        model: Quickshell.screens

        delegate: Component {
            DesktopWidgetsOverlay {
                modelData: modelData
                enabled: shell.widgetsVisible
                locked: lockScreen.engaged
                showGridGuide: shell.showGridGuide
                widgetTheme: shell.widgetTheme
                widgetColorMode: shell.widgetColorMode
                mediaService: sharedMediaService
                telemetryService: sharedTelemetryService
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

                // Margins for modern floating bar (Retro: full-width nav bar, no margins)
                margins {
                    top: barWindow.isRetro ? 0 : 6
                    left: barWindow.isRetro ? 0 : 12
                    right: barWindow.isRetro ? 0 : 12
                }

                // Bar height
                implicitHeight: barWindow.isRetro ? 36 : 34

                // Window background is transparent for rounded floating effect
                color: "transparent"

                // Accept keyboard focus when popups with text input are open
                focusable: currentPopup === "clock" || currentPopup === "wifi"

                // Shared active popup state + color/theme mode for this bar
                property string currentPopup: ""
                readonly property bool barActive: shell.barVisible && !lockScreen.engaged
                readonly property bool isLight: shell.widgetColorMode === "light"
                readonly property bool isRetro: shell.widgetTheme === "retro"
                readonly property int islandPadding: isRetro ? 0 : 10
                readonly property int pillGap: isRetro ? 7 : 14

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

                Item {
                    id: retroNavBar
                    visible: barWindow.isRetro
                    anchors.fill: parent
                    z: 0

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: barWindow.isLight ? "#9ebae0" : "#424c5c" }
                            GradientStop { position: 0.49; color: barWindow.isLight ? "#6e93c2" : "#242c38" }
                            GradientStop { position: 0.50; color: barWindow.isLight ? "#5b81b3" : "#0e131b" }
                            GradientStop { position: 1.0; color: barWindow.isLight ? "#4c70a1" : "#1c232e" }
                        }
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: parent.height * 0.48
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, barWindow.isLight ? 0.30 : 0.16) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.02) }
                        }
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: Qt.rgba(1, 1, 1, barWindow.isLight ? 0.55 : 0.22)
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: barWindow.isLight ? "#2d4a75" : "#05080c"
                    }
                }

                // Floating islands — rounded, hovering under the top edge
                RectangularGlow {
                    visible: !barWindow.isRetro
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
                    anchors.leftMargin: barWindow.isRetro ? 8 : 0
                    anchors.verticalCenter: parent.verticalCenter
                    height: parent.height
                    width: leftSection.implicitWidth + 2 * barWindow.islandPadding
                    radius: theme.barRadius
                    color: barWindow.isRetro ? "transparent" : theme.bgGlass
                    border.color: barWindow.isRetro ? (barWindow.isLight ? "#43648f" : "#475569") : theme.border
                    border.width: barWindow.isRetro ? 0 : 1
                    clip: !barWindow.isRetro

                    Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                    // Specular Liquid Glass inner sheen (Glass)
                    Rectangle {
                        visible: !barWindow.isRetro
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: parent.height
                        radius: parent.radius
                        z: 0
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.09) }
                            GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.015) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                        }
                    }

                    Row {
                        id: leftSection
                        z: 1
                        anchors.centerIn: parent
                        spacing: barWindow.pillGap

                        HostBadge {
                            parentWindow: barWindow
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }

                        WorkspacesWidget {
                            anchors.verticalCenter: parent.verticalCenter
                            parentWindow: barWindow
                            targetScreen: barWindow.screen ? barWindow.screen : modelData
                            isLight: barWindow.isLight
                            isRetro: barWindow.isRetro
                        }

                        MediaWidget {
                            parentWindow: barWindow
                            mediaService: sharedMediaService
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }
                    }
                }

                // Center Island: Weather + Clock
                RectangularGlow {
                    visible: !barWindow.isRetro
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
                    anchors.verticalCenter: parent.verticalCenter
                    height: parent.height
                    width: centerSection.implicitWidth + 2 * barWindow.islandPadding
                    radius: theme.barRadius
                    color: barWindow.isRetro ? "transparent" : theme.bgGlass
                    border.color: barWindow.isRetro ? (barWindow.isLight ? "#43648f" : "#475569") : theme.border
                    border.width: barWindow.isRetro ? 0 : 1
                    clip: !barWindow.isRetro

                    Rectangle {
                        visible: !barWindow.isRetro
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: parent.height
                        radius: parent.radius
                        z: 0
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.09) }
                            GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.015) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                        }
                    }

                    Row {
                        id: centerSection
                        z: 1
                        anchors.centerIn: parent

                        ClockWidget {
                            parentWindow: barWindow
                            activePopupId: barWindow.currentPopup
                            timerService: sharedTimerService
                            weatherService: sharedWeatherService
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }
                    }
                }

                RecordingPill {
                    visible: recordingState.recording
                    anchors.left: centerIsland.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    isRetro: barWindow.isRetro
                    isLight: barWindow.isLight
                    elapsed: recordingState.elapsed
                    onStopClicked: recordingState.stop()
                }

                // Right Island: System Widgets
                RectangularGlow {
                    visible: !barWindow.isRetro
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
                    anchors.rightMargin: barWindow.isRetro ? 8 : 0
                    anchors.verticalCenter: parent.verticalCenter
                    height: parent.height
                    width: rightSection.implicitWidth + 2 * barWindow.islandPadding
                    radius: theme.barRadius
                    color: barWindow.isRetro ? "transparent" : theme.bgGlass
                    border.color: barWindow.isRetro ? (barWindow.isLight ? "#43648f" : "#475569") : theme.border
                    border.width: barWindow.isRetro ? 0 : 1
                    clip: !barWindow.isRetro

                    Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                    // Specular Liquid Glass inner sheen (Glass)
                    Rectangle {
                        visible: !barWindow.isRetro
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: parent.height
                        radius: parent.radius
                        z: 0
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.09) }
                            GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.015) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                        }
                    }

                    Row {
                        id: rightSection
                        z: 1
                        anchors.centerIn: parent
                        spacing: barWindow.pillGap

                        SysResourceWidget {
                            parentWindow: barWindow
                            telemetryService: sharedTelemetryService
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }

                        StorageWidget {
                            parentWindow: barWindow
                            telemetryService: sharedTelemetryService
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }

                        BluetoothWidget {
                            parentWindow: barWindow
                            telemetryService: sharedTelemetryService
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }

                        WifiWidget {
                            parentWindow: barWindow
                            telemetryService: sharedTelemetryService
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }

                        BatteryWidget {
                            parentWindow: barWindow
                            telemetryService: sharedTelemetryService
                            activePopupId: barWindow.currentPopup
                            onTogglePopup: (id) => barWindow.togglePopup(id)
                        }
                    }
                }

            }
        }
    }
}
