import QtQuick
import Quickshell
import Quickshell.Io

// Magnifier of the color picker: the pixels around one point of the frozen frame, and its hex code.
Item {
    id: loupe

    property string source        // PPM file
    property int px: 0            // image pixel under the pointer
    property int py: 0
    readonly property int cells: 11
    property var colors: []
    readonly property string hex: colors.length > 0 ? colors[(cells * cells - 1) / 2] : ""

    property bool waiting: false
    property bool wanted: false   // clicked before the answer for this pixel arrived
    property string answered: ""
    readonly property string spot: px + " " + py
    signal picked(string hex)

    width: cells * 11 + 8
    height: width + label.height + 6

    function ask() {
        if (waiting || !reader.running || answered === spot) return;
        waiting = true;
        reader.write(spot + "\n");
    }
    function pick() {
        if (answered === spot) picked(hex);
        else wanted = true;
    }

    onSpotChanged: ask()

    Process {
        id: reader
        command: ["python3", Quickshell.shellPath("scripts/frame-pixels.py"), loupe.source, String(loupe.cells)]
        running: true
        stdinEnabled: true
        onStarted: loupe.ask()
        stdout: SplitParser {
            onRead: (line) => {
                const parts = line.split(" ");
                loupe.waiting = false;
                loupe.answered = parts[0] + " " + parts[1];
                loupe.colors = parts.slice(2);
                if (loupe.wanted && loupe.answered === loupe.spot) loupe.picked(loupe.hex);
                else loupe.ask();
            }
        }
    }

    Rectangle {
        width: parent.width
        height: width
        radius: 14
        color: "#121520"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.35)

        Grid {
            anchors.centerIn: parent
            columns: loupe.cells
            Repeater {
                model: loupe.cells * loupe.cells
                Rectangle {
                    required property int index
                    width: 11
                    height: 11
                    color: loupe.colors[index] && loupe.colors[index] !== "-" ? loupe.colors[index] : "transparent"
                }
            }
        }

        // The picked pixel
        Rectangle {
            anchors.centerIn: parent
            width: 13
            height: 13
            color: "transparent"
            border.width: 1
            border.color: "#000000"
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                color: "transparent"
                border.width: 1
                border.color: "#ffffff"
            }
        }
    }

    Rectangle {
        id: label
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: code.implicitWidth + 40
        height: 28
        radius: 8
        color: "#f0121520"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.18)

        Rectangle {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 14
            height: 14
            radius: 4
            color: loupe.hex || "transparent"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.35)
        }
        Text {
            id: code
            x: 29
            anchors.verticalCenter: parent.verticalCenter
            text: loupe.hex
            color: "#ffffff"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }
}
