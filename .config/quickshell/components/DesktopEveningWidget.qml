import QtQuick
import QtQuick.Layouts
import "DayClock.js" as DayClock

// Counts down to the next cutoff of the evening: stop working, phone off, in bed.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 438

    property var now: new Date()
    readonly property var steps: goals.status ? goals.status.evening : []
    readonly property int nowSecs: DayClock.secondsOf(now)
    readonly property int nextIndex: steps.findIndex(s => DayClock.secs(s.time) > nowSecs)
    // After the last cutoff it counts to the first one of tomorrow
    readonly property var next: steps.length === 0 ? null : steps[Math.max(0, nextIndex)]
    readonly property int remaining: next ? DayClock.until(next.time, nowSecs) : 0
    readonly property int span: {
        if (!next) return 1;
        let previous = steps[(Math.max(0, nextIndex) + steps.length - 1) % steps.length];
        return DayClock.until(next.time, DayClock.secs(previous.time)) || 86400;
    }
    readonly property color amber: isLight ? "#b45309" : "#ffa94d"
    readonly property var icons: ({ "work": "󰌢", "phone": "󰄜", "bed": "󰋣" })

    GoalsData {
        id: goals
        isLive: root.isLive
    }

    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.isLive
        onTriggered: root.now = new Date()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        anchors.bottomMargin: 20
        spacing: 12
        visible: root.next !== null

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 190
            radius: root.wellRadius
            color: root.isLight ? "#fdf3e3" : "#1f1810"

            Text {
                id: moon
                x: 20
                anchors.verticalCenter: heading.verticalCenter
                text: "󰖔"
                color: root.amber
                font.family: "GeistMono Nerd Font Propo"
                font.pixelSize: 21
            }
            Text {
                id: heading
                anchors.left: moon.right
                anchors.leftMargin: 10
                y: 20
                text: "Wind down"
                color: root.ink
                font.family: root.fontFamily
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 20
                anchors.baseline: heading.baseline
                text: root.next ? "Until " + root.next.time : ""
                color: root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 17
            }

            Text {
                id: caption
                x: 20
                anchors.top: heading.bottom
                anchors.topMargin: 14
                text: root.next ? root.next.name + " in" : ""
                color: root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 17
            }
            Text {
                x: 20
                anchors.top: caption.bottom
                text: DayClock.clock(root.remaining)
                color: root.amber
                font.family: root.fontFamily
                font.pixelSize: 46
                font.weight: Font.Bold
                font.features: { "tnum": 1 }
            }

            Rectangle {
                x: 20
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20
                width: parent.width - 40
                height: 5
                radius: 2.5
                color: root.isLight ? "#f0dfc4" : "#33291c"

                Rectangle {
                    width: parent.width * (1 - Math.min(1, root.remaining / root.span))
                    height: parent.height
                    radius: 2.5
                    color: root.amber
                }
            }
        }

        Repeater {
            model: root.steps

            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool past: root.nextIndex === -1 || index < root.nextIndex
                Layout.fillWidth: true
                Layout.fillHeight: true
                opacity: past ? 0.45 : 1

                Text {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.time
                    color: root.inkMuted
                    font.family: root.fontFamily
                    font.pixelSize: 18
                    font.features: { "tnum": 1 }
                }
                Text {
                    x: 82
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.icons[row.modelData.icon] || ""
                    color: root.inkMuted
                    font.family: "GeistMono Nerd Font Propo"
                    font.pixelSize: 20
                }
                Text {
                    x: 122
                    width: parent.width - 130
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.name
                    color: root.ink
                    font.family: root.fontFamily
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
            }
        }
    }
}
