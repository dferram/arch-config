import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "./theme"
import "./components"

ShellRoot {
    FloatingWindow {
        id: win
        title: "Settings"
        implicitWidth: 980
        implicitHeight: 640
        visible: true
        color: "#080b12"

        Theme { id: theme; isLight: false }

        property string widgetTheme: "glass"
        readonly property bool isRetro: widgetTheme === "retro"
        property string widgetColorMode: "dark"
        property string currentPage: "appearance"
        property string statusMsg: ""

        // ---------------- Data state ----------------
        property var wallList: []
        property string currentWall: ""
        property bool hasExternal: false
        property string primaryName: "eDP-1"
        property string externalName: "HDMI-A-1"
        property string externalDesc: "External Monitor"
        property string currentPosition: "right"
        property bool dndOn: false
        property bool nightOn: false
        property int nightTemp: 4200

        readonly property var navItems: [
            { id: "appearance",    label: "Appearance",      icon: "󰏘", color: "#8b5cf6" },
            { id: "wallpaper",     label: "Wallpaper",       icon: "󰸉", color: "#38bdf8" },
            { id: "displays",      label: "Displays",        icon: "󰍹", color: "#22d3ee" },
            { id: "sound",         label: "Sound & Alerts",  icon: "󰂞", color: "#f59e0b" },
            { id: "notifications", label: "Notifications",   icon: "󰂚", color: "#ef4444" },
            { id: "night",         label: "Night Light",     icon: "󰖔", color: "#fb923c" },
            { id: "widgets",       label: "Widgets",         icon: "󱇙", color: "#10b981" },
            { id: "system",        label: "System",          icon: "󰒓", color: "#94a3b8" }
        ]

        readonly property var layouts: [
            { id: "left",   label: "Left",   glyph: "󰍺" },
            { id: "right",  label: "Right",  glyph: "󰍹" },
            { id: "top",    label: "Above",  glyph: "󰶼" },
            { id: "bottom", label: "Below",  glyph: "󰶹" },
            { id: "mirror", label: "Mirror", glyph: "󰹑" }
        ]

        function surfColor(a) { return isRetro ? Qt.rgba(1, 1, 1, a + 0.01) : Qt.rgba(1, 1, 1, a) }
        function flash(msg) { statusMsg = msg; clearTimer.restart(); }
        Timer { id: clearTimer; interval: 2600; onTriggered: win.statusMsg = "" }

        // ---------------- Actions ----------------
        function applyTheme(mode) {
            win.widgetTheme = mode;
            Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + mode + "' > ~/.cache/quickshell-widget-theme && qs ipc call theme setTheme " + mode + " 2>/dev/null || true"]);
            flash("Theme applied");
        }
        function applyColorMode(mode) {
            win.widgetColorMode = mode;
            Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + mode + "' > ~/.cache/quickshell-widget-color-mode && qs ipc call theme setColorMode " + mode + " 2>/dev/null || true"]);
            flash("Color mode applied");
        }
        function applyWall(path) {
            win.currentWall = path;
            Quickshell.execDetached(["/home/ferram/.local/bin/hypr-wallpaper", path]);
            flash("Applying wallpaper…");
        }
        function randomWall() {
            Quickshell.execDetached(["/home/ferram/.local/bin/hypr-wallpaper", "random"]);
            flash("Random wallpaper…");
        }
        function applyPosition(pos) {
            win.currentPosition = pos;
            applyDispProc.command = ["/home/ferram/.local/bin/hypr-display-manager", "--set", pos];
            applyDispProc.running = false;
            applyDispProc.running = true;
            flash("Layout applied");
        }
        function setDnd(on) {
            win.dndOn = on;
            Quickshell.execDetached(["/home/ferram/.local/bin/hypr-dnd", on ? "on" : "off"]);
        }
        function setNight(on) {
            win.nightOn = on;
            Quickshell.execDetached(["/home/ferram/.local/bin/hypr-night-mode", on ? "on" : "off"]);
        }
        function setNightTemp(k) {
            win.nightTemp = k;
            Quickshell.execDetached(["/home/ferram/.local/bin/hypr-night-mode", "temp", String(k)]);
        }

        // ---------------- Processes ----------------
        Process {
            id: themeCat
            command: ["cat", Quickshell.env("HOME") + "/.cache/quickshell-widget-theme"]
            running: true
            stdout: StdioCollector { onStreamFinished: { let v = text.trim(); if (v === "glass" || v === "retro") win.widgetTheme = v; } }
        }
        Process {
            id: colorCat
            command: ["cat", Quickshell.env("HOME") + "/.cache/quickshell-widget-color-mode"]
            running: true
            stdout: StdioCollector { onStreamFinished: { let v = text.trim(); if (v === "dark" || v === "light") win.widgetColorMode = v; } }
        }
        Process {
            id: wallListProc
            command: ["/home/ferram/.local/bin/hypr-wallpaper", "list"]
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
            command: ["/home/ferram/.local/bin/hypr-display-manager", "--status"]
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
            command: ["/home/ferram/.local/bin/hypr-dnd", "status"]
            running: true
            stdout: StdioCollector { onStreamFinished: win.dndOn = (text.trim() === "on") }
        }
        Process {
            id: nightStatusProc
            command: ["/home/ferram/.local/bin/hypr-night-mode", "status"]
            running: true
            stdout: StdioCollector { onStreamFinished: win.nightOn = (text.trim() === "on") }
        }
        Process {
            id: nightTempProc
            command: ["/home/ferram/.local/bin/hypr-night-mode", "temp"]
            running: true
            stdout: StdioCollector { onStreamFinished: { let v = parseInt(text.trim(), 10); if (!isNaN(v)) win.nightTemp = v; } }
        }

        // ---------------- Inline components ----------------
        component GlassSwitch: Rectangle {
            property bool checked: false
            signal toggled(bool on)
            width: 46; height: 26; radius: 13
            color: checked ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.85) : Qt.rgba(1, 1, 1, 0.12)
            border.color: checked ? Qt.rgba(1, 1, 1, 0.35) : Qt.rgba(1, 1, 1, 0.14)
            border.width: 1
            Behavior on color { ColorAnimation { duration: 160 } }
            Rectangle {
                width: 20; height: 20; radius: 10
                y: 3
                x: checked ? parent.width - width - 3 : 3
                color: "#ffffff"
                Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.toggled(!parent.checked) }
        }

        component ActionBtn: Rectangle {
            property string label: "Open"
            property string glyph: ""
            signal activated()
            width: btnRow.implicitWidth + 22; height: 30; radius: 15
            color: btnMa.containsMouse ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.30) : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.18)
            border.color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.45)
            border.width: 1
            Row {
                id: btnRow
                anchors.centerIn: parent
                spacing: 6
                Text { visible: glyph !== ""; text: glyph; color: "#fff"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                Text { text: label; color: "#fff"; font.family: theme.fontFamily; font.pixelSize: 11; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea { id: btnMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.activated() }
        }

        component SettingRow: Rectangle {
            property string title: ""
            property string sub: ""
            default property alias content: rowContent.data
            Layout.fillWidth: true
            height: 56
            radius: 12
            color: win.surfColor(0.045)
            border.color: win.surfColor(0.08)
            border.width: 1
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 10
                Column {
                    Layout.fillWidth: true
                    spacing: 1
                    Text { text: title; color: "#f1f5f9"; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text { visible: sub !== ""; text: sub; color: theme.textDim; font.family: theme.fontFamily; font.pixelSize: 10 }
                }
                RowLayout { id: rowContent; spacing: 8 }
            }
        }

        component PageHeader: Column {
            property string title: ""
            property string sub: ""
            spacing: 2
            Text { text: title; color: "#ffffff"; font.family: theme.fontFamily; font.pixelSize: 20; font.weight: Font.Bold }
            Text { visible: sub !== ""; text: sub; color: theme.textDim; font.family: theme.fontFamily; font.pixelSize: 11 }
        }

        // ============================= UI =============================
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: win.isRetro ? "#141b26" : "#0d1320" }
                GradientStop { position: 1.0; color: "#070a10" }
            }

            // Retro brushed-metal backing when the global theme is retro
            WidgetThemeBackdrop {
                visible: win.isRetro
                anchors.fill: parent
                widgetTheme: "retro"
                widgetColorMode: "dark"
                cardRadius: 0
                retroHeaderHeight: 0
            }

            // Glass top hairline
            Rectangle {
                visible: !win.isRetro
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.25) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // -------------------- Sidebar --------------------
                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 216
                    color: win.isRetro ? Qt.rgba(0, 0, 0, 0.18) : Qt.rgba(1, 1, 1, 0.025)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 4

                        Row {
                            spacing: 9
                            Layout.bottomMargin: 8

                            Rectangle {
                                width: 30; height: 30; radius: 9
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.95) }
                                    GradientStop { position: 1.0; color: Qt.rgba(theme.blue.r * 0.5, theme.blue.g * 0.5, theme.blue.b * 0.6, 0.95) }
                                }
                                Text { anchors.centerIn: parent; text: "󰒓"; color: "#fff"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15 }
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Text { text: "Settings"; color: "#fff"; font.family: theme.fontFamily; font.pixelSize: 15; font.weight: Font.Bold }
                                Text { text: "Quickshell Control"; color: theme.textDim; font.family: theme.fontFamily; font.pixelSize: 9 }
                            }
                        }

                        Repeater {
                            model: win.navItems
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isSel: win.currentPage === modelData.id
                                Layout.fillWidth: true
                                height: 34
                                radius: 9
                                color: isSel
                                    ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, win.isRetro ? 0.42 : 0.24)
                                    : (navMa.containsMouse ? win.surfColor(0.06) : "transparent")
                                border.color: isSel ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                                border.width: isSel ? 1 : 0

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    spacing: 9

                                    Rectangle {
                                        width: 22; height: 22; radius: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: Qt.rgba(modelData.color.r, modelData.color.g, modelData.color.b, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.icon
                                            color: modelData.color
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                        }
                                    }
                                    Text {
                                        text: modelData.label
                                        color: isSel ? "#ffffff" : "#cbd5e1"
                                        font.family: theme.fontFamily
                                        font.pixelSize: 12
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

                        Text {
                            visible: win.statusMsg !== ""
                            text: win.statusMsg
                            color: "#4ade80"
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            Layout.bottomMargin: 2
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
                        anchors.margins: 22
                        currentIndex: {
                            for (let i = 0; i < win.navItems.length; i++)
                                if (win.navItems[i].id === win.currentPage) return i;
                            return 0;
                        }

                        // ================= Appearance =================
                        ColumnLayout {
                            spacing: 14

                            PageHeader { title: "Appearance"; sub: "Widget shell theme and color mode" }

                            Text { text: "WIDGET THEME"; color: theme.textDim; font.family: theme.fontFamily; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1.2 }

                            RowLayout {
                                spacing: 12

                                Repeater {
                                    model: [
                                        { id: "glass", name: "Liquid Glass", desc: "Translucent obsidian panels", grad1: "#1a2436", grad2: "#0a0f18" },
                                        { id: "retro", name: "Retro Aqua",   desc: "Mac OS X brushed metal",    grad1: "#9fb2c8", grad2: "#4a5b70" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isSel: win.widgetTheme === modelData.id
                                        Layout.preferredWidth: 200
                                        Layout.preferredHeight: 96
                                        radius: 12
                                        color: win.surfColor(0.04)
                                        border.color: isSel ? theme.blue : win.surfColor(0.10)
                                        border.width: isSel ? 2 : 1

                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.margins: 8
                                            height: 52
                                            radius: 8
                                            gradient: Gradient {
                                                GradientStop { position: 0.0; color: modelData.grad1 }
                                                GradientStop { position: 1.0; color: modelData.grad2 }
                                            }
                                            Rectangle {
                                                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                                height: parent.height * 0.4; radius: 8
                                                gradient: Gradient {
                                                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.30) }
                                                    GradientStop { position: 1.0; color: "transparent" }
                                                }
                                            }
                                        }

                                        Column {
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            anchors.margins: 8
                                            spacing: 0
                                            Text { text: modelData.name; color: "#fff"; font.family: theme.fontFamily; font.pixelSize: 11; font.weight: Font.Bold }
                                        }

                                        Rectangle {
                                            visible: isSel
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: 6
                                            width: 16; height: 16; radius: 8
                                            color: theme.blue
                                            Text { anchors.centerIn: parent; text: "󰄬"; color: "#fff"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10 }
                                        }

                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.applyTheme(modelData.id) }
                                    }
                                }
                            }

                            Text { text: "COLOR MODE"; color: theme.textDim; font.family: theme.fontFamily; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1.2 }

                            Rectangle {
                                Layout.preferredWidth: 240
                                height: 34
                                radius: 17
                                color: win.surfColor(0.06)
                                border.color: win.surfColor(0.10)
                                border.width: 1

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 3
                                    Repeater {
                                        model: [
                                            { id: "dark",  label: "󰖙 Dark" },
                                            { id: "light", label: "󰖨 Light" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool isSel: win.widgetColorMode === modelData.id
                                            width: 112; height: 26; radius: 13
                                            color: isSel ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.55) : "transparent"
                                            Text { anchors.centerIn: parent; text: modelData.label; color: isSel ? "#fff" : theme.textDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.weight: Font.Bold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.applyColorMode(modelData.id) }
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "Applied live to the bar, widgets and lock screen via IPC. Retro keeps the brushed-metal skin everywhere."
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                                wrapMode: Text.WordWrap
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // ================= Wallpaper =================
                        ColumnLayout {
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                PageHeader { title: "Wallpaper"; sub: "Click to apply — accents are extracted automatically"; Layout.fillWidth: true }
                                ActionBtn { label: "Random"; glyph: "󰒝"; onActivated: win.randomWall() }
                                ActionBtn { label: "Refresh"; glyph: "󰑐"; onActivated: { wallListProc.running = false; wallListProc.running = true; currentWallProc.running = false; currentWallProc.running = true; } }
                            }

                            GridView {
                                id: wallGrid
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                cellWidth: Math.floor(width / 4)
                                cellHeight: Math.floor(cellWidth * 0.62)
                                clip: true
                                model: win.wallList

                                delegate: Item {
                                    required property string modelData
                                    width: wallGrid.cellWidth
                                    height: wallGrid.cellHeight
                                    readonly property bool isCurrent: modelData === win.currentWall || (win.currentWall !== "" && modelData.indexOf(win.currentWall) !== -1)

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        radius: 10
                                        color: "#11151d"
                                        border.color: parent.isCurrent ? theme.blue : Qt.rgba(1, 1, 1, 0.08)
                                        border.width: parent.isCurrent ? 2 : 1
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            source: "file://" + modelData
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            sourceSize: Qt.size(300, 190)
                                            opacity: 0.92
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            color: thumbMa.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                                        }

                                        Rectangle {
                                            visible: parent.parent.isCurrent
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.margins: 6
                                            width: 18; height: 18; radius: 9
                                            color: theme.blue
                                            Text { anchors.centerIn: parent; text: "󰄬"; color: "#fff"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10 }
                                        }
                                    }

                                    MouseArea {
                                        id: thumbMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.applyWall(modelData)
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
                                height: 76
                                radius: 12
                                color: win.surfColor(0.045)
                                border.color: win.surfColor(0.08)
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 12

                                    Rectangle {
                                        width: 42; height: 42; radius: 10
                                        color: win.hasExternal ? Qt.rgba(56/255, 189/255, 248/255, 0.16) : win.surfColor(0.05)
                                        border.color: win.hasExternal ? "#38bdf8" : "#334155"
                                        border.width: 1
                                        Text { anchors.centerIn: parent; text: win.hasExternal ? "󰍺" : "󰍹"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 19; color: win.hasExternal ? "#38bdf8" : "#94a3b8" }
                                    }
                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { text: win.hasExternal ? win.externalDesc : "Built-in Display Only"; color: "#f8fafc"; font.family: theme.fontFamily; font.pixelSize: 13; font.weight: Font.Bold }
                                        Text {
                                            text: win.hasExternal ? (win.primaryName + "  +  " + win.externalName + "  (" + win.currentPosition.toUpperCase() + ")") : (win.primaryName + " active • connect HDMI/USB-C")
                                            color: theme.textDim; font.family: theme.fontFamily; font.pixelSize: 10
                                        }
                                    }
                                    ActionBtn { label: "Refresh"; glyph: "󰑐"; onActivated: { dispStatusProc.running = false; dispStatusProc.running = true; } }
                                }
                            }

                            Text { text: "EXTERNAL MONITOR POSITION"; color: theme.textDim; font.family: theme.fontFamily; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1.2 }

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
                                        height: 46
                                        radius: 11
                                        color: isActive ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.22) : (posMa.containsMouse ? win.surfColor(0.08) : win.surfColor(0.045))
                                        border.color: isActive ? theme.blue : win.surfColor(0.09)
                                        border.width: 1

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 8
                                            Text { text: modelData.glyph; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15; color: isActive ? theme.blueLight : "#cbd5e1"; anchors.verticalCenter: parent.verticalCenter }
                                            Text { text: modelData.label; color: isActive ? "#ffffff" : "#cbd5e1"; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: isActive ? Font.Bold : Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                                        }
                                        MouseArea { id: posMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.applyPosition(modelData.id) }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // ================= Sound & Alerts =================
                        ColumnLayout {
                            spacing: 12

                            PageHeader { title: "Sound & Alerts"; sub: "Per-category alert tones with fallback inheritance" }

                            SettingRow {
                                title: "Sound & Alert Preferences"
                                sub: "Battery, calendar categories, notifications and more"
                                ActionBtn { label: "Open"; glyph: "󰂞"; onActivated: Quickshell.execDetached(["/home/ferram/.local/bin/notif-sounds"]) }
                            }
                            SettingRow {
                                title: "Alert tone library"
                                sub: "~/.local/share/sounds/alerts — 10 synthesized tones"
                                ActionBtn { label: "Reveal"; glyph: "󰉋"; onActivated: Quickshell.execDetached(["xdg-open", Quickshell.env("HOME") + "/.local/share/sounds/alerts"]) }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // ================= Notifications =================
                        ColumnLayout {
                            spacing: 12

                            PageHeader { title: "Notifications"; sub: "Focus and interruption controls" }

                            SettingRow {
                                title: "Do Not Disturb"
                                sub: "Silences social & non-essential notifications"
                                GlassSwitch { checked: win.dndOn; onToggled: (on) => win.setDnd(on) }
                            }
                            SettingRow {
                                title: "Notification sounds"
                                sub: "Configure per-app tones in Sound & Alerts"
                                ActionBtn { label: "Configure"; onActivated: Quickshell.execDetached(["/home/ferram/.local/bin/notif-sounds"]) }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // ================= Night Light =================
                        ColumnLayout {
                            spacing: 12

                            PageHeader { title: "Night Light"; sub: "Warm blue-light filter via hyprsunset" }

                            SettingRow {
                                title: "Night Light"
                                sub: win.nightOn ? "Active — " + win.nightTemp + "K" : "Off"
                                GlassSwitch { checked: win.nightOn; onToggled: (on) => win.setNight(on) }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 76
                                radius: 12
                                color: win.surfColor(0.045)
                                border.color: win.surfColor(0.08)
                                border.width: 1

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 8

                                    Row {
                                        width: parent.width
                                        Text { text: "WARMTH"; color: theme.textDim; font.family: theme.fontFamily; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1.2 }
                                        Item { width: parent.width - warmLbl.width - 54; height: 1 }
                                        Text { id: warmLbl; text: win.nightTemp + "K"; color: "#fb923c"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.weight: Font.Bold }
                                    }

                                    // Custom slider
                                    Rectangle {
                                        width: parent.width
                                        height: 22
                                        color: "transparent"

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width
                                            height: 6
                                            radius: 3
                                            gradient: Gradient {
                                                orientation: Gradient.Horizontal
                                                GradientStop { position: 0.0; color: "#ff9a3c" }
                                                GradientStop { position: 1.0; color: "#7dd3fc" }
                                            }
                                            opacity: 0.55
                                        }
                                        Rectangle {
                                            width: 18; height: 18; radius: 9
                                            color: "#ffffff"
                                            border.color: Qt.rgba(0, 0, 0, 0.2)
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: Math.max(0, Math.min(parent.width - width, (parent.width - width) * (1.0 - (win.nightTemp - 2500) / 4000.0)))
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            function applyX(mx) {
                                                let k = Math.round(6500 - Math.max(0, Math.min(1, mx / width)) * 4000);
                                                win.setNightTemp(k);
                                            }
                                            onPositionChanged: (mouse) => { if (pressed) applyX(mouse.x); }
                                            onPressed: (mouse) => applyX(mouse.x)
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // ================= Widgets =================
                        ColumnLayout {
                            spacing: 12

                            PageHeader { title: "Desktop Widgets"; sub: "Grid layout and visibility" }

                            SettingRow {
                                title: "Customize layout"
                                sub: "Edit mode — drag, resize, add & remove (Super+Shift+W)"
                                ActionBtn { label: "Customize"; glyph: "󱇙"; onActivated: Quickshell.execDetached(["/home/ferram/.local/bin/desktop-widgets", "customize"]) }
                            }
                            SettingRow {
                                title: "Show widgets"
                                sub: "Toggle the whole desktop layer"
                                GlassSwitch { checked: true; onToggled: (on) => Quickshell.execDetached(["qs", "ipc", "call", "widgets", on ? "open" : "close"]) }
                            }
                            SettingRow {
                                title: "Widget theme"
                                sub: "Same switch lives in Appearance"
                                ActionBtn { label: "Appearance"; onActivated: win.currentPage = "appearance" }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // ================= System =================
                        ColumnLayout {
                            spacing: 12

                            PageHeader { title: "System"; sub: "Utilities and diagnostics" }

                            SettingRow {
                                title: "Screen Time"
                                sub: "Per-app usage dashboard"
                                ActionBtn { label: "Open"; glyph: "󰔟"; onActivated: Quickshell.execDetached(["/home/ferram/.local/bin/hypr-screentime-gui"]) }
                            }
                            SettingRow {
                                title: "Bluetooth"
                                sub: "Device manager"
                                ActionBtn { label: "Open"; glyph: "󰂯"; onActivated: Quickshell.execDetached(["/home/ferram/.local/bin/bt"]) }
                            }
                            SettingRow {
                                title: "Display manager (standalone)"
                                sub: "Classic display window"
                                ActionBtn { label: "Open"; glyph: "󰍹"; onActivated: Quickshell.execDetached(["/home/ferram/.local/bin/display-settings"]) }
                            }

                            Item { Layout.fillHeight: true }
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
