import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../theme"

// GitHub page of the clock popup (index 4): contributions, streak and open PRs.
Column {
    id: page
    required property var clock    // ClockWidget root
    required property var theme
    spacing: 10

    function reveal() { ghRevealAnim.restart(); }

    // Profile + stats card
    Rectangle {
        width: parent.width
        implicitHeight: ghProfileCol.implicitHeight + 28
        color: theme.surface
        radius: theme.radius
        border.color: theme.borderSubtle
        border.width: 1

        Column {
            id: ghProfileCol
            anchors.centerIn: parent
            width: parent.width - 28
            spacing: 12

            RowLayout {
                width: parent.width
                spacing: 12

                ClippingRectangle {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    radius: 20
                    color: theme.isLight ? Qt.rgba(0, 0, 0, 0.07) : Qt.rgba(1, 1, 1, 0.07)

                    Image {
                        anchors.fill: parent
                        source: clock.ghAvatar !== "" ? "file://" + clock.ghAvatar : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize: Qt.size(96, 96)
                    }
                }

                Column {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    Text {
                        width: parent.width
                        text: clock.ghName !== "" ? clock.ghName : clock.ghUser
                        elide: Text.ElideRight
                        color: theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }
                    Text {
                        width: parent.width
                        text: "@" + clock.ghUser
                        elide: Text.ElideRight
                        color: theme.textMuted
                        font.family: theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }
                }

                Image {
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    Layout.alignment: Qt.AlignVCenter
                    source: Paths.icons + "github.svg"
                    visible: !theme.isLight
                    opacity: 0.75
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: theme.isLight ? Qt.rgba(0, 0, 0, 0.10) : theme.borderSubtle
            }

            RowLayout {
                width: parent.width
                spacing: 0

                Repeater {
                    model: [
                        { v: String(clock.ghTodayCount), l: "today" },
                        { v: clock.ghStreak + "d", l: "streak" },
                        { v: clock.ghLongest + "d", l: "longest" },
                        { v: String(clock.ghTotal).replace(/\B(?=(\d{3})+(?!\d))/g, ","), l: "this year" }
                    ]

                    Column {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        spacing: 2

                        Text {
                            text: modelData.v
                            font.features: { "tnum": 1 }
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: modelData.l
                            color: theme.textMuted
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }
                }
            }
        }
    }

    // Contribution heatmap card
    Rectangle {
        visible: clock.ghHeat.length > 0
        width: parent.width
        implicitHeight: ghHeatCol.implicitHeight + 28
        color: theme.surface
        radius: theme.radius
        border.color: theme.borderSubtle
        border.width: 1

        Column {
            id: ghHeatCol
            anchors.centerIn: parent
            width: parent.width - 28
            spacing: 8

            RowLayout {
                width: parent.width

                Text {
                    Layout.fillWidth: true
                    text: clock.ghMonthName
                    color: theme.textMuted
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                Text {
                    text: clock.ghMonthCount.toLocaleString(Qt.locale("en_US"), 'f', 0) + (clock.ghMonthCount === 1 ? " contribution" : " contributions")
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
            }

            Item {
                width: parent.width
                height: 12

                Repeater {
                    model: ["S", "M", "T", "W", "T", "F", "S"]
                    Text {
                        x: index * ghGrid.step
                        width: ghGrid.cell
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: theme.textDim
                        font.family: theme.fontFamily
                        font.pixelSize: 10
                    }
                }
            }

            Item {
                id: ghGrid
                property real cell: (width - 6 * 4) / 7
                property real step: cell + 4
                property int weeks: clock.ghHeat.reduce((n, x) => Math.max(n, x.r + 1), 0)
                property real reveal: 1
                width: parent.width
                height: weeks * 22 + Math.max(0, weeks - 1) * 4

                NumberAnimation { id: ghRevealAnim; target: ghGrid; property: "reveal"; from: 0; to: 1; duration: 620; easing.type: Easing.OutCubic }

                Repeater {
                    model: clock.ghHeat
                    Rectangle {
                        x: modelData.c * ghGrid.step
                        y: modelData.r * 26
                        width: ghGrid.cell
                        height: 22
                        radius: 5
                        color: clock.ghLevelColor(modelData.level, modelData.future)
                        border.width: modelData.today ? 1 : 0
                        border.color: Qt.rgba(theme.text.r, theme.text.g, theme.text.b, 0.8)
                        opacity: Math.max(0, Math.min(1, (ghGrid.reveal * 9 - modelData.r) / 3))
                    }
                }
            }

            Row {
                anchors.right: parent.right
                spacing: 3

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Less"
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 10
                }
                Repeater {
                    model: 5
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 9
                        height: 9
                        radius: 2
                        color: clock.ghLevelColor(index, false)
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "More"
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 10
                }
            }
        }
    }

    // Open pull requests card
    Rectangle {
        visible: clock.ghPrs.length > 0
        width: parent.width
        implicitHeight: ghPrsCol.implicitHeight + 24
        color: theme.surface
        radius: theme.radius
        border.color: theme.borderSubtle
        border.width: 1

        Column {
            id: ghPrsCol
            anchors.centerIn: parent
            width: parent.width - 28
            spacing: 0

            RowLayout {
                width: parent.width
                height: 20

                Text {
                    Layout.fillWidth: true
                    text: "Open pull requests"
                    color: theme.textMuted
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                Text {
                    text: clock.ghPrsCount
                    color: theme.textDim
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
            }

            Item { width: 1; height: 8 }

            Repeater {
                model: clock.ghPrs

                Item {
                    width: ghPrsCol.width
                    height: 46

                    Rectangle {
                        anchors.top: parent.top
                        width: parent.width
                        height: 1
                        color: theme.isLight ? Qt.rgba(0, 0, 0, 0.10) : theme.borderSubtle
                    }

                    Rectangle {
                        anchors.fill: prMa
                        anchors.topMargin: 2
                        anchors.bottomMargin: 1
                        radius: 8
                        color: theme.surfaceHover
                        opacity: prMa.containsMouse ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                    }

                    MouseArea {
                        id: prMa
                        anchors.fill: parent
                        anchors.leftMargin: -8
                        anchors.rightMargin: -8
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (modelData.url) Qt.openUrlExternally(modelData.url)
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 10

                        Image {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            Layout.alignment: Qt.AlignVCenter
                            sourceSize: Qt.size(32, 32)
                            source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='%233fb950' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><circle cx='6' cy='6' r='2.5'/><circle cx='6' cy='18' r='2.5'/><circle cx='18' cy='18' r='2.5'/><path d='M6 8.5v7'/><path d='M18 15.5V10a4 4 0 0 0-4-4h-2'/><path d='m14 3.5-2.5 2.5L14 8.5'/></svg>"
                        }

                        Column {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 0
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                text: modelData.title
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }
                            Text {
                                width: parent.width
                                text: modelData.repo + " #" + modelData.number + " \u00b7 " + modelData.ago
                                elide: Text.ElideRight
                                color: theme.textMuted
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }
                    }
                }
            }
        }
    }
}
