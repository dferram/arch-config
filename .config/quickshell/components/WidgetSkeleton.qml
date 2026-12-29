import QtQuick

// First-load placeholder of a desktop widget. It takes no input.
Item {
    id: sk

    property bool active: false
    property bool isLight: false
    property bool isRetro: false
    property bool isLive: true
    // "rows" | "table" | "cards" | "grid" | "hero" | "" (only the blocks declared inside)
    property string variant: ""

    property int rows: 0              // 0: as many as fit
    property real rowHeight: 38       // 0: share the height between `rows`
    property real rowSpacing: 0
    property int columns: 1
    property real columnSpacing: 8
    property real leading: 22
    property real leadingHeight: leading
    property bool singleLine: false
    property bool dividers: true
    property real heroHeight: 0
    property real heroGap: 6
    property int boxes: 0

    default property alias blocks: extra.data

    property real phase: 0

    readonly property real rowsTop: heroHeight > 0 ? heroHeight + heroGap : 0
    readonly property int rowCount: rows > 0 || rowHeight <= 0 ? Math.max(1, rows) : Math.max(1, Math.floor((height - rowsTop + rowSpacing) / (rowHeight + rowSpacing)))
    readonly property real rowSize: rowHeight > 0 ? rowHeight : (height - rowsTop - (rowCount - 1) * rowSpacing) / rowCount
    readonly property real columnWidth: (width - (columns - 1) * columnSpacing) / columns
    readonly property color lineColor: isRetro ? (isLight ? "#e2e6ec" : "#233042")
                                               : (isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.11))
    readonly property var widths: [0.62, 0.48, 0.72, 0.55]
    readonly property var subWidths: [0.42, 0.56, 0.34, 0.47]

    property bool shown: false

    opacity: active && shown ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 220 } }

    // A fast first answer never flashes the placeholder
    Timer {
        interval: 120
        running: sk.active
        onTriggered: sk.shown = true
    }

    SequentialAnimation on phase {
        running: sk.visible && sk.active && sk.isLive
        loops: Animation.Infinite
        NumberAnimation { from: 0; to: 1; duration: 1400 }
        PauseAnimation { duration: 400 }
    }

    SkeletonBlock {
        skeleton: sk
        visible: sk.heroHeight > 0
        width: sk.width
        height: sk.heroHeight
        radius: 9
    }

    // Rows: leading tile, two text bars and a short right bar
    Repeater {
        model: sk.variant === "rows" ? sk.rowCount * sk.columns : 0

        Item {
            id: row
            required property int index
            readonly property int line: Math.floor(index / sk.columns)
            readonly property real textX: sk.leading > 0 ? sk.leading + 11 : 2
            readonly property real textWidth: width - textX - 40

            x: (index % sk.columns) * (sk.columnWidth + sk.columnSpacing)
            y: sk.rowsTop + line * (sk.rowSize + sk.rowSpacing)
            width: sk.columnWidth
            height: sk.rowSize

            Rectangle {
                visible: sk.dividers && row.line > 0
                width: row.width
                height: 1
                color: sk.lineColor
            }

            SkeletonBlock {
                skeleton: sk
                offsetX: row.x + x
                x: 2
                anchors.verticalCenter: parent.verticalCenter
                width: sk.leading
                height: sk.leadingHeight
                radius: 7
            }

            SkeletonBlock {
                skeleton: sk
                offsetX: row.x + x
                x: row.textX
                y: sk.singleLine ? (row.height - height) / 2 : row.height / 2 - height - 2
                width: row.textWidth * sk.widths[row.index % 4]
                height: 8
            }

            SkeletonBlock {
                skeleton: sk
                offsetX: row.x + x
                visible: !sk.singleLine
                x: row.textX
                y: row.height / 2 + 3
                width: row.textWidth * sk.subWidths[row.index % 4]
                height: 6
            }

            SkeletonBlock {
                skeleton: sk
                offsetX: row.x + x
                x: row.width - width - 2
                y: sk.singleLine ? (row.height - height) / 2 : row.height / 2 - height - 2
                width: 26
                height: 7
            }
        }
    }

    // Table: logo, name and two number columns
    Repeater {
        model: sk.variant === "table" ? sk.rowCount : 0

        Item {
            id: entry
            required property int index
            y: index * sk.rowSize
            width: sk.width
            height: sk.rowSize

            Rectangle {
                visible: entry.index > 0
                width: entry.width
                height: 1
                color: sk.lineColor
            }

            SkeletonBlock {
                skeleton: sk
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                radius: 5
            }

            SkeletonBlock {
                skeleton: sk
                x: 22
                anchors.verticalCenter: parent.verticalCenter
                width: (entry.width - 122) * sk.widths[entry.index % 4]
                height: 8
            }

            Repeater {
                model: 2

                Item {
                    id: figure
                    required property int index
                    x: entry.width - (2 - index) * 50 + 6
                    width: 44
                    height: entry.height

                    SkeletonBlock {
                        skeleton: sk
                        offsetX: figure.x + x
                        x: figure.width - width
                        y: figure.height / 2 - height - 1
                        width: 26
                        height: 8
                    }

                    SkeletonBlock {
                        skeleton: sk
                        offsetX: figure.x + x
                        x: figure.width - width
                        y: figure.height / 2 + 3
                        width: 20
                        height: 6
                    }
                }
            }
        }
    }

    // Cards: bordered rows, with a leading tile and either status boxes or a short right bar
    Repeater {
        model: sk.variant === "cards" ? sk.rowCount : 0

        Rectangle {
            id: card
            required property int index
            readonly property real textX: sk.leading > 0 ? sk.leading + 18 : 9
            readonly property real textWidth: width - textX - (sk.boxes > 0 ? sk.boxes * 24 + 14 : 46)

            y: index * (sk.rowSize + sk.rowSpacing)
            width: sk.width
            height: sk.rowSize
            radius: 8
            color: "transparent"
            border.width: 1
            border.color: sk.isRetro && sk.isLight ? "#b0bccd" : sk.lineColor

            SkeletonBlock {
                skeleton: sk
                x: 9
                anchors.verticalCenter: parent.verticalCenter
                width: sk.leading
                height: sk.leadingHeight
                radius: 6
            }

            SkeletonBlock {
                skeleton: sk
                x: card.textX
                y: card.height / 2 - height - 1
                width: card.textWidth * sk.widths[card.index % 4]
                height: 8
            }

            SkeletonBlock {
                skeleton: sk
                x: card.textX
                y: card.height / 2 + 4
                width: card.textWidth * sk.subWidths[card.index % 4]
                height: 6
            }

            SkeletonBlock {
                skeleton: sk
                visible: sk.boxes === 0
                x: card.width - width - 9
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 7
            }

            Repeater {
                model: sk.boxes

                SkeletonBlock {
                    required property int index
                    skeleton: sk
                    x: card.width - 8 - (sk.boxes - index) * 24 + 4
                    y: (card.height - height) / 2
                    width: 20
                    height: 20
                }
            }
        }
    }

    // Contribution wall: only each column's opacity follows the sweep, so the cells stay static
    Item {
        id: wall
        readonly property real cell: Math.max(4, Math.min((sk.width - 14 - 52 * 1.5) / 53, (sk.height - 15 - 6 * 1.5) / 7))
        readonly property real gridWidth: 53 * cell + 52 * 1.5

        x: 14 + Math.max(0, (sk.width - 14 - gridWidth) / 2)
        y: Math.max(0, (sk.height - 15 - 7 * cell - 6 * 1.5) / 2) + 15

        Repeater {
            model: sk.variant === "grid" ? 53 : 0

            Column {
                id: week
                required property int index
                readonly property real center: sk.phase * (sk.width + 112) - 56 - wall.x
                readonly property real glow: Math.max(0, 1 - Math.abs(x - center) / 56)

                x: index * (wall.cell + 1.5)
                spacing: 1.5
                opacity: sk.isLight ? 1 - 0.6 * glow : 0.5 + 0.5 * glow

                Repeater {
                    model: 7

                    Rectangle {
                        width: wall.cell
                        height: wall.cell
                        radius: 1.4
                        color: sk.isLight ? Qt.rgba(15 / 255, 23 / 255, 42 / 255, 0.10) : Qt.rgba(1, 1, 1, 0.15)
                    }
                }
            }
        }
    }

    // Hero: one figure and two bars, centred
    Item {
        id: hero
        visible: sk.variant === "hero"
        anchors.fill: parent

        SkeletonBlock {
            skeleton: sk
            x: (hero.width - width) / 2
            y: hero.height / 2 - 58
            width: 52
            height: 52
            radius: 26
        }

        SkeletonBlock {
            skeleton: sk
            x: (hero.width - width) / 2
            y: hero.height / 2 + 6
            width: 70
            height: 28
            radius: 8
        }

        SkeletonBlock {
            skeleton: sk
            x: (hero.width - width) / 2
            y: hero.height / 2 + 44
            width: 96
            height: 9
        }
    }

    Item {
        id: extra
        anchors.fill: parent
    }
}
