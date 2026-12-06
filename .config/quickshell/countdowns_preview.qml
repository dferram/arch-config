import QtQuick
import QtQuick.Layouts
import Quickshell
import "./components"
import "./theme"

ShellRoot {
    FloatingWindow {
        id: previewWin
        title: "Countdowns Release-Day Preview"
        implicitWidth: 940
        implicitHeight: 530
        visible: true
        color: "#0b0f17"

        property string previewTheme: "glass"
        property string previewColorMode: "dark"
        property bool nsqkLive: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "PREVIEW • CONTADORES EN SU FECHA OBJETIVO"
                    color: "#e2e8f0"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }

                Rectangle {
                    height: 26
                    width: nsqkToggleTxt.implicitWidth + 16
                    radius: 6
                    color: previewWin.nsqkLive ? "#16a34a" : "#475569"
                    border.color: "#64748b"
                    border.width: 1
                    Text {
                        id: nsqkToggleTxt
                        anchors.centerIn: parent
                        text: previewWin.nsqkLive ? "NSQK: LIVE" : "NSQK: ENDED"
                        color: "#ffffff"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: previewWin.nsqkLive = !previewWin.nsqkLive
                    }
                }

                Rectangle {
                    height: 26
                    width: themeToggleTxt.implicitWidth + 16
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
                    width: colorToggleTxt.implicitWidth + 16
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

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 2
                columnSpacing: 16
                rowSpacing: 16

                // 1. Doomsday (16 Dic 2026)
                DesktopDoomsdayWidget {
                    Layout.preferredWidth: 448
                    Layout.preferredHeight: 215
                    isLive: true
                    lockPreviewState: true
                    eventPassed: true
                    months: 0; days: 0; hours: 0; minutes: 0; seconds: 0
                    remainingHours: 0
                    widgetTheme: previewWin.previewTheme
                    widgetColorMode: previewWin.previewColorMode
                }

                // 2. Friendly Neighborhood Spider-Man (13 Ene 2027)
                DesktopFriendlySpideyWidget {
                    Layout.preferredWidth: 448
                    Layout.preferredHeight: 215
                    isLive: true
                    lockPreviewState: true
                    eventPassed: true
                    months: 0; days: 0; hours: 0; minutes: 0; seconds: 0
                }

                // 3. Spider-Verse (18 Jun 2027)
                DesktopSpiderVerseWidget {
                    Layout.preferredWidth: 448
                    Layout.preferredHeight: 215
                    isLive: true
                    lockPreviewState: true
                    eventPassed: true
                    months: 0; days: 0; hours: 0; minutes: 0; seconds: 0
                }

                // 4. NSQK (27 Feb 2027)
                DesktopNsqkWidget {
                    Layout.preferredWidth: 448
                    Layout.preferredHeight: 215
                    isLive: true
                    lockPreviewState: true
                    eventPassed: true
                    eventLive: previewWin.nsqkLive
                    eventEnded: !previewWin.nsqkLive
                    months: 0; days: 0; hours: 0; minutes: 0; seconds: 0
                }
            }
        }
    }
}
