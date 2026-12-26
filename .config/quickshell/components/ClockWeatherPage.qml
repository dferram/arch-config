import QtQuick
import QtQuick.Layouts

// Weather page of the clock popup (index 3), fed by the shared WeatherService.
Column {
    id: page
    required property var clock    // ClockWidget root
    required property var theme
    spacing: 12

    // Current conditions card
    Rectangle {
        width: parent.width
        implicitHeight: wxNowCol.implicitHeight + 22
        color: (clock.parentWindow && clock.parentWindow.isRetro) ? (theme.isLight ? "#ffffff" : "#151e2b") : theme.surface
        radius: (clock.parentWindow && clock.parentWindow.isRetro) ? 10 : theme.radius
        border.color: theme.borderSubtle
        border.width: 1

        Column {
            id: wxNowCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: 14
            spacing: 6

            RowLayout {
                width: parent.width
                spacing: 14

                Image {
                    width: 46
                    height: 46
                    Layout.alignment: Qt.AlignVCenter
                    source: clock.weatherService ? clock.weatherService.weatherIconUri : ""
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                }

                Column {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 1
                    Text {
                        text: (clock.weatherService ? clock.weatherService.currentTemp : "--") + "°"
                        color: theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 30
                        font.weight: Font.Bold
                    }
                    Text {
                        text: clock.weatherService ? (clock.weatherService.shortDesc + "  ·  feels " + clock.weatherService.feelsLike + "°") : ""
                        color: theme.textSub
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }

                Item { Layout.fillWidth: true }

                Column {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 1
                    Text {
                        anchors.right: parent.right
                        text: clock.weatherService ? clock.weatherService.currentCity : ""
                        color: theme.textSub
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                    Text {
                        anchors.right: parent.right
                        text: clock.weatherService ? ("↓" + clock.weatherService.lowTemp + "°  ↑" + clock.weatherService.highTemp + "°") : ""
                        color: theme.textDim
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                    }
                }
            }
        }
    }

    // Stat chips: humidity / wind / precip / UV
    Row {
        width: parent.width
        spacing: 8

        Repeater {
            model: [
                { k: "HUMIDITY", v: clock.weatherService ? clock.weatherService.currentHumidity : "--" },
                { k: "WIND", v: clock.weatherService ? clock.weatherService.currentWind : "--" },
                { k: "PRECIP", v: clock.weatherService ? clock.weatherService.currentPrecip : "--" },
                { k: "UV", v: clock.weatherService ? clock.weatherService.currentUv : "--" }
            ]

            Rectangle {
                width: (parent.width - 24) / 4
                implicitHeight: wxChipCol.implicitHeight + 14
                color: theme.surface
                radius: 8
                border.color: theme.borderSubtle
                border.width: 1

                Column {
                    id: wxChipCol
                    anchors.centerIn: parent
                    spacing: 1
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.k
                        color: theme.textDim
                        font.family: theme.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.4
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.v
                        color: theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }

    // Hourly strip
    Rectangle {
        visible: clock.weatherService && clock.weatherService.hourlyData.length > 0
        width: parent.width
        implicitHeight: wxHourRow.implicitHeight + 20
        color: theme.surface
        radius: theme.radius
        border.color: theme.borderSubtle
        border.width: 1

        Column {
            anchors.centerIn: parent
            width: parent.width - 24
            spacing: 6

            Text {
                text: "NEXT HOURS"
                color: theme.textDim
                font.family: theme.fontFamily
                font.pixelSize: 9
                font.weight: Font.DemiBold
                font.letterSpacing: 0.5
            }

            Row {
                id: wxHourRow
                width: parent.width
                spacing: 0

                Repeater {
                    model: clock.weatherService ? clock.weatherService.hourlyData.slice(0, 6) : []

                    Column {
                        width: parent.width / 6
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.time
                            color: theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Medium
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.temp + "°"
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }

    // 3-day forecast
    Rectangle {
        visible: clock.weatherService && clock.weatherService.dailyForecast.length > 0
        width: parent.width
        implicitHeight: wxDaysCol.implicitHeight + 18
        color: theme.surface
        radius: theme.radius
        border.color: theme.borderSubtle
        border.width: 1

        Column {
            id: wxDaysCol
            anchors.centerIn: parent
            width: parent.width - 24
            spacing: 8

            Repeater {
                model: clock.weatherService ? clock.weatherService.dailyForecast : []

                Row {
                    width: parent.width
                    spacing: 10

                    Text {
                        width: 76
                        text: modelData.label
                        color: index === 0 ? theme.text : theme.textSub
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: index === 0 ? Font.DemiBold : Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Image {
                        width: 15
                        height: 15
                        anchors.verticalCenter: parent.verticalCenter
                        source: clock.weatherService ? clock.weatherService.weatherSvgUri(modelData.kind, false) : ""
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Item { width: Math.max(4, parent.width - 76 - 15 - 84 - 30); height: 1 }

                    Text {
                        text: modelData.low + "°"
                        color: theme.textDim
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: modelData.high + "°"
                        color: theme.text
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}
