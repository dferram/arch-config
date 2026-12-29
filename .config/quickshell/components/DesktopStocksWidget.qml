import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 448
    implicitHeight: 207
    width: implicitWidth
    height: implicitHeight

    radius: widgetTheme === "retro" ? 20 : theme.radius
    color: widgetTheme === "glass" ? (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass) : "transparent"
    border.color: widgetTheme === "glass" ? (isLight ? Qt.rgba(1, 1, 1, 0.72) : (hoverArea.containsMouse ? theme.border : theme.borderSubtle)) : "transparent"
    border.width: widgetTheme === "glass" ? 1 : 0
    clip: true

    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
    readonly property bool isRetro: widgetTheme === "retro"
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    WidgetThemeBackdrop {
        widgetTheme: root.widgetTheme
        widgetColorMode: root.widgetColorMode
        retroHeaderHeight: 38
        retroHeaderTop: "#166534"
        retroHeaderBot: "#052e16"
    }

    property var stockList: []
    property var fxList: []
    property string updatedAt: ""
    property bool loading: false
    property bool loaded: false

    Process {
        id: feedProc
        command: ["python3", Quickshell.shellPath("scripts/stocks-feed.py")]
        running: true
        onRunningChanged: {
            if (running) root.loading = true;
            else root.loaded = true;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    let d = JSON.parse(text.trim());
                    if (d.stocks && Array.isArray(d.stocks)) root.stockList = d.stocks;
                    if (d.fx && Array.isArray(d.fx)) root.fxList = d.fx;
                    if (d.ts) root.updatedAt = d.ts;
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 300000
        running: root.isLive
        repeat: true
        onTriggered: if (!feedProc.running) feedProc.running = true
    }

    function refreshNow() {
        if (!feedProc.running) feedProc.running = true;
    }

    function chgColor(v) {
        return v >= 0
            ? (root.isLight ? "#047857" : "#34d399")
            : (root.isLight ? "#b91c1c" : "#f87171");
    }

    function fmtPrice(v) {
        if (v >= 1000) return v.toLocaleString(Qt.locale("en_US"), 'f', 2);
        if (v >= 100) return v.toFixed(2);
        return v.toFixed(v >= 10 ? 2 : 4);
    }

    WidgetDragArea {
        id: hoverArea
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        idleCursor: Qt.PointingHandCursor
        onPressed: (mouse) => {
            if (mouse.button === Qt.RightButton && wrapper && wrapper.overlay && wrapper.overlay.openContextMenu) wrapper.overlay.openContextMenu(wrapper);
        }
        // A click on the header refreshes the feed
        onTapped: (mouse) => {
            if (mouse.y <= 44 && !feedProc.running) feedProc.running = true;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 13
        anchors.rightMargin: 13
        anchors.topMargin: root.isRetro ? 6 : 11
        anchors.bottomMargin: 11
        spacing: root.isRetro ? 9 : 8

        // Header Row
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            spacing: 8

            Rectangle {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                Layout.alignment: Qt.AlignVCenter
                radius: 6
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#34d399" }
                    GradientStop { position: 1.0; color: "#047857" }
                }
                border.width: 1
                border.color: Qt.rgba(0, 0, 0, 0.40)

                Text {
                    anchors.centerIn: parent
                    text: "󰄪"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 13
                    color: "#ffffff"
                }

                Rectangle {
                    visible: root.isRetro
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.margins: 1
                    height: parent.height * 0.46
                    radius: 5
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.48) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.04) }
                    }
                }
            }

            Text {
                text: "Markets"
                color: root.isRetro ? "#ffffff" : (root.isLight ? "#0f172a" : "#ffffff")
                font.family: theme.fontFamily
                font.pixelSize: 12
                font.bold: true
                Layout.alignment: Qt.AlignVCenter
            }

            Text {
                text: root.loading ? "updating…" : (root.updatedAt !== "" ? "as of " + root.updatedAt : "")
                color: root.isRetro ? "#a7f3d0" : (root.isLight ? "#475569" : theme.textDim)
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 9
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                elide: Text.ElideRight
            }

        }

        // Two market panels side by side
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            // Stocks panel
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                radius: root.isRetro ? 8 : 9
                color: root.isRetro ? (root.isLight ? "#cbd5e1" : "#0a1019") : (root.isLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(0, 0, 0, 0.22))
                border.color: root.isRetro ? (root.isLight ? "#94a3b8" : "#334155") : (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.08))
                border.width: root.isRetro ? 1.2 : 1
                clip: true

                // Inner top inset shadow (retro well)
                Rectangle {
                    visible: root.isRetro
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    height: 5
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, root.isLight ? 0.14 : 0.42) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                Column {
                    id: stocksCol
                    // Rows shrink so the whole list fits the panel
                    readonly property real rowH: Math.max(15, Math.min(25, Math.floor((height - 12) / Math.max(1, root.stockList.length)) - spacing))
                    anchors.fill: parent
                    anchors.margins: 7
                    spacing: 3

                    Text {
                        text: "STOCKS"
                        color: root.isRetro ? (root.isLight ? "#334155" : "#86efac") : (root.isLight ? "#475569" : theme.textDim)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 8
                        font.bold: true
                        font.letterSpacing: 0.8
                    }

                    Repeater {
                        model: root.stockList
                        delegate: Rectangle {
                            id: sRow
                            required property var modelData
                            enabled: root.loaded
                            opacity: root.loaded ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 180 } }
                            width: parent.width
                            height: stocksCol.rowH
                            radius: 5
                            color: sMa.containsMouse
                                ? (root.isLight ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.10))
                                : (root.isRetro ? (root.isLight ? "#dde4ee" : "#131c29") : (root.isLight ? Qt.rgba(0, 0, 0, 0.025) : Qt.rgba(1, 1, 1, 0.03)))
                            border.width: root.isRetro ? 1 : 0
                            border.color: root.isRetro ? (root.isLight ? "#b8c5d6" : "#1e293b") : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 7
                                anchors.rightMargin: 5
                                spacing: 6

                                // Company logo chip (white mark on the brand color)
                                Rectangle {
                                    visible: !!sRow.modelData.logo
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 15
                                    radius: 3
                                    color: sRow.modelData.logoBg || "#1e293b"

                                    Image {
                                        anchors.centerIn: parent
                                        width: 16
                                        height: 11
                                        sourceSize: Qt.size(64, 44)
                                        source: sRow.modelData.logo ? "file://" + Quickshell.shellPath("icons/" + sRow.modelData.logo) : ""
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        mipmap: true
                                    }
                                }

                                Text {
                                    text: sRow.modelData.sym
                                    color: root.isLight ? "#0f172a" : "#ffffff"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                    Layout.preferredWidth: sRow.modelData.logo ? 16 : 34
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: sRow.modelData.name
                                    color: root.isLight ? "#475569" : theme.textDim
                                    font.family: theme.fontFamily
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: root.fmtPrice(sRow.modelData.price)
                                    color: root.isLight ? "#0f172a" : "#e2e8f0"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                }

                                Rectangle {
                                    Layout.preferredWidth: 46
                                    Layout.preferredHeight: Math.min(17, sRow.height - 4)
                                    radius: 4
                                    color: sRow.modelData.chg >= 0
                                        ? (root.isRetro ? "#047857" : Qt.rgba(16/255, 185/255, 129/255, 0.22))
                                        : (root.isRetro ? "#b91c1c" : Qt.rgba(239/255, 68/255, 68/255, 0.22))
                                    border.width: 1
                                    border.color: sRow.modelData.chg >= 0
                                        ? Qt.rgba(52/255, 211/255, 153/255, 0.55)
                                        : Qt.rgba(248/255, 113/255, 113/255, 0.55)

                                    Text {
                                        anchors.centerIn: parent
                                        text: (sRow.modelData.chg >= 0 ? "+" : "") + sRow.modelData.chg.toFixed(1) + "%"
                                        color: (root.isRetro || root.isLight) ? "#ffffff" : root.chgColor(sRow.modelData.chg)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                        font.bold: true
                                    }
                                }
                            }

                            MouseArea {
                                id: sMa
                                anchors.fill: parent
                                hoverEnabled: true
                            }
                        }
                    }
                }
            }

            // FX & Crypto panel
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                radius: root.isRetro ? 8 : 9
                color: root.isRetro ? (root.isLight ? "#cbd5e1" : "#0a1019") : (root.isLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(0, 0, 0, 0.22))
                border.color: root.isRetro ? (root.isLight ? "#94a3b8" : "#334155") : (root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.08))
                border.width: root.isRetro ? 1.2 : 1
                clip: true

                Rectangle {
                    visible: root.isRetro
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    height: 5
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, root.isLight ? 0.14 : 0.42) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                Column {
                    id: fxCol
                    // Rows shrink so the whole list fits the panel
                    readonly property real rowH: Math.max(15, Math.min(25, Math.floor((height - 12) / Math.max(1, root.fxList.length)) - spacing))
                    anchors.fill: parent
                    anchors.margins: 7
                    spacing: 3

                    Text {
                        text: "FX & CRYPTO"
                        color: root.isRetro ? (root.isLight ? "#334155" : "#86efac") : (root.isLight ? "#475569" : theme.textDim)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 8
                        font.bold: true
                        font.letterSpacing: 0.8
                    }

                    Repeater {
                        model: root.fxList
                        delegate: Rectangle {
                            id: fRow
                            required property var modelData
                            enabled: root.loaded
                            opacity: root.loaded ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 180 } }
                            width: parent.width
                            height: fxCol.rowH
                            radius: 5
                            color: fMa.containsMouse
                                ? (root.isLight ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.10))
                                : (root.isRetro ? (root.isLight ? "#dde4ee" : "#131c29") : (root.isLight ? Qt.rgba(0, 0, 0, 0.025) : Qt.rgba(1, 1, 1, 0.03)))
                            border.width: root.isRetro ? 1 : 0
                            border.color: root.isRetro ? (root.isLight ? "#b8c5d6" : "#1e293b") : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 7
                                anchors.rightMargin: 5
                                spacing: 6

                                Text {
                                    text: fRow.modelData.sym
                                    color: root.isLight ? "#0f172a" : "#ffffff"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                    Layout.preferredWidth: 56
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: fRow.modelData.name
                                    color: root.isLight ? "#475569" : theme.textDim
                                    font.family: theme.fontFamily
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: root.fmtPrice(fRow.modelData.price)
                                    color: root.isLight ? "#0f172a" : "#e2e8f0"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                }

                                Rectangle {
                                    Layout.preferredWidth: 46
                                    Layout.preferredHeight: Math.min(17, fRow.height - 4)
                                    radius: 4
                                    color: fRow.modelData.chg >= 0
                                        ? (root.isRetro ? "#047857" : Qt.rgba(16/255, 185/255, 129/255, 0.22))
                                        : (root.isRetro ? "#b91c1c" : Qt.rgba(239/255, 68/255, 68/255, 0.22))
                                    border.width: 1
                                    border.color: fRow.modelData.chg >= 0
                                        ? Qt.rgba(52/255, 211/255, 153/255, 0.55)
                                        : Qt.rgba(248/255, 113/255, 113/255, 0.55)

                                    Text {
                                        anchors.centerIn: parent
                                        text: (fRow.modelData.chg >= 0 ? "+" : "") + fRow.modelData.chg.toFixed(1) + "%"
                                        color: (root.isRetro || root.isLight) ? "#ffffff" : root.chgColor(fRow.modelData.chg)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                        font.bold: true
                                    }
                                }
                            }

                            MouseArea {
                                id: fMa
                                anchors.fill: parent
                                hoverEnabled: true
                            }
                        }
                    }
                }
            }
        }
    }

    WidgetSkeleton {
        active: !root.loaded
        isLight: root.isLight
        isRetro: root.isRetro
        isLive: root.isLive
        variant: "rows"
        columns: 2
        columnSpacing: 22
        rows: 6
        rowHeight: 18
        rowSpacing: 3
        leading: 22
        leadingHeight: 15
        singleLine: true
        dividers: false
        anchors.fill: parent
        anchors.topMargin: root.isRetro ? 62 : 66
        anchors.bottomMargin: 18
        anchors.leftMargin: 20
        anchors.rightMargin: 20
    }
}
