import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "./theme"
import "./components"

ShellRoot {
    FloatingWindow {
        id: win
        title: "Glass Widgets Preview"
        implicitWidth: 560
        implicitHeight: 480
        visible: true
        color: "#0a0e16"

        Theme { id: theme; isLight: false }

        // Fake wallpaper behind widgets
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#2b3a67" }
                GradientStop { position: 0.5; color: "#1d2f52" }
                GradientStop { position: 1.0; color: "#4a1d3f" }
            }
            Canvas {
                anchors.fill: parent
                onPaint: {
                    let ctx = getContext("2d");
                    for (let i = 0; i < 40; i++) {
                        ctx.fillStyle = "rgba(255,255,255," + (0.03 + Math.random() * 0.08) + ")";
                        ctx.beginPath();
                        ctx.arc(Math.random() * width, Math.random() * height, 2 + Math.random() * 30, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
            }
        }

        // Fake overlay exposing what GridWidgetWrapper needs
        QtObject {
            id: fakeOverlay
            property var gridMap: ({
                "clock":    { "col": 0, "row": 0, "colSpan": 1, "rowSpan": 1, "type": "clock",    "workspace": 1 },
                "calendar": { "col": 1, "row": 0, "colSpan": 1, "rowSpan": 1, "type": "calendar", "workspace": 1 },
                "weather":  { "col": 0, "row": 1, "colSpan": 1, "rowSpan": 1, "type": "weather",  "workspace": 1 },
                "reminders":{ "col": 1, "row": 1, "colSpan": 1, "rowSpan": 1, "type": "reminders","workspace": 1 }
            })
            property int currentWorkspaceId: 1
            property bool shouldBeVisible: true
            property bool shouldBeLive: true
            property bool showGridGuide: false
            property bool isDraggingAny: false
            property bool gridLoaded: true
            property bool snapValid: true
            property int gridCols: 4
            property int gridRows: 3
            property real gridGap: 16
            property real cellWidth: 130
            property real cellHeight: 130
            property real gridStartX: 30
            property real gridStartY: 20
            property real snapCol: 0
            property real snapRow: 0
            property real snapWidth: 130
            property real snapHeight: 130
            property string widgetTheme: "glass"
            property string widgetColorMode: "dark"
            property int wsSlideDir: 1
            function savePositions() {}
            function findBestFitSlot(key, c, r, cs, rs, ws) { return { "col": c, "row": r, "valid": true }; }
            function isSlotAvailable() { return true; }
        }

        GridWidgetWrapper {
            overlay: fakeOverlay
            widgetKey: "clock"
            DesktopClockWidget {
                anchors.fill: parent
                widgetTheme: "glass"
                widgetColorMode: "dark"
                clockStyle: 6
            }
        }

        GridWidgetWrapper {
            overlay: fakeOverlay
            widgetKey: "calendar"
            DesktopCalendarWidget {
                anchors.fill: parent
                widgetTheme: "glass"
                widgetColorMode: "dark"
            }
        }

        GridWidgetWrapper {
            overlay: fakeOverlay
            widgetKey: "clock"
            Rectangle {
                anchors.fill: parent
                radius: 20
                color: theme.widgetGlass
                border.color: theme.borderSubtle
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: "Weather\n15° Windy"
                    horizontalAlignment: Text.AlignHCenter
                    color: "#ffffff"
                    font.family: theme.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.Bold
                }
            }
            Component.onCompleted: widgetKey = "weather"
        }

        GridWidgetWrapper {
            overlay: fakeOverlay
            widgetKey: "reminders"
            Rectangle {
                anchors.fill: parent
                radius: 20
                color: theme.widgetGlass
                border.color: theme.borderSubtle
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: "Reminders"
                    color: "#ffffff"
                    font.family: theme.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
