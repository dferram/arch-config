import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "./theme"
import "./components"

ShellRoot {
    FloatingWindow {
        id: win
        title: "Sound & Alert Preferences"
        implicitWidth: 780
        implicitHeight: 580
        visible: true
        color: "#090d14"

        Theme { id: theme; isLight: false }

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
            { id: "bat_warn",    label: "Battery 10%",          sub: "Low level",            target: "bat",   key: "warning",         color: "#f59e0b", iconPath: "file:///home/ferram/.local/share/icons/battery-warning.svg", glyph: "" },
            { id: "bat_crit",    label: "Battery 5%",           sub: "Critical level",       target: "bat",   key: "critical",        color: "#ef4444", iconPath: "file:///home/ferram/.local/share/icons/battery-warning.svg", glyph: "" },
            { id: "bat_ac_in",   label: "Charger Connected",    sub: "AC power plugged",     target: "bat",   key: "ac_connected",    color: "#22c55e", iconPath: "file:///home/ferram/.local/share/icons/battery-charging.svg", glyph: "" },
            { id: "bat_ac_out",  label: "Charger Disconnected", sub: "Switched to battery",  target: "bat",   key: "ac_disconnected", color: "#fb923c", iconPath: "file:///home/ferram/.local/share/icons/battery.svg", glyph: "" },
            { id: "n_login",     label: "Login / Startup",      sub: "On session login",     target: "notif", key: "login",           color: "#38bdf8", iconPath: "", glyph: "󰍂" },
            { id: "n_timer",     label: "Timers / Alarms",      sub: "Countdown finished",   target: "notif", key: "timer",           color: "#eab308", iconPath: "", glyph: "󰀠" },
            { id: "n_sara",      label: "Cal: Sara",            sub: "Sara reminders",       target: "notif", key: "cal_sara",        color: "#ff2d55", iconPath: "file:///home/ferram/Personal/dotfiles/.config/quickshell/icons/holiday-heart.svg", glyph: "" },
            { id: "n_marvel",    label: "Cal: Marvel",          sub: "Marvel & Doomsday",    target: "notif", key: "cal_marvel",      color: "#10b981", iconPath: "file:///home/ferram/Personal/dotfiles/.config/quickshell/icons/marvel.svg", glyph: "" },
            { id: "n_colgate",   label: "Cal: Colgate",         sub: "Colgate reminders",    target: "notif", key: "cal_colgate",     color: "#ef4444", iconPath: "file:///home/ferram/.local/share/icons/cp.svg", glyph: "" },
            { id: "n_personal",  label: "Cal: Personal",        sub: "Personal reminders",   target: "notif", key: "cal_personal",    color: "#f97316", iconPath: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%23f97316' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2'/><circle cx='12' cy='7' r='4'/></svg>", glyph: "" },
            { id: "n_projects",  label: "Cal: Projects",        sub: "Project milestones",   target: "notif", key: "cal_projects",    color: "#14b8a6", iconPath: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%2314b8a6' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'><path d='m18 16 4-4-4-4'/><path d='m6 8-4 4 4 4'/><path d='m14.5 4-5 16'/></svg>", glyph: "" },
            { id: "n_health",    label: "Cal: Health",          sub: "Doctor & health",      target: "notif", key: "cal_health",      color: "#10b981", iconPath: "file:///home/ferram/.local/share/icons/heart.svg", glyph: "" },
            { id: "n_workshops", label: "Cal: Workshops",       sub: "Workshops & classes",  target: "notif", key: "cal_workshops",   color: "#8b5cf6", iconPath: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%238b5cf6' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='M2 3h20'/><path d='M21 3v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V3'/><path d='m7 21 5-5 5 5'/></svg>", glyph: "" },
            { id: "n_community", label: "Cal: Community",       sub: "Meetups & events",     target: "notif", key: "cal_community",   color: "#f59e0b", iconPath: "file:///home/ferram/Personal/dotfiles/.config/quickshell/icons/community-default.svg", glyph: "" },
            { id: "n_freelance", label: "Cal: Freelance",       sub: "Client work",          target: "notif", key: "cal_freelance",   color: "#06b6d4", iconPath: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='%2306b6d4' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'><path d='m18 16 4-4-4-4'/><path d='m6 8-4 4 4 4'/><path d='m14.5 4-5 16'/></svg>", glyph: "" },
            { id: "n_school",    label: "Cal: School",          sub: "School & Troyanos",    target: "notif", key: "cal_school",      color: "#a855f7", iconPath: "file:///home/ferram/.local/share/icons/troyanos.svg", glyph: "" },
            { id: "n_bean",      label: "Cal: Bean",            sub: "Bean reminders",       target: "notif", key: "cal_bean",        color: "#d98a3c", iconPath: "file:///home/ferram/Personal/dotfiles/.config/quickshell/icons/bean.svg", glyph: "" },
            { id: "n_nba",       label: "Cal: NBA",             sub: "NBA game reminders",   target: "notif", key: "cal_nba",         color: "#1d428a", iconPath: "file:///home/ferram/.local/share/icons/nba.svg", glyph: "" },
            { id: "n_calgen",    label: "Cal: General",         sub: "Other calendar events",target: "notif", key: "cal_general",     color: "#60a5fa", iconPath: "file:///home/ferram/.local/share/icons/google-calendar.svg", glyph: "" },
            { id: "n_msg",       label: "Social / Messages",    sub: "WhatsApp, IG, TG, DC", target: "notif", key: "message",         color: "#25d366", iconPath: "file:///home/ferram/.local/share/icons/whatsapp.svg", glyph: "" },
            { id: "n_agent",     label: "AI Agents",            sub: "Claude / Agy / Devin", target: "notif", key: "agent",           color: "#8b5cf6", iconPath: "file:///home/ferram/.local/share/icons/antigravity.png", glyph: "" },
            { id: "n_media",     label: "Browsers / Media",     sub: "Chrome, Spotify, YT",  target: "notif", key: "media_browser",   color: "#ec4899", iconPath: "file:///home/ferram/.local/share/icons/spotify.svg", glyph: "" },
            { id: "n_sys",       label: "System / Hyprland",    sub: "BT, WiFi, Audio, WS",  target: "notif", key: "system",          color: "#06b6d4", iconPath: "", glyph: "󰌢" },
            { id: "n_f1",        label: "F1 / Sports",          sub: "Grand Prix & sessions",target: "notif", key: "f1",              color: "#e10600", iconPath: "file:///home/ferram/.local/share/icons/f1-white.svg", glyph: "" },
            { id: "n_crit",      label: "Critical Alerts",      sub: "High urgency",         target: "notif", key: "critical",        color: "#f97316", iconPath: "", glyph: "󰀪" },
            { id: "n_default",   label: "General / Fallback",   sub: "Other applications",   target: "notif", key: "default",         color: "#94a3b8", iconPath: "file:///home/ferram/.local/share/icons/arch.svg", glyph: "" }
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

        function currentPathForSlot(slotObj) {
            if (!slotObj) return "";
            let v = (slotObj.target === "bat") ? batCfg[slotObj.key] : notifCfg[slotObj.key];
            return v || "";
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
                    "('System', pathlib.Path('/usr/share/sounds/freedesktop/stereo'))" +
                "]; " +
                "items = [{'name': 'Mute (No sound)', 'group': 'Mute', 'path': 'none'}]; " +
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

        // Mac OS X Brushed Metal / Aqua Retro Window Frame
        Rectangle {
            anchors.fill: parent
            radius: 16
            color: "transparent"
            clip: true

            WidgetThemeBackdrop {
                widgetTheme: "retro"
                widgetColorMode: "dark"
                cardRadius: 16
                retroHeaderHeight: 46
                retroHeaderTop: "#3b5978"
                retroHeaderBot: "#1e324a"
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0
                z: 2

                // Retro Title Bar (46px)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 14
                        spacing: 10

                        // Glossy Aqua Sound Icon Badge
                        Rectangle {
                            width: 26; height: 26; radius: 7
                            border.color: "#94a3b8"; border.width: 1
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#60a5fa" }
                                GradientStop { position: 0.5; color: "#2563eb" }
                                GradientStop { position: 1.0; color: "#1e3a8a" }
                            }
                            Text {
                                anchors.centerIn: parent
                                text: "󰕾"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 14
                                color: "#ffffff"
                            }
                        }

                        Text {
                            text: "Sound & Alert Preferences"
                            color: "#ffffff"
                            font.family: theme.fontFamily
                            font.pixelSize: 14
                            font.weight: Font.Bold
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: win.statusMsg !== ""
                            text: win.statusMsg
                            color: "#4ade80"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        RetroMetalButton {
                            width: 26; height: 26
                            isRetro: true; isLight: false
                            hovered: closeMa.containsMouse; pressed: closeMa.pressed
                            retroRadius: 13
                            accentEdge: closeMa.containsMouse ? "#ef4444" : "#475569"
                            Text { anchors.centerIn: parent; text: "✕"; color: "#ffffff"; font.pixelSize: 11; font.weight: Font.Bold }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Qt.quit() }
                        }
                    }
                }

                // Main Content Area
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 14
                    spacing: 12

                    // LEFT SIDEBAR: Recessed RetroWell for Categories
                    RetroWell {
                        Layout.preferredWidth: 238
                        Layout.fillHeight: true
                        isRetro: true
                        isLight: false
                        radius: 10

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            Text {
                                text: "CATEGORIES"
                                color: "#94a3b8"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                font.letterSpacing: 1.0
                                Layout.leftMargin: 4
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 4
                                model: win.slots
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isSel: modelData.id === win.selectedSlot
                                    readonly property string curPath: win.currentPathForSlot(modelData)
                                    width: ListView.view.width
                                    height: 44
                                    radius: 7
                                    color: isSel
                                        ? Qt.rgba(Qt.color(modelData.color).r, Qt.color(modelData.color).g, Qt.color(modelData.color).b, 0.22)
                                        : (slotMa.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                                    border.color: isSel ? modelData.color : (slotMa.containsMouse ? "#334155" : "transparent")
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        Rectangle {
                                            width: 24; height: 24; radius: 6
                                            color: Qt.rgba(Qt.color(modelData.color).r, Qt.color(modelData.color).g, Qt.color(modelData.color).b, 0.18)
                                            border.color: Qt.rgba(Qt.color(modelData.color).r, Qt.color(modelData.color).g, Qt.color(modelData.color).b, 0.50)
                                            border.width: 1

                                            Image {
                                                anchors.centerIn: parent
                                                visible: (modelData.iconPath || "") !== ""
                                                width: 15; height: 15
                                                sourceSize: Qt.size(30, 30)
                                                source: modelData.iconPath || ""
                                                fillMode: Image.PreserveAspectFit
                                                mipmap: true; smooth: true
                                            }
                                            Text {
                                                anchors.centerIn: parent
                                                visible: (modelData.iconPath || "") === ""
                                                text: modelData.glyph || "󰂚"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 13
                                                color: modelData.color
                                            }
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
                                            }
                                            Text {
                                                text: win.shortSoundName(curPath)
                                                color: curPath ? "#94a3b8" : "#64748b"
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

                            Rectangle { Layout.fillWidth: true; height: 1; color: "#1e293b" }

                            RetroMetalButton {
                                Layout.fillWidth: true
                                height: 32
                                isRetro: true; isLight: false
                                hovered: testOneMa.containsMouse; pressed: testOneMa.pressed
                                retroRadius: 7
                                accentEdge: win.activeSlotObj.color
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰂚 Test Category"
                                    color: "#f8fafc"
                                    font.family: theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    id: testOneMa
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: win.testSelectedNotification()
                                }
                            }

                            RetroMetalButton {
                                Layout.fillWidth: true
                                height: 32
                                isRetro: true; isLight: false
                                hovered: testAllMa.containsMouse; pressed: testAllMa.pressed
                                retroRadius: 7
                                accentEdge: "#3b82f6"
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰂞 Test All (Demo)"
                                    color: "#93c5fd"
                                    font.family: theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: testAllMa
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: win.testAllNotifications()
                                }
                            }
                        }
                    }

                    // RIGHT PANEL: Active Category Summary + Search + Sound List
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 10

                        // Selected category header well
                        RetroWell {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 52
                            isRetro: true; isLight: false
                            radius: 9

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                Rectangle {
                                    width: 30; height: 30; radius: 7
                                    color: Qt.rgba(Qt.color(win.activeSlotObj.color).r, Qt.color(win.activeSlotObj.color).g, Qt.color(win.activeSlotObj.color).b, 0.20)
                                    border.color: win.activeSlotObj.color; border.width: 1
                                    Image {
                                        anchors.centerIn: parent
                                        visible: (win.activeSlotObj.iconPath || "") !== ""
                                        width: 18; height: 18; sourceSize: Qt.size(36, 36)
                                        source: win.activeSlotObj.iconPath || ""
                                        fillMode: Image.PreserveAspectFit; mipmap: true; smooth: true
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: (win.activeSlotObj.iconPath || "") === ""
                                        text: win.activeSlotObj.glyph || "󰂚"
                                        font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15
                                        color: win.activeSlotObj.color
                                    }
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text {
                                        text: win.activeSlotObj.label
                                        color: "#f8fafc"
                                        font.family: theme.fontFamily
                                        font.pixelSize: 14
                                        font.weight: Font.Bold
                                    }
                                    Text {
                                        text: win.activeSlotObj.sub + "  ·  Current: " + win.shortSoundName(win.currentPathForSlot(win.activeSlotObj))
                                        color: "#94a3b8"
                                        font.family: theme.fontFamily
                                        font.pixelSize: 11
                                    }
                                }
                            }
                        }

                        // Search bar well
                        RetroWell {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            isRetro: true; isLight: false
                            radius: 8

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 8

                                Text { text: "󰍉"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14; color: "#64748b" }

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
                            }
                        }

                        // Sound List well
                        RetroWell {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            isRetro: true; isLight: false
                            radius: 10
                            clip: true

                            ListView {
                                anchors.fill: parent
                                anchors.margins: 8
                                clip: true
                                spacing: 5
                                model: win.filteredSounds
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property string activePath: win.currentPathForSlot(win.activeSlotObj)
                                    readonly property bool isAssigned: modelData.path === activePath
                                    width: ListView.view.width
                                    height: 40
                                    radius: 7
                                    color: isAssigned
                                        ? Qt.rgba(Qt.color(win.activeSlotObj.color).r, Qt.color(win.activeSlotObj.color).g, Qt.color(win.activeSlotObj.color).b, 0.18)
                                        : (rowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.02))
                                    border.color: isAssigned ? win.activeSlotObj.color : (rowMa.containsMouse ? "#334155" : "transparent")
                                    border.width: 1

                                    MouseArea { id: rowMa; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        RetroMetalButton {
                                            visible: modelData.path !== ""
                                            width: 28; height: 26
                                            isRetro: true; isLight: false
                                            hovered: playMa.containsMouse; pressed: playMa.pressed
                                            retroRadius: 6
                                            accentEdge: playMa.containsMouse ? "#3b82f6" : "#475569"
                                            Text { anchors.centerIn: parent; text: "▶"; color: "#f8fafc"; font.pixelSize: 10 }
                                            MouseArea {
                                                id: playMa
                                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: win.playFile(modelData.path)
                                            }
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
                                            width: grpTxt.implicitWidth + 12
                                            radius: 5
                                            color: "#1e293b"
                                            border.color: "#334155"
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

                                        RetroMetalButton {
                                            width: 78; height: 26
                                            isRetro: true; isLight: false
                                            hovered: assignMa.containsMouse; pressed: assignMa.pressed
                                            retroRadius: 6
                                            accentEdge: isAssigned ? win.activeSlotObj.color : "#475569"
                                            Text {
                                                anchors.centerIn: parent
                                                text: isAssigned ? "Active ✓" : "Assign"
                                                color: isAssigned ? "#ffffff" : "#e2e8f0"
                                                font.family: theme.fontFamily
                                                font.pixelSize: 11
                                                font.weight: Font.Bold
                                            }
                                            MouseArea {
                                                id: assignMa
                                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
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
}
