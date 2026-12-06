import QtQuick
import QtQuick.Layouts
import Quickshell
import "./components"
import "./theme"

ShellRoot {
    FloatingWindow {
        id: previewWin
        title: "Off-Season Widgets Preview"
        implicitWidth: 940
        implicitHeight: 290
        visible: true
        color: "#0b0f17"

        property string previewTheme: "glass"
        property string previewColorMode: "dark"

        function applyOffSeason() {
            // F1 Off-Season state
            f1Widget.raceName = "F1 2026 Off-Season";
            f1Widget.shortName = "Off-Season";
            f1Widget.circuitId = "";
            f1Widget.trackPoints = [];
            f1Widget.circuitName = "2026 Season Complete";
            f1Widget.location = "23 Rounds Completed";
            f1Widget.raceDate = "2026 Complete";
            f1Widget.raceTime = "Off-Season";
            f1Widget.roundStr = "2026 Final";
            f1Widget.sessionLabel = "SEASON";
            f1Widget.sessionFullLabel = "Off-Season Break";
            f1Widget.countdownStr = "OFF-SEASON";
            f1Widget.remainingSecs = 0;
            f1Widget.circuitLength = "23 Races";
            f1Widget.laps = 0;
            f1Widget.currentLap = 0;
            f1Widget.isRaceLive = false;
            f1Widget.standings = [
                { pos: 1, code: "ANT", fullName: "Kimi Antonelli", number: 12, teamKey: "mercedes", color: "#27F4D2", pts: 427 },
                { pos: 2, code: "VER", fullName: "Max Verstappen", number: 1, teamKey: "redbull", color: "#3671C6", pts: 316 },
                { pos: 3, code: "RUS", fullName: "George Russell", number: 63, teamKey: "mercedes", color: "#27F4D2", pts: 282 }
            ];

            // NBA Off-Season state
            nbaWidget.games = [];
            nbaWidget.selectedGameIndex = 0;
            nbaWidget.eastStandings = [{ team: "PHI", name: "76ers", record: "18-6" }];
            nbaWidget.westStandings = [{ team: "SA", name: "Spurs", record: "19-5" }];
        }

        Timer {
            interval: 600
            repeat: true
            running: true
            triggeredOnStart: true
            onTriggered: previewWin.applyOffSeason()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "PREVIEW • OFF-SEASON (F1 & NBA)"
                    color: "#e2e8f0"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                Rectangle {
                    height: 26
                    width: themeToggleTxt.implicitWidth + 18
                    radius: 6
                    color: previewWin.previewTheme === "retro" ? "#2563eb" : "#1e293b"
                    border.color: "#475569"
                    border.width: 1
                    Text {
                        id: themeToggleTxt
                        anchors.centerIn: parent
                        text: previewWin.previewTheme === "retro" ? "Mode: RETRO" : "Mode: GLASS"
                        color: "#ffffff"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: previewWin.previewTheme = (previewWin.previewTheme === "glass" ? "retro" : "glass")
                    }
                }
                Rectangle {
                    height: 26
                    width: colorToggleTxt.implicitWidth + 18
                    radius: 6
                    color: previewWin.previewColorMode === "light" ? "#e2e8f0" : "#1e293b"
                    border.color: "#475569"
                    border.width: 1
                    Text {
                        id: colorToggleTxt
                        anchors.centerIn: parent
                        text: previewWin.previewColorMode === "light" ? "LIGHT" : "DARK"
                        color: previewWin.previewColorMode === "light" ? "#0f172a" : "#ffffff"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: previewWin.previewColorMode = (previewWin.previewColorMode === "dark" ? "light" : "dark")
                    }
                }
                Rectangle {
                    width: 26
                    height: 26
                    radius: 13
                    color: closeHover.containsMouse ? "#ef4444" : "#1e293b"
                    border.color: "#334155"
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        color: "#ffffff"
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        id: closeHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Qt.quit()
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 16

                DesktopF1Widget {
                    id: f1Widget
                    Layout.preferredWidth: 448
                    Layout.preferredHeight: 207
                    isLive: false
                    widgetTheme: previewWin.previewTheme
                    widgetColorMode: previewWin.previewColorMode
                }

                DesktopNbaWidget {
                    id: nbaWidget
                    Layout.preferredWidth: 448
                    Layout.preferredHeight: 207
                    isLive: false
                    widgetTheme: previewWin.previewTheme
                    widgetColorMode: previewWin.previewColorMode
                }
            }
        }
    }
}
