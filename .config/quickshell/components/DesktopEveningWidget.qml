import QtQuick
import QtQuick.Shapes
import "DayClock.js" as DayClock

// Countdown to the next step of the day, over the steps themselves:
// a ring in Glass, an iPod-style timer over a grouped table in Retro.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 438
    retroTitle: next ? (asleep ? "Sleeping" : next.name + " in") : ""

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
    readonly property real progress: 1 - Math.min(1, remaining / span)
    readonly property color amber: isLight ? "#b45309" : "#ffa94d"
    // From bed to waking up
    readonly property bool asleep: !!next && next.icon === "wake"
    readonly property color tint: asleep ? purple : (next ? tintOf(next.icon) : amber)
    readonly property color purple: isLight ? "#7440b8" : "#b48cf2"
    readonly property var tints: isLight
        ? { "wake": "#a16207", "work": amber, "heart": "#be2f5b", "phone": "#2563ab", "bed": purple }
        : { "wake": "#ffd043", "work": amber, "heart": "#ff7a9c", "phone": "#5ab8f5", "bed": purple }
    function tintOf(icon) { return tints[icon] || amber; }
    readonly property var icons: ({ "wake": "󰖙", "sleep": "󰖔", "work": "󰌢", "phone": "󰄜", "bed": "󰋣", "heart": "󰋑" })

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

    Item {
        id: ring
        anchors.horizontalCenter: parent.horizontalCenter
        y: 30
        width: 250
        height: 250
        visible: !root.isRetro && root.next !== null

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: 10
                strokeColor: root.track
                fillColor: "transparent"
                PathAngleArc { centerX: 125; centerY: 125; radiusX: 118; radiusY: 118; startAngle: 0; sweepAngle: 360 }
            }
            ShapePath {
                strokeWidth: 10
                strokeColor: root.tint
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: 125; centerY: 125; radiusX: 118; radiusY: 118; startAngle: -90; sweepAngle: Math.max(0.1, 360 * root.progress) }
            }
        }

        Column {
            anchors.centerIn: parent
            spacing: 2

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.next ? root.icons[root.asleep ? "sleep" : root.next.icon] || "" : ""
                color: root.ink
                font.family: "GeistMono Nerd Font Propo"
                font.pixelSize: 26
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: DayClock.clock(root.remaining)
                color: root.ink
                font.family: root.fontFamily
                font.pixelSize: 44
                font.weight: Font.Bold
                font.features: { "tnum": 1 }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.next ? (root.asleep ? "Sleeping" : root.next.name) : ""
                color: root.inkMuted
                font.family: root.fontFamily
                font.pixelSize: 16
            }
        }
    }

    RetroWell {
        id: timer
        visible: root.isRetro && root.next !== null
        x: 14
        y: 14
        width: parent.width - 28
        height: 142
        isRetro: true
        isLight: root.isLight

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 8
            text: DayClock.clock(root.remaining)
            color: root.ink
            font.family: root.fontFamily
            font.pixelSize: 76
            font.weight: Font.Bold
            font.features: { "tnum": 1 }
        }
        RetroProgressBar {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 14
            height: 18
            isRetro: true
            isLight: root.isLight
            tint: root.isLight ? root.tint : Qt.darker(root.tint, 1.15)
            value: root.progress * 100
        }
    }

    GoalsGroup {
        id: table
        visible: timer.visible
        x: 14
        y: 168
        width: parent.width - 28
        height: parent.height - y - 14
        card: root

        Repeater {
            model: root.steps

            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool isNext: index === Math.max(0, root.nextIndex)
                readonly property color ink: isNext ? "#ffffff" : root.ink
                width: parent.width
                height: parent.height / root.steps.length
                y: index * height
                opacity: root.nextIndex !== -1 && index < root.nextIndex ? 0.45 : 1

                GoalsGroup {
                    visible: row.isNext
                    anchors.fill: parent
                    card: root
                    fill: Qt.darker(root.tint, root.isLight ? 1 : 1.7)
                    radius: 0
                    topLeftRadius: row.index === 0 ? table.radius : 0
                    topRightRadius: topLeftRadius
                    bottomLeftRadius: row.index === root.steps.length - 1 ? table.radius : 0
                    bottomRightRadius: bottomLeftRadius
                }
                Rectangle {
                    visible: row.index > 0 && !row.isNext && row.index !== Math.max(0, root.nextIndex) + 1
                    x: 1
                    width: parent.width - 2
                    height: 1
                    color: root.divider
                }
                Text {
                    x: 14
                    width: 24
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: root.icons[row.modelData.icon] || ""
                    color: row.isNext ? "#ffffff" : root.inkMuted
                    font.family: "GeistMono Nerd Font Propo"
                    font.pixelSize: 21
                }
                Text {
                    x: 50
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.name
                    color: row.ink
                    font.family: root.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.time
                    color: row.isNext ? "#ffffff" : root.inkMuted
                    font.family: root.fontFamily
                    font.pixelSize: 16
                    font.features: { "tnum": 1 }
                }
            }
        }
    }

    Row {
        visible: !root.isRetro
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 26

        Repeater {
            model: root.steps

            delegate: Column {
                id: step
                required property var modelData
                required property int index
                readonly property bool isNext: index === Math.max(0, root.nextIndex)
                width: (root.width - 28) / root.steps.length
                spacing: 4
                opacity: root.nextIndex !== -1 && index < root.nextIndex ? 0.55 : 1

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.icons[step.modelData.icon] || ""
                    color: step.isNext ? root.ink : root.inkMuted
                    font.family: "GeistMono Nerd Font Propo"
                    font.pixelSize: 24
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: step.modelData.time
                    color: step.isNext ? root.ink : root.inkMuted
                    font.family: root.fontFamily
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: step.modelData.name
                    color: root.inkMuted
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }
        }
    }
}
