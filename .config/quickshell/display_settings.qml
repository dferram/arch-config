import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "./theme"
import "./components"

ShellRoot {
    FloatingWindow {
        id: win
        title: "Display & Monitors"
        implicitWidth: 420
        implicitHeight: 330
        visible: true
        color: "#090d14"

        Theme { id: theme; isLight: false }

        property bool hasExternal: false
        property string primaryName: "eDP-1"
        property string externalName: "HDMI-A-1"
        property string externalDesc: "External Monitor"
        property string currentPosition: "right"
        property string statusMsg: ""

        readonly property var layouts: [
            { id: "left",   label: "Left",   glyph: "󰍺" },
            { id: "right",  label: "Right",  glyph: "󰍹" },
            { id: "top",    label: "Above",  glyph: "󰶼" },
            { id: "bottom", label: "Below",  glyph: "󰶹" },
            { id: "mirror", label: "Mirror", glyph: "󰹑" }
        ]

        function refresh() {
            statusProc.running = false;
            statusProc.running = true;
        }

        function applyPosition(pos) {
            win.currentPosition = pos;
            applyProc.command = ["/home/ferram/.local/bin/hypr-display-manager", "--set", pos];
            applyProc.running = false;
            applyProc.running = true;
            win.statusMsg = "Applied ✓";
            clearTimer.restart();
        }

        Timer { id: clearTimer; interval: 2200; onTriggered: win.statusMsg = "" }

        Process {
            id: statusProc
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

        Process { id: applyProc }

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

                // Title Bar
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 14
                        spacing: 10

                        Rectangle {
                            width: 26; height: 26; radius: 7
                            border.color: "#94a3b8"; border.width: 1
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#38bdf8" }
                                GradientStop { position: 0.5; color: "#0284c7" }
                                GradientStop { position: 1.0; color: "#0c4a6e" }
                            }
                            Text { anchors.centerIn: parent; text: "󰍹"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14; color: "#fff" }
                        }

                        Text {
                            text: "Display & Monitors"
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
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        RetroMetalButton {
                            width: 26; height: 26
                            isRetro: true; isLight: false
                            hovered: closeMa.containsMouse; pressed: closeMa.pressed
                            retroRadius: 13
                            accentEdge: closeMa.containsMouse ? "#ef4444" : "#475569"
                            Text { anchors.centerIn: parent; text: "✕"; color: "#fff"; font.pixelSize: 11; font.weight: Font.Bold }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Qt.quit() }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 16
                    spacing: 12

                    RetroWell {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 74
                        isRetro: true; isLight: false
                        radius: 10

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 12

                            Rectangle {
                                width: 42; height: 42; radius: 9
                                color: win.hasExternal ? Qt.rgba(56/255, 189/255, 248/255, 0.16) : Qt.rgba(1, 1, 1, 0.05)
                                border.color: win.hasExternal ? "#38bdf8" : "#334155"
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: win.hasExternal ? "󰍺" : "󰍹"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 20
                                    color: win.hasExternal ? "#38bdf8" : "#94a3b8"
                                }
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: win.hasExternal ? win.externalDesc : "Built-in Display Only"
                                    color: "#f8fafc"
                                    font.family: theme.fontFamily
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                }
                                Text {
                                    text: win.hasExternal
                                        ? (win.primaryName + "  +  " + win.externalName + " (" + win.currentPosition.toUpperCase() + ")")
                                        : (win.primaryName + " active • Connect HDMI/USB-C monitor")
                                    color: "#94a3b8"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                            }
                        }
                    }

                    Text {
                        text: "EXTERNAL MONITOR POSITION"
                        color: "#94a3b8"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 0.9
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: win.layouts
                            delegate: RetroMetalButton {
                                required property var modelData
                                readonly property bool isActive: win.currentPosition === modelData.id
                                Layout.fillWidth: true
                                height: 42
                                isRetro: true; isLight: false
                                hovered: posMa.containsMouse; pressed: posMa.pressed
                                retroRadius: 8
                                accentEdge: isActive ? "#38bdf8" : "#475569"

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text {
                                        text: modelData.glyph
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 14
                                        color: isActive ? "#38bdf8" : "#cbd5e1"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: modelData.label
                                        color: isActive ? "#ffffff" : "#cbd5e1"
                                        font.family: theme.fontFamily
                                        font.pixelSize: 12
                                        font.weight: isActive ? Font.Bold : Font.Medium
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: posMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.applyPosition(modelData.id)
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
