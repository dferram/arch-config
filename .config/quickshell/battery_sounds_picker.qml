import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellRoot {
    FloatingWindow {
        id: win
        title: "Sound & Alert Preferences"
        implicitWidth: 1060
        implicitHeight: 720
        visible: true
        color: isRetro ? "#090d14" : "#080b12"

        // No theme import: qs -p watches every imported file, and Theme.qml is
        // rewritten on each wallpaper apply (would respawn this window's process).
        QtObject { id: theme; property string fontFamily: "sans-serif" }

        property string widgetTheme: "glass"
        readonly property bool isRetro: widgetTheme === "retro"

        property string selectedSlot: "bat_warn"
        property string searchQuery: ""
        property var batCfg: ({
            "warning": "/usr/share/sounds/freedesktop/stereo/message.oga",
            "critical": "/usr/share/sounds/freedesktop/stereo/complete.oga",
            "ac_connected": "/home/ferram/.local/share/sounds/macos/macos-power-plug.oga",
            "ac_disconnected": "/home/ferram/.local/share/sounds/macos/macos-power-unplug.oga"
        })
        property var notifCfg: ({
            "login": "/usr/share/sounds/freedesktop/stereo/service-login.oga",
            "timer": "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga",
            "cal_colgate": "",
            "cal_personal": "",
            "cal_projects": "",
            "cal_health": "",
            "cal_sara": "",
            "cal_marvel": "",
            "cal_workshops": "",
            "cal_community": "",
            "cal_freelance": "",
            "cal_school": "",
            "cal_bean": "",
            "cal_nba": "/home/ferram/.local/share/sounds/nba.oga",
            "cal_general": "",
            "message": "/usr/share/sounds/freedesktop/stereo/message-new-instant.oga",
            "agent": "",
            "media_browser": "",
            "system": "",
            "f1": "/home/ferram/.local/share/sounds/f1.oga",
            "critical": "/usr/share/sounds/freedesktop/stereo/dialog-warning.oga",
            "default": ""
        })
        property var soundList: []
        property string statusMsg: ""

        readonly property var slots: [
            { id: "bat_warn",    label: "Battery 10%",          sub: "Low level",            target: "bat",   key: "warning",         color: "#f59e0b", icon: "󱐋" },
            { id: "bat_crit",    label: "Battery 5%",           sub: "Critical level",       target: "bat",   key: "critical",        color: "#ef4444", icon: "󰂃" },
            { id: "bat_ac_in",   label: "Charger Connected",    sub: "AC power plugged",     target: "bat",   key: "ac_connected",    color: "#22c55e", icon: "󰚥" },
            { id: "bat_ac_out",  label: "Charger Disconnected", sub: "Switched to battery",  target: "bat",   key: "ac_disconnected", color: "#fb923c", icon: "󰚧" },
            { id: "n_login",     label: "Login / Startup",      sub: "On session login",     target: "notif", key: "login",           color: "#38bdf8", icon: "󰗼" },
            { id: "n_timer",     label: "Timers / Alarms",      sub: "Countdown finished",   target: "notif", key: "timer",           color: "#eab308", icon: "󱎫" },
            { id: "n_sara",      label: "Cal: Sara",            sub: "Sara reminders",       target: "notif", key: "cal_sara",        color: "#ff2d55", icon: "󰀄" },
            { id: "n_marvel",    label: "Cal: Marvel",          sub: "Marvel & Doomsday",    target: "notif", key: "cal_marvel",      color: "#10b981", icon: "󰚌" },
            { id: "n_colgate",   label: "Cal: Colgate",         sub: "Colgate reminders",    target: "notif", key: "cal_colgate",     color: "#ef4444", icon: "󰦑" },
            { id: "n_personal",  label: "Cal: Personal",        sub: "Personal reminders",   target: "notif", key: "cal_personal",    color: "#f97316", icon: "󰋑" },
            { id: "n_projects",  label: "Cal: Projects",        sub: "Project milestones",   target: "notif", key: "cal_projects",    color: "#14b8a6", icon: "󰉋" },
            { id: "n_health",    label: "Cal: Health",          sub: "Doctor & health",      target: "notif", key: "cal_health",      color: "#10b981", icon: "󰗷" },
            { id: "n_workshops", label: "Cal: Workshops",       sub: "Workshops & classes",  target: "notif", key: "cal_workshops",   color: "#8b5cf6", icon: "󰦬" },
            { id: "n_community", label: "Cal: Community",       sub: "Meetups & events",     target: "notif", key: "cal_community",   color: "#f59e0b", icon: "󰡉" },
            { id: "n_freelance", label: "Cal: Freelance",       sub: "Client work",          target: "notif", key: "cal_freelance",   color: "#06b6d4", icon: "󰌢" },
            { id: "n_school",    label: "Cal: School",          sub: "School & Troyanos",    target: "notif", key: "cal_school",      color: "#a855f7", icon: "󰑴" },
            { id: "n_bean",      label: "Cal: Bean",            sub: "Bean reminders",       target: "notif", key: "cal_bean",        color: "#d98a3c", icon: "󰏩" },
            { id: "n_nba",       label: "Cal: NBA",             sub: "NBA game reminders",   target: "notif", key: "cal_nba",         color: "#1d428a", icon: "󰠆" },
            { id: "n_calgen",    label: "Cal: General",         sub: "Other calendar events",target: "notif", key: "cal_general",     color: "#60a5fa", icon: "󰸗" },
            { id: "n_msg",       label: "Social / Messages",    sub: "WhatsApp, IG, TG, DC", target: "notif", key: "message",         color: "#25d366", icon: "󰍡" },
            { id: "n_agent",     label: "AI Agents",            sub: "Claude / Agy / Devin", target: "notif", key: "agent",           color: "#8b5cf6", icon: "󰚩" },
            { id: "n_media",     label: "Browsers / Media",     sub: "Chrome, Spotify, YT",  target: "notif", key: "media_browser",   color: "#ec4899", icon: "󰎈" },
            { id: "n_sys",       label: "System / Hyprland",    sub: "BT, WiFi, Audio, WS",  target: "notif", key: "system",          color: "#06b6d4", icon: "󰒍" },
            { id: "n_f1",        label: "F1 / Sports",          sub: "Grand Prix & sessions",target: "notif", key: "f1",              color: "#e10600", icon: "󰈼" },
            { id: "n_crit",      label: "Critical Alerts",      sub: "High urgency",         target: "notif", key: "critical",        color: "#f97316", icon: "󰀦" },
            { id: "n_default",   label: "General / Fallback",   sub: "Other applications",   target: "notif", key: "default",         color: "#94a3b8", icon: "󰀻" }
        ]

        readonly property var activeSlotObj: {
            for (let i = 0; i < slots.length; i++) {
                if (slots[i].id === selectedSlot) return slots[i];
            }
            return slots[0];
        }

        readonly property var filteredSounds: {
            let q = searchQuery.trim().toLowerCase();
            if (!q) return soundList;
            let res = [];
            for (let i = 0; i < soundList.length; i++) {
                let it = soundList[i];
                if ((it.name || "").toLowerCase().indexOf(q) !== -1 || (it.group || "").toLowerCase().indexOf(q) !== -1) {
                    res.push(it);
                }
            }
            return res;
        }

        function slotColor(s, a) {
            let c = Qt.color(s.color);
            return Qt.rgba(c.r, c.g, c.b, a);
        }

        function currentPathForSlot(slotObj) {
            if (!slotObj) return "";
            let v = (slotObj.target === "bat") ? batCfg[slotObj.key] : notifCfg[slotObj.key];
            return v || "";
        }

        // Mirrors NotificationOverlay's runtime chain: cal_* -> cal_general -> default
        function resolvedPathForSlot(slotObj) {
            if (!slotObj) return "";
            let v = currentPathForSlot(slotObj);
            if (slotObj.target === "notif") {
                if (v === "" && slotObj.key.indexOf("cal_") === 0 && slotObj.key !== "cal_general") v = notifCfg["cal_general"] || "";
                if (v === "") v = notifCfg["default"] || "";
            }
            return v;
        }

        function slotInherits(slotObj) {
            return slotObj && slotObj.target === "notif" && currentPathForSlot(slotObj) === "";
        }

        function inheritSourceLabel(slotObj) {
            if (slotObj.key.indexOf("cal_") === 0 && slotObj.key !== "cal_general" && notifCfg["cal_general"]) return "Cal: General";
            return "Default";
        }

        function shortSoundName(path) {
            if (!path || path === "none") return "Muted";
            return path.split("/").pop();
        }

        function assignToSelected(path) {
            let s = activeSlotObj;
            if (s.target === "bat") {
                let next = Object.assign({}, win.batCfg);
                next[s.key] = path;
                win.batCfg = next;
            } else {
                let next = Object.assign({}, win.notifCfg);
                next[s.key] = path;
                win.notifCfg = next;
            }
            if (path) playFile(path);
            saveSounds();
        }

        function saveSounds() {
            saveProc.command = [
                "python3", "-c",
                "import json, pathlib, sys; " +
                "h = pathlib.Path.home()/'.config/hypr'; h.mkdir(parents=True, exist_ok=True); " +
                "(h/'battery-sounds.json').write_text(sys.argv[1]); " +
                "(h/'notification-sounds.json').write_text(sys.argv[2])",
                JSON.stringify(win.batCfg, null, 2),
                JSON.stringify(win.notifCfg, null, 2)
            ];
            saveProc.running = false;
            saveProc.running = true;
            win.statusMsg = "Saved ✓";
            statusClearTimer.restart();
        }

        function playFile(path) {
            if (!path || path === "none") return;
            playProc.running = false;
            playProc.command = ["pw-play", path];
            playProc.running = true;
        }

        function testSelectedNotification() {
            let s = activeSlotObj;
            let p = currentPathForSlot(s);
            if (s.id === "bat_warn") {
                testNotifProc.command = ["notify-send", "-a", "Battery", "-i", "battery-caution-symbolic", "-u", "critical", "Low Battery (10%)", "Battery level at 10%. Connect charger soon."];
                playFile(p);
            } else if (s.id === "bat_crit") {
                testNotifProc.command = ["notify-send", "-a", "Battery", "-i", "battery-empty-symbolic", "-u", "critical", "Critical Battery (5%)", "Battery critically low. Connect charger now."];
                playFile(p);
            } else if (s.id === "bat_ac_in") {
                testNotifProc.command = ["notify-send", "-a", "Power", "-i", "battery-charging-symbolic", "AC Power Connected", "Switched to Balanced mode"];
                playFile(p);
            } else if (s.id === "bat_ac_out") {
                testNotifProc.command = ["notify-send", "-a", "Power", "-i", "battery-symbolic", "On Battery Power", "Switched to Power Saver mode"];
                playFile(p);
            } else if (s.id === "n_login") {
                playFile(p);
                return;
            } else if (s.id === "n_timer") {
                testNotifProc.command = ["notify-send", "-a", "Clock", "-i", "alarm-symbolic", "Timer Finished", "Countdown timer alert test"];
                playFile(p);
            } else if (s.id === "n_sara") {
                testNotifProc.command = ["notify-send", "-a", "Reminders", "-h", "string:category:Sara", "Sara", "Dinner date at 8:00 PM"];
            } else if (s.id === "n_marvel") {
                testNotifProc.command = ["notify-send", "-a", "Reminders", "-h", "string:category:Marvel", "Marvel", "Avengers: Doomsday premieres tonight"];
            } else if (s.id === "n_workshops") {
                testNotifProc.command = ["notify-send", "-a", "Reminders", "-h", "string:category:Workshops", "Workshop", "Design Systems workshop at 4:00 PM"];
            } else if (s.id === "n_community") {
                testNotifProc.command = ["notify-send", "-a", "Reminders", "-h", "string:category:Community", "Community", "Friends of Figma meetup at 6:00 PM"];
            } else if (s.id === "n_freelance") {
                testNotifProc.command = ["notify-send", "-a", "Reminders", "-h", "string:category:Free Lance", "Freelance", "Client deliverable due tomorrow"];
            } else if (s.id === "n_school") {
                testNotifProc.command = ["notify-send", "-a", "Reminders", "-h", "string:category:School", "School", "Troyanos game day at 7:00 PM"];
            } else if (s.id === "n_bean") {
                testNotifProc.command = ["notify-send", "-a", "Reminders", "-h", "string:category:Bean", "Bean", "Vet appointment for Bean at 5:30 PM"];
            } else if (s.id === "n_colgate") {
                testNotifProc.command = ["notify-send", "-a", "Reminders", "-h", "string:category:Colgate", "Colgate-Palmolive", "Quarterly Strategic Review at 2:00 PM"];
            } else if (s.id === "n_personal") {
                testNotifProc.command = ["notify-send", "-a", "Reminders", "-h", "string:category:Personal", "Personal Reminder", "Pick up fresh groceries & coffee beans"];
            } else if (s.id === "n_projects") {
                testNotifProc.command = ["notify-send", "-a", "Reminders", "-h", "string:category:Projects", "Project Sprint", "Deploy production release v2.4"];
            } else if (s.id === "n_health") {
                testNotifProc.command = ["notify-send", "-a", "Reminders", "-h", "string:category:Health", "Doctor Appointment", "Annual health checkup tomorrow at 10 AM"];
            } else if (s.id === "n_calgen") {
                testNotifProc.command = ["notify-send", "-a", "Calendar", "Calendar Event", "Upcoming calendar reminder"];
            } else if (s.id === "n_f1") {
                testNotifProc.command = ["notify-send", "-a", "F1", "-i", "flag-checkered", "Formula 1", "Grand Prix Race starting soon"];
            } else if (s.id === "n_agent") {
                testNotifProc.command = ["notify-send", "-a", "Antigravity", "Antigravity IDE", "Build succeeded in 1.4s (0 errors)."];
            } else if (s.id === "n_msg") {
                testNotifProc.command = ["notify-send", "-a", "Chromium", "-h", "string:origin:https://web.whatsapp.com", "WhatsApp", "Sofia: Hey, let's catch up later today!"];
            } else if (s.id === "n_media") {
                testNotifProc.command = ["notify-send", "-a", "Spotify", "Spotify", "Daft Punk • One More Time"];
            } else if (s.id === "n_sys") {
                testNotifProc.command = ["notify-send", "-a", "Hyprland", "Hyprland", "Workspace 2 active (Dual Monitor Layout)."];
            } else if (s.id === "n_crit") {
                testNotifProc.command = ["notify-send", "-a", "System", "-u", "critical", "System Security", "Critical kernel updates available."];
            } else {
                testNotifProc.command = ["notify-send", "-a", "CustomBuildScript", "Process Completed", "Compiled binary in 420ms."];
            }
            testNotifProc.running = false;
            testNotifProc.running = true;
        }

        function testAllNotifications() {
            allNotifProc.running = false;
            allNotifProc.running = true;
            win.statusMsg = "Testing all…";
            statusClearTimer.restart();
        }

        Timer {
            id: statusClearTimer
            interval: 2400
            onTriggered: win.statusMsg = ""
        }

        Process {
            id: themeProc
            command: ["cat", Quickshell.env("HOME") + "/.cache/quickshell-widget-theme"]
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    let v = text.trim();
                    if (v === "retro" || v === "glass") win.widgetTheme = v;
                }
            }
        }

        Process {
            id: listProc
            command: [
                "python3", "-c",
                "import json, pathlib; " +
                "h = pathlib.Path.home()/'.config/hypr'; " +
                "bcfg = json.loads((h/'battery-sounds.json').read_text()) if (h/'battery-sounds.json').exists() else {}; " +
                "ncfg = json.loads((h/'notification-sounds.json').read_text()) if (h/'notification-sounds.json').exists() else {}; " +
                "dirs = [(" +
                    "'Apple / Custom', pathlib.Path.home()/'.local/share/sounds'), " +
                    "('macOS', pathlib.Path.home()/'.local/share/sounds/macos'), " +
                    "('Alerts', pathlib.Path.home()/'.local/share/sounds/alerts'), " +
                    "('System', pathlib.Path('/usr/share/sounds/freedesktop/stereo'))" +
                "]; " +
                "items = [{'name': 'Mute (No sound)', 'group': 'Mute', 'path': 'none'}, " +
                    "{'name': 'Inherit (Cal: General / Default)', 'group': 'Fallback', 'path': ''}]; " +
                "seen = set(); " +
                "[(items.append({'name': f.name, 'group': grp, 'path': str(f)}), seen.add(str(f))) for grp, d in dirs if d.exists() for f in sorted(d.iterdir()) if f.is_file() and f.suffix in ('.oga', '.wav', '.ogg') and not f.name.startswith('audio-channel') and not f.name.startswith('button-pressed') and str(f) not in seen]; " +
                "print(json.dumps({'bat': bcfg, 'notif': ncfg, 'items': items}))"
            ]
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        let d = JSON.parse(text);
                        if (d.bat && Object.keys(d.bat).length > 0) win.batCfg = Object.assign({}, win.batCfg, d.bat);
                        if (d.notif && Object.keys(d.notif).length > 0) win.notifCfg = Object.assign({}, win.notifCfg, d.notif);
                        win.soundList = d.items || [];
                    } catch(e) {}
                }
            }
        }

        Process { id: playProc }
        Process { id: saveProc }
        Process { id: testNotifProc }
        Process {
            id: allNotifProc
            command: ["/home/ferram/.local/bin/test-all-notifications"]
        }

        // Local retro kit — the shared components/ dir can't be imported here
        // (qs -p would watch member files that pull in Theme.qml)
        component RetroMetalButton: Rectangle {
            property bool isRetro: false
            property bool isLight: false
            property bool hovered: false
            property bool pressed: false
            property bool danger: false
            property real retroRadius: 7
            property color accentEdge: "#00000000"

            radius: retroRadius
            color: "transparent"
            border.color: accentEdge.a > 0 ? accentEdge : "#32527e"
            border.width: 1.2
            gradient: Gradient {
                GradientStop { position: 0.0; color: faceBtn.danger ? (faceBtn.hovered ? "#ff9c8f" : "#f2837a") : (faceBtn.hovered ? "#9ebae0" : "#84a6d1") }
                GradientStop { position: 0.49; color: faceBtn.danger ? (faceBtn.hovered ? "#f17364" : "#db564a") : (faceBtn.hovered ? "#6e93c2" : "#5b83b6") }
                GradientStop { position: 0.50; color: faceBtn.danger ? (faceBtn.hovered ? "#e15343" : "#c94536") : (faceBtn.hovered ? "#527db0" : "#4870a6") }
                GradientStop { position: 1.0; color: faceBtn.danger ? (faceBtn.hovered ? "#c23b2d" : "#a93227") : (faceBtn.hovered ? "#4a73a8" : "#3f6599") }
            }
            id: faceBtn

            Rectangle {
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                anchors.margins: 1.5
                height: Math.max(3, parent.height * 0.44)
                radius: Math.max(1.5, Math.min(faceBtn.radius - 1, height / 2))
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.30) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.03) }
                }
            }

            scale: faceBtn.pressed ? 0.96 : 1.0
            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }

        component RetroWell: Rectangle {
            property bool isRetro: true
            property bool isLight: false
            property bool hovered: false

            radius: 8
            color: hovered ? "#141e2c" : "#0b111a"
            border.color: "#334155"
            border.width: 1.2

            Rectangle {
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                anchors.margins: 2
                height: Math.min(10, parent.height * 0.30)
                radius: Math.max(0, parent.radius - 2)
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.34) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                anchors.margins: 2
                height: 1; radius: 0.5
                color: Qt.rgba(1, 1, 1, 0.10)
            }
        }

        // Shared inline components for the glass skin
        component GlassPanel: Rectangle {
            property real r: 14
            radius: r
            color: Qt.rgba(1, 1, 1, 0.045)
            border.color: Qt.rgba(1, 1, 1, 0.09)
            border.width: 1
            // top sheen
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.leftMargin: parent.radius * 0.6; anchors.rightMargin: parent.radius * 0.6
                height: 1; radius: 0.5
                color: Qt.rgba(1, 1, 1, 0.16)
            }
        }

        component GlassPill: Rectangle {
            property bool hovered: false
            property bool pressed: false
            property color accent: "#3b82f6"
            property bool active: false
            radius: height / 2
            color: active ? win.slotColor({ "color": accent }, 0.85)
                : pressed ? Qt.rgba(1, 1, 1, 0.14)
                : hovered ? Qt.rgba(1, 1, 1, 0.10)
                : Qt.rgba(1, 1, 1, 0.055)
            border.color: active ? accent : (hovered ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.12))
            border.width: 1
            Behavior on color { ColorAnimation { duration: 120 } }
        }

        component ActionButton: Item {
            property string label: ""
            property string glyph: ""
            property color accent: "#3b82f6"
            property bool active: false
            signal clicked()
            implicitHeight: 32
            GlassPill {
                anchors.fill: parent
                visible: !win.isRetro
                hovered: btnMa.containsMouse; pressed: btnMa.pressed
                accent: parent.accent; active: parent.active
            }
            RetroMetalButton {
                anchors.fill: parent
                visible: win.isRetro
                isRetro: true; isLight: false
                hovered: btnMa.containsMouse; pressed: btnMa.pressed
                retroRadius: 7
                accentEdge: parent.active ? parent.accent : (btnMa.containsMouse ? "#3b82f6" : "#475569")
            }
            Row {
                anchors.centerIn: parent
                spacing: 5
                Text {
                    visible: parent.parent.glyph !== ""
                    text: parent.parent.glyph
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: parent.parent.active || !win.isRetro ? "#ffffff" : "#f8fafc"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: parent.parent.label
                    color: parent.parent.active || !win.isRetro ? "#ffffff" : "#f8fafc"
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            MouseArea {
                id: btnMa
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: parent.clicked()
            }
        }

        // Panel background: glass card or retro well depending on mode
        component Panel: Item {
            property real r: 14
            default property alias content: holder.data
            GlassPanel { anchors.fill: parent; r: parent.r; visible: !win.isRetro }
            RetroWell {
                anchors.fill: parent
                visible: win.isRetro
                isRetro: true; isLight: false
                radius: parent.r
            }
            Item { id: holder; anchors.fill: parent }
        }

        // =====================  FRAME  =====================
        Rectangle {
            anchors.fill: parent
            anchors.margins: win.isRetro ? 0 : 8
            radius: win.isRetro ? 16 : 20
            color: "transparent"
            clip: true

            // Retro brushed-metal frame (local — WidgetThemeBackdrop pulls in
            // Theme.qml via ../theme, which would watch-reload this window)
            Rectangle {
                anchors.fill: parent
                visible: win.isRetro
                radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#1a2636" }
                    GradientStop { position: 1.0; color: "#0e151f" }
                }
                border.color: Qt.rgba(1, 1, 1, 0.18)
                border.width: 1

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    height: 46
                    radius: parent.parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#4a6d94" }
                        GradientStop { position: 0.45; color: "#3b5978" }
                        GradientStop { position: 0.55; color: "#1e324a" }
                        GradientStop { position: 1.0; color: "#162536" }
                    }
                    Rectangle {
                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                        anchors.margins: 1.5
                        height: 18
                        radius: 6
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.38) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.06) }
                        }
                    }
                }
            }

            // Glass body
            Rectangle {
                anchors.fill: parent
                visible: !win.isRetro
                radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(0.10, 0.12, 0.19, 0.94) }
                    GradientStop { position: 0.5; color: Qt.rgba(0.07, 0.08, 0.13, 0.95) }
                    GradientStop { position: 1.0; color: Qt.rgba(0.05, 0.06, 0.10, 0.96) }
                }
                border.color: Qt.rgba(1, 1, 1, 0.14)
                border.width: 1
            }
            // Glass top hairline sheen
            Rectangle {
                visible: !win.isRetro
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.leftMargin: 24; anchors.rightMargin: 24
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.35) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0
                z: 2

                // =====================  TITLE BAR  =====================
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: win.isRetro ? 46 : 60

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 16
                        spacing: 12

                        // Icon badge
                        Rectangle {
                            width: win.isRetro ? 26 : 36
                            height: win.isRetro ? 26 : 36
                            radius: win.isRetro ? 7 : 11
                            border.color: win.isRetro ? "#94a3b8" : Qt.rgba(1, 1, 1, 0.22)
                            border.width: 1
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#60a5fa" }
                                GradientStop { position: 0.5; color: "#2563eb" }
                                GradientStop { position: 1.0; color: "#1e3a8a" }
                            }
                            Text {
                                anchors.centerIn: parent
                                text: "󰑐"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: win.isRetro ? 14 : 18
                                color: "#ffffff"
                            }
                        }

                        Column {
                            spacing: 0
                            Layout.fillWidth: true
                            Text {
                                text: "Sound & Alert Preferences"
                                color: "#ffffff"
                                font.family: theme.fontFamily
                                font.pixelSize: win.isRetro ? 14 : 16
                                font.weight: Font.Bold
                            }
                            Text {
                                visible: !win.isRetro
                                text: "Per-category alert sounds · empty slots inherit Cal: General → Default"
                                color: "#8b95a5"
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                            }
                        }

                        Text {
                            visible: win.statusMsg !== ""
                            text: win.statusMsg
                            color: "#4ade80"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Item {
                            width: win.isRetro ? 26 : 32
                            height: win.isRetro ? 26 : 32
                            GlassPill {
                                anchors.fill: parent
                                visible: !win.isRetro
                                hovered: closeMa.containsMouse; pressed: closeMa.pressed
                                accent: "#ef4444"
                                border.color: closeMa.containsMouse ? Qt.rgba(0.96, 0.42, 0.42, 0.65) : Qt.rgba(1, 1, 1, 0.14)
                                color: closeMa.containsMouse ? Qt.rgba(0.94, 0.27, 0.27, 0.30) : Qt.rgba(1, 1, 1, 0.055)
                            }
                            RetroMetalButton {
                                anchors.fill: parent
                                visible: win.isRetro
                                isRetro: true; isLight: false
                                hovered: closeMa.containsMouse; pressed: closeMa.pressed
                                retroRadius: 13
                                accentEdge: closeMa.containsMouse ? "#ef4444" : "#475569"
                            }
                            Text { anchors.centerIn: parent; text: "✕"; color: "#ffffff"; font.pixelSize: 11; font.weight: Font.Bold }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Qt.quit() }
                        }
                    }
                }

                // Divider under title (glass only; retro frame already has one)
                Rectangle {
                    visible: !win.isRetro
                    Layout.fillWidth: true
                    Layout.leftMargin: 18; Layout.rightMargin: 18
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.07)
                }

                // =====================  MAIN CONTENT  =====================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: win.isRetro ? 14 : 16
                    Layout.topMargin: win.isRetro ? 14 : 12
                    spacing: 14

                    // ---------- LEFT: categories ----------
                    Panel {
                        Layout.preferredWidth: win.isRetro ? 238 : 306
                        Layout.fillHeight: true
                        r: win.isRetro ? 10 : 14

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: win.isRetro ? 10 : 12
                            spacing: 8

                            Text {
                                text: "CATEGORIES"
                                color: win.isRetro ? "#94a3b8" : "#7c8aa0"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                font.letterSpacing: 1.2
                                Layout.leftMargin: 6
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 3
                                model: win.slots
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isSel: modelData.id === win.selectedSlot
                                    readonly property string curPath: win.currentPathForSlot(modelData)
                                    readonly property string resolvedPath: win.resolvedPathForSlot(modelData)
                                    readonly property bool inherits: win.slotInherits(modelData)
                                    width: ListView.view.width
                                    height: win.isRetro ? 44 : 50
                                    radius: win.isRetro ? 7 : 10
                                    color: isSel
                                        ? (win.isRetro
                                            ? win.slotColor(modelData, 0.22)
                                            : win.slotColor(modelData, 0.16))
                                        : (slotMa.containsMouse ? Qt.rgba(1, 1, 1, 0.055) : "transparent")
                                    border.color: isSel ? win.slotColor(modelData, win.isRetro ? 1.0 : 0.55) : (slotMa.containsMouse && win.isRetro ? "#334155" : "transparent")
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 10

                                        // Glass: tinted icon chip · Retro: accent dot
                                        Rectangle {
                                            visible: !win.isRetro
                                            width: 32; height: 32; radius: 9
                                            color: win.slotColor(modelData, isSel ? 0.30 : 0.16)
                                            border.color: win.slotColor(modelData, isSel ? 0.75 : 0.35)
                                            border.width: 1
                                            Layout.alignment: Qt.AlignVCenter
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.icon || "󰝖"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 16
                                                color: isSel ? "#ffffff" : modelData.color
                                            }
                                        }
                                        Rectangle {
                                            visible: win.isRetro
                                            width: 10; height: 10; radius: 5
                                            color: modelData.color
                                            Layout.alignment: Qt.AlignVCenter
                                        }

                                        Column {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: modelData.label
                                                color: "#f8fafc"
                                                font.family: theme.fontFamily
                                                font.pixelSize: 12
                                                font.weight: isSel ? Font.Bold : Font.DemiBold
                                                elide: Text.ElideRight
                                                width: parent.width
                                            }
                                            Text {
                                                text: inherits
                                                    ? ("Inherit · " + win.shortSoundName(resolvedPath))
                                                    : win.shortSoundName(curPath)
                                                color: curPath ? "#94a3b8" : (inherits && resolvedPath ? "#7c8db0" : "#5b6678")
                                                font.italic: inherits
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                                width: parent.width
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: slotMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.selectedSlot = modelData.id
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: win.isRetro ? "#1e293b" : Qt.rgba(1, 1, 1, 0.07) }

                            ActionButton {
                                Layout.fillWidth: true
                                Layout.preferredHeight: win.isRetro ? 32 : 36
                                label: "Test Category"
                                glyph: "󰝖"
                                accent: win.activeSlotObj.color
                                onClicked: win.testSelectedNotification()
                            }

                            ActionButton {
                                Layout.fillWidth: true
                                Layout.preferredHeight: win.isRetro ? 32 : 36
                                label: "Test All (Demo)"
                                glyph: "󰑐"
                                accent: "#3b82f6"
                                onClicked: win.testAllNotifications()
                            }
                        }
                    }

                    // ---------- RIGHT: header + search + sounds ----------
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 10

                        // Selected category header
                        Panel {
                            Layout.fillWidth: true
                            Layout.preferredHeight: win.isRetro ? 52 : 66
                            r: win.isRetro ? 9 : 14

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 12

                                Rectangle {
                                    visible: !win.isRetro
                                    width: 40; height: 40; radius: 11
                                    color: win.slotColor(win.activeSlotObj, 0.22)
                                    border.color: win.slotColor(win.activeSlotObj, 0.6)
                                    border.width: 1
                                    Layout.alignment: Qt.AlignVCenter
                                    Text {
                                        anchors.centerIn: parent
                                        text: win.activeSlotObj.icon || "󰝖"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 20
                                        color: "#ffffff"
                                    }
                                }
                                Rectangle {
                                    visible: win.isRetro
                                    width: 12; height: 12; radius: 6
                                    color: win.activeSlotObj.color
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text {
                                        text: win.activeSlotObj.label
                                        color: "#f8fafc"
                                        font.family: theme.fontFamily
                                        font.pixelSize: win.isRetro ? 14 : 15
                                        font.weight: Font.Bold
                                    }
                                    Text {
                                        text: win.activeSlotObj.sub + "  ·  " + (win.slotInherits(win.activeSlotObj)
                                            ? ("Inherits " + win.inheritSourceLabel(win.activeSlotObj) + ": " + win.shortSoundName(win.resolvedPathForSlot(win.activeSlotObj)))
                                            : ("Current: " + win.shortSoundName(win.currentPathForSlot(win.activeSlotObj))))
                                        color: "#94a3b8"
                                        font.family: theme.fontFamily
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                        width: parent.width
                                    }
                                }

                                // Active sound chip (glass only)
                                Rectangle {
                                    visible: !win.isRetro
                                    height: 26
                                    width: chipTxt.implicitWidth + 26
                                    radius: 13
                                    color: win.slotColor(win.activeSlotObj, 0.18)
                                    border.color: win.slotColor(win.activeSlotObj, 0.5)
                                    border.width: 1
                                    Layout.alignment: Qt.AlignVCenter
                                    Text {
                                        id: chipTxt
                                        anchors.centerIn: parent
                                        text: win.slotInherits(win.activeSlotObj) ? "INHERITED" : "CUSTOM"
                                        color: win.activeSlotObj.color
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        font.letterSpacing: 0.8
                                    }
                                }
                            }
                        }

                        // Search
                        Panel {
                            Layout.fillWidth: true
                            Layout.preferredHeight: win.isRetro ? 36 : 42
                            r: win.isRetro ? 8 : 21

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 9

                                Text { text: "󰍉"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15; color: "#64748b" }

                                TextInput {
                                    id: searchBox
                                    Layout.fillWidth: true
                                    color: "#f8fafc"
                                    font.family: theme.fontFamily
                                    font.pixelSize: 13
                                    clip: true
                                    onTextChanged: win.searchQuery = text

                                    Text {
                                        visible: searchBox.text.length === 0
                                        text: "Search sounds (e.g. apple, piano, macos, bell)..."
                                        color: "#64748b"
                                        font.family: theme.fontFamily
                                        font.pixelSize: 12
                                    }
                                }

                                Text {
                                    visible: searchBox.text.length > 0
                                    text: "✕"
                                    color: "#64748b"
                                    font.pixelSize: 11
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: searchBox.text = ""
                                    }
                                }
                            }
                        }

                        // Sound list
                        Panel {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            r: win.isRetro ? 10 : 14
                            clip: true

                            ListView {
                                anchors.fill: parent
                                anchors.margins: win.isRetro ? 8 : 8
                                clip: true
                                spacing: 4
                                model: win.filteredSounds
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property string activePath: win.currentPathForSlot(win.activeSlotObj)
                                    readonly property bool isAssigned: modelData.path === activePath
                                    readonly property bool isMuteRow: modelData.path === "none"
                                    width: ListView.view.width
                                    height: win.isRetro ? 40 : 44
                                    radius: win.isRetro ? 7 : 10
                                    color: isAssigned
                                        ? win.slotColor(win.activeSlotObj, win.isRetro ? 0.18 : 0.15)
                                        : (rowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : (win.isRetro ? Qt.rgba(1, 1, 1, 0.02) : "transparent"))
                                    border.color: isAssigned ? win.slotColor(win.activeSlotObj, win.isRetro ? 1.0 : 0.55) : (rowMa.containsMouse && win.isRetro ? "#334155" : "transparent")
                                    border.width: 1

                                    MouseArea { id: rowMa; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 10

                                        // Play button (hidden for Inherit row)
                                        Item {
                                            visible: modelData.path !== ""
                                            width: 30; height: 30
                                            GlassPill {
                                                anchors.fill: parent
                                                visible: !win.isRetro
                                                hovered: playMa.containsMouse; pressed: playMa.pressed
                                                accent: "#60a5fa"
                                            }
                                            RetroMetalButton {
                                                visible: win.isRetro
                                                anchors.fill: parent
                                                isRetro: true; isLight: false
                                                hovered: playMa.containsMouse; pressed: playMa.pressed
                                                retroRadius: 6
                                                accentEdge: playMa.containsMouse ? "#3b82f6" : "#475569"
                                            }
                                            Text { anchors.centerIn: parent; text: "▶"; color: "#f8fafc"; font.pixelSize: 10 }
                                            MouseArea {
                                                id: playMa
                                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: win.playFile(modelData.path)
                                            }
                                        }
                                        // Mute glyph
                                        Text {
                                            visible: modelData.path === "none"
                                            text: "󰖁"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 15
                                            color: "#64748b"
                                            Layout.preferredWidth: 30
                                            horizontalAlignment: Text.AlignHCenter
                                        }
                                        // Inherit glyph
                                        Text {
                                            visible: modelData.path === ""
                                            text: "󰌷"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 15
                                            color: "#7c8db0"
                                            Layout.preferredWidth: 30
                                            horizontalAlignment: Text.AlignHCenter
                                        }

                                        Text {
                                            text: modelData.name
                                            color: "#f1f5f9"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Rectangle {
                                            height: 20
                                            width: grpTxt.implicitWidth + 14
                                            radius: win.isRetro ? 5 : 10
                                            color: win.isRetro ? "#1e293b" : Qt.rgba(1, 1, 1, 0.06)
                                            border.color: win.isRetro ? "#334155" : Qt.rgba(1, 1, 1, 0.10)
                                            border.width: 1
                                            Text {
                                                id: grpTxt
                                                anchors.centerIn: parent
                                                text: modelData.group || ""
                                                color: "#94a3b8"
                                                font.family: theme.fontFamily
                                                font.pixelSize: 10
                                            }
                                        }

                                        ActionButton {
                                            Layout.preferredWidth: 86
                                            Layout.preferredHeight: 30
                                            label: isAssigned ? "Active ✓" : "Assign"
                                            accent: win.activeSlotObj.color
                                            active: isAssigned
                                            onClicked: win.assignToSelected(modelData.path)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
