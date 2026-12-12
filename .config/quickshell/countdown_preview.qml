import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "./components"
import "./theme"

ShellRoot {
    id: root

    // 0: 30d+ (10%), 1: 7d (55%), 2: Dec 15 Premiere Day (96% + DOOM IS HERE), 3: Dec 16 00:00 Finished (100%)
    property int doomStage: 2
    property bool allFinished: true

    readonly property real doomHours: {
        if (doomStage === 0) return 750.0;
        if (doomStage === 1) return 168.0;
        if (doomStage === 2) return 8.0;
        return 0.0;
    }
    readonly property bool doomPremiereDay: doomStage >= 2
    readonly property bool doomFinished: doomStage === 3

    FloatingWindow {
        id: win
        visible: true
        implicitWidth: 1180
        implicitHeight: 820
        title: "Countdown & Doom Aura Preview"
        color: "#090c12"

        Rectangle {
            anchors.fill: parent
            color: "#0b0e16"
            border.color: Qt.rgba(1, 1, 1, 0.14)
            border.width: 1
            radius: 14

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 14

                // Header & Controls
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Column {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: "Countdown & Doom Aura Preview"
                            color: "#ffffff"
                            font.family: "sans-serif"
                            font.pixelSize: 18
                            font.weight: Font.Bold
                        }
                        Text {
                            text: "Vista previa aislada (Desktop + Lockscreen) — Esc para cerrar"
                            color: "#94a3b8"
                            font.family: "sans-serif"
                            font.pixelSize: 11
                        }
                    }

                    // Doom Aura Escalation Stage Buttons
                    Row {
                        spacing: 6
                        Repeater {
                            model: [
                                { idx: 0, label: "30d+ (10%)" },
                                { idx: 1, label: "7d (55%)" },
                                { idx: 2, label: "15 Dic · Estreno (96%)" },
                                { idx: 3, label: "16 Dic 00:00 · Fin (100%)" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isSel: root.doomStage === modelData.idx
                                width: stageLbl.implicitWidth + 18
                                height: 28
                                radius: 14
                                color: isSel ? "#10b981" : Qt.rgba(1, 1, 1, 0.08)
                                border.color: isSel ? "#34d399" : Qt.rgba(1, 1, 1, 0.14)
                                border.width: 1
                                Text {
                                    id: stageLbl
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: isSel ? "#041b11" : "#e2e8f0"
                                    font.family: "sans-serif"
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.doomStage = modelData.idx
                                }
                            }
                        }
                    }

                    // Toggle other countdowns: Finished vs Event Day
                    Rectangle {
                        width: toggleOthersLbl.implicitWidth + 20
                        height: 28
                        radius: 14
                        color: root.allFinished ? "#3b82f6" : Qt.rgba(1, 1, 1, 0.10)
                        border.color: Qt.rgba(1, 1, 1, 0.20)
                        border.width: 1
                        Text {
                            id: toggleOthersLbl
                            anchors.centerIn: parent
                            text: root.allFinished ? "Otros: Terminado" : "Otros: Día del evento"
                            color: "#ffffff"
                            font.family: "sans-serif"
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.allFinished = !root.allFinished
                        }
                    }

                    Rectangle {
                        width: 28; height: 28; radius: 14
                        color: Qt.rgba(1, 1, 1, 0.10)
                        Text { anchors.centerIn: parent; text: "✕"; color: "#ffffff"; font.pixelSize: 12; font.weight: Font.Bold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Qt.quit() }
                    }
                }

                // Scrollable preview stage
                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: stageCol.implicitHeight + 24
                    clip: true

                    Column {
                        id: stageCol
                        width: parent.width
                        spacing: 22

                        // 1. Doomsday Desktop + Lockscreen (with Aura power escalation)
                        Text {
                            text: "DOOMSDAY — DESKTOP & LOCKSCREEN (AURA: " + Math.round(doomDesk.auraIntensity * 100) + "%)"
                            color: "#34d399"
                            font.family: "sans-serif"
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            font.letterSpacing: 1.4
                        }

                        Row {
                            spacing: 24
                            DesktopDoomsdayWidget {
                                id: doomDesk
                                width: 420
                                height: 220
                                isLive: true
                                lockPreviewState: true
                                remainingHours: root.doomHours
                                isPremiereDay: root.doomPremiereDay
                                eventPassed: root.doomFinished
                                months: 0
                                days: 0
                                hours: root.doomStage === 0 ? 18 : (root.doomStage === 1 ? 0 : (root.doomStage === 2 ? 8 : 0))
                                minutes: root.doomStage === 2 ? 42 : 0
                                seconds: root.doomStage === 2 ? 15 : 0
                            }

                            LockDoomsdayCountdownCard {
                                width: 280
                                height: 330
                                lockPreviewState: true
                                remainingHours: root.doomHours
                                isPremiereDay: root.doomPremiereDay
                                eventPassed: root.doomFinished
                                months: 0
                                days: 0
                                hours: root.doomStage === 0 ? 18 : (root.doomStage === 1 ? 0 : (root.doomStage === 2 ? 8 : 0))
                                minutes: root.doomStage === 2 ? 42 : 0
                                seconds: root.doomStage === 2 ? 15 : 0
                            }
                        }

                        // 2. Other Countdowns — Desktop Widgets
                        Text {
                            text: "OTROS CONTADORES — DESKTOP WIDGETS"
                            color: "#94a3b8"
                            font.family: "sans-serif"
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            font.letterSpacing: 1.4
                        }

                        Row {
                            spacing: 18
                            DesktopFriendlySpideyWidget {
                                width: 350
                                height: 195
                                isLive: true
                                lockPreviewState: true
                                eventPassed: root.allFinished
                                months: 0; days: 0; hours: root.allFinished ? 0 : 4; minutes: root.allFinished ? 0 : 20; seconds: 0
                            }
                            DesktopNsqkWidget {
                                width: 350
                                height: 195
                                isLive: true
                                lockPreviewState: true
                                eventPassed: root.allFinished
                                months: 0; days: 0; hours: root.allFinished ? 0 : 3; minutes: root.allFinished ? 0 : 15; seconds: 0
                            }
                            DesktopSpiderVerseWidget {
                                width: 350
                                height: 195
                                isLive: true
                                lockPreviewState: true
                                eventPassed: root.allFinished
                                months: 0; days: 0; hours: root.allFinished ? 0 : 6; minutes: root.allFinished ? 0 : 10; seconds: 0
                            }
                        }

                        // 3. Other Countdowns — Lockscreen Cards
                        Text {
                            text: "OTROS CONTADORES — LOCKSCREEN CARDS"
                            color: "#94a3b8"
                            font.family: "sans-serif"
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            font.letterSpacing: 1.4
                        }

                        Row {
                            spacing: 24
                            LockFriendlySpideyCountdownCard {
                                width: 280
                                height: 330
                                lockPreviewState: true
                                eventPassed: root.allFinished
                                months: 0; days: 0; hours: root.allFinished ? 0 : 4; minutes: root.allFinished ? 0 : 20; seconds: 0
                            }
                            LockEventCountdownCard {
                                width: 280
                                height: 330
                                lockPreviewState: true
                                eventPassed: root.allFinished
                                months: 0; days: 0; hours: root.allFinished ? 0 : 3; minutes: root.allFinished ? 0 : 15; seconds: 0
                            }
                            LockSpiderVerseCountdownCard {
                                width: 280
                                height: 330
                                lockPreviewState: true
                                eventPassed: root.allFinished
                                months: 0; days: 0; hours: root.allFinished ? 0 : 6; minutes: root.allFinished ? 0 : 10; seconds: 0
                            }
                        }
                    }
                }
            }
        }

        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Qt.quit()
        }
    }
}
