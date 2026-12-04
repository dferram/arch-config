import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"

Item {
    id: root

    Theme {
        id: theme
        isLight: (root.parentWindow && root.parentWindow.isLight) ? true : false
    }

    required property var parentWindow
    property string activePopupId: ""
    signal togglePopup(string id)

    readonly property bool isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false

    implicitHeight: pill.implicitHeight
    implicitWidth: pill.implicitWidth
    visible: root.hasExternal

    // Display state
    property bool hasExternal: false
    onHasExternalChanged: {
        if (!hasExternal && root.activePopupId === "display") {
            root.togglePopup("display");
        }
    }
    property string primaryName: "eDP-1"
    property string externalName: "HDMI-A-1"
    property string externalDesc: "External Monitor"
    property string currentPosition: "right"
    property string positionLabel: "Right"

    // Lucide monitor SVG icon
    property string iconDataUri: {
        let col = theme.urlColor(root.hasExternal ? theme.blue : theme.textMuted);
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none'>" +
               "<rect x='2' y='3' width='20' height='14' rx='2.5' stroke='" + col + "' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'/>" +
               "<line x1='8' y1='21' x2='16' y2='21' stroke='" + col + "' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'/>" +
               "<line x1='12' y1='17' x2='12' y2='21' stroke='" + col + "' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'/>" +
               (root.hasExternal ? "<circle cx='18' cy='7' r='1.6' fill='" + theme.urlColor(theme.green) + "' stroke='none'/>" : "") +
               "</svg>";
    }

    Process {
        id: statusProc
        command: ["/home/ferram/.local/bin/hypr-display-manager", "--status"]
        running: true
        stdout: StdioCollector {
            onTextChanged: {
                let trimmed = text.trim();
                if (!trimmed) return;
                try {
                    let data = JSON.parse(trimmed);
                    root.hasExternal = !!data.connected;
                    if (data.primary) {
                        root.primaryName = data.primary.name || "eDP-1";
                    }
                    if (data.external) {
                        root.externalName = data.external.name || "HDMI-A-1";
                        root.externalDesc = data.external.model || data.external.name || "External Monitor";
                    }
                    root.currentPosition = data.position || "right";
                    root.positionLabel = data.position_label || "Right";
                } catch (e) {
                    console.log("Error parsing monitor status: " + e);
                }
            }
        }
    }

    Process {
        id: applyProc
    }

    function applyPosition(pos) {
        root.currentPosition = pos;
        let labels = {
            "left": "Left",
            "right": "Right",
            "top": "Above",
            "bottom": "Below",
            "mirror": "Mirror"
        };
        root.positionLabel = labels[pos] || pos;
        applyProc.command = ["/home/ferram/.local/bin/hypr-display-manager", "--set", pos];
        applyProc.running = true;
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: {
            if (!statusProc.running) {
                statusProc.running = true;
            }
        }
    }

    BarPill {
        id: pill
        iconSource: root.iconDataUri
        text: ""
        customPadding: 8
        accentColor: root.hasExternal ? theme.blue : theme.textMuted
        active: root.activePopupId === "display"

        onClicked: {
            if (!statusProc.running) statusProc.running = true;
            root.togglePopup("display");
        }
    }

    // Popover Window
    PopupWindow {
        id: popup
        anchor.window: root.parentWindow
        anchor.item: pill
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 8

        visible: root.hasExternal && root.activePopupId === "display"
        implicitWidth: 300
        implicitHeight: cardLayout.implicitHeight + 42
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 10
            color: (root.parentWindow && root.parentWindow.isRetro) ? "transparent" : theme.popupBg
            border.color: theme.border
            border.width: (root.parentWindow && root.parentWindow.isRetro) ? 0 : 1
            radius: theme.radiusLarge

            PopupThemeBackdrop {
                isRetro: (root.parentWindow && root.parentWindow.isRetro) ? true : false
                isLight: theme.isLight
                cardRadius: parent.radius
            }

            opacity: popup.visible ? 1.0 : 0.0
            scale: popup.visible ? 1.0 : 0.96
            transformOrigin: Item.Top
            transform: Translate {
                y: popup.visible ? 0 : -6
                Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }

            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            Column {
                id: cardLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 12

                // Header
                RowLayout {
                    width: parent.width
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: theme.radiusSmall
                        color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.15)
                        border.color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.35)
                        border.width: 1

                        Image {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            source: root.iconDataUri
                        }
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: "Display Layout"
                            color: theme.text
                            font.family: theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: root.externalDesc + " · " + root.externalName
                            color: theme.blueLight
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 20
                        Layout.preferredWidth: posBadgeTxt.implicitWidth + 12
                        radius: 6
                        color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.35)

                        Text {
                            id: posBadgeTxt
                            anchors.centerIn: parent
                            text: root.positionLabel
                            color: theme.blueLight
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }
                }

                // Live Visual Arrangement Preview
                RetroWell {
                    id: previewBox
                    width: parent.width
                    height: 82
                    isRetro: root.isRetro
                    isLight: theme.isLight
                    flatColor: Qt.rgba(0, 0, 0, 0.28)
                    flatBorder: theme.borderSubtle
                    flatRadius: 12
                    clip: true

                    readonly property real pW: 44
                    readonly property real pH: 28
                    readonly property real eW: 54
                    readonly property real eH: 32
                    readonly property real gap: 6
                    readonly property real cx: width / 2
                    readonly property real cy: height / 2

                    // Primary Laptop Screen
                    Rectangle {
                        id: primaryScreen
                        width: previewBox.pW
                        height: previewBox.pH
                        radius: 5
                        color: Qt.rgba(1, 1, 1, 0.10)
                        border.color: Qt.rgba(1, 1, 1, 0.32)
                        border.width: 1

                        x: {
                            if (root.currentPosition === "left") return previewBox.cx + previewBox.gap / 2;
                            if (root.currentPosition === "right") return previewBox.cx - (previewBox.pW + previewBox.eW + previewBox.gap) / 2;
                            return previewBox.cx - width / 2;
                        }
                        y: {
                            if (root.currentPosition === "top") return previewBox.cy + previewBox.gap / 2;
                            if (root.currentPosition === "bottom") return previewBox.cy - (previewBox.pH + previewBox.eH + previewBox.gap) / 2;
                            return previewBox.cy - height / 2;
                        }

                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: "1"
                            color: theme.textSub
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }
                    }

                    // External Monitor Screen
                    Rectangle {
                        id: externalScreen
                        width: previewBox.eW
                        height: previewBox.eH
                        radius: 5
                        color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.24)
                        border.color: theme.blueLight
                        border.width: 1.5

                        x: {
                            if (root.currentPosition === "left") return previewBox.cx - (previewBox.pW + previewBox.eW + previewBox.gap) / 2;
                            if (root.currentPosition === "right") return primaryScreen.x + previewBox.pW + previewBox.gap;
                            return previewBox.cx - width / 2;
                        }
                        y: {
                            if (root.currentPosition === "top") return previewBox.cy - (previewBox.pH + previewBox.eH + previewBox.gap) / 2;
                            if (root.currentPosition === "bottom") return primaryScreen.y + previewBox.pH + previewBox.gap;
                            return previewBox.cy - height / 2;
                        }

                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: root.currentPosition === "mirror" ? "1 · 2" : "2"
                            color: "#ffffff"
                            font.family: theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }
                    }
                }

                // Position Controls
                Column {
                    width: parent.width
                    spacing: 8

                    Text {
                        text: "EXTERNAL DISPLAY POSITION"
                        color: theme.textMuted
                        font.family: theme.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        font.letterSpacing: 0.6
                    }

                    Grid {
                        width: parent.width
                        columns: 2
                        spacing: 8

                        Repeater {
                            model: [
                                { "key": "left",   "label": "Left",  "icon": "󰁍" },
                                { "key": "right",  "label": "Right", "icon": "󰁔" },
                                { "key": "top",    "label": "Above", "icon": "󰁝" },
                                { "key": "bottom", "label": "Below", "icon": "󰁅" }
                            ]

                            delegate: RetroMetalButton {
                                required property var modelData
                                readonly property bool isActive: root.currentPosition === modelData.key
                                width: (parent.width - 8) / 2
                                height: 36
                                isRetro: root.isRetro
                                isLight: theme.isLight
                                hovered: posMa.containsMouse
                                pressed: posMa.pressed
                                retroRadius: 10
                                flatColor: isActive
                                    ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.24)
                                    : (posMa.containsMouse ? theme.surfaceHover : theme.surface)
                                flatBorder: isActive ? theme.blue : theme.borderSubtle
                                accentEdge: isActive ? theme.blue : "#00000000"

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.icon
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        color: isActive ? theme.blueLight : theme.textMuted
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        color: isActive ? theme.blueLight : theme.text
                                        font.family: theme.fontFamily
                                        font.pixelSize: 12
                                        font.weight: isActive ? Font.Bold : Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: posMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.applyPosition(modelData.key)
                                }
                            }
                        }
                    }

                    // Mirror Button (Full Width)
                    RetroMetalButton {
                        readonly property bool isMirror: root.currentPosition === "mirror"
                        width: parent.width
                        height: 36
                        isRetro: root.isRetro
                        isLight: theme.isLight
                        hovered: mouseMirror.containsMouse
                        pressed: mouseMirror.pressed
                        retroRadius: 10
                        flatColor: isMirror
                            ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.24)
                            : (mouseMirror.containsMouse ? theme.surfaceHover : theme.surface)
                        flatBorder: isMirror ? theme.blue : theme.borderSubtle
                        accentEdge: isMirror ? theme.blue : "#00000000"

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰍺"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                                color: parent.parent.isMirror ? theme.blueLight : theme.textMuted
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Mirror Display"
                                color: parent.parent.isMirror ? theme.blueLight : theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 12
                                font.weight: parent.parent.isMirror ? Font.Bold : Font.Medium
                            }
                        }

                        MouseArea {
                            id: mouseMirror
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.applyPosition("mirror")
                        }
                    }
                }

                // Divider
                Rectangle {
                    width: parent.width
                    height: 1
                    color: theme.borderSubtle
                }

                // Footer with Advanced GUI launcher
                RetroMetalButton {
                    width: parent.width
                    height: 30
                    isRetro: root.isRetro
                    isLight: theme.isLight
                    hovered: mouseAdv.containsMouse
                    pressed: mouseAdv.pressed
                    retroRadius: 8
                    flatColor: mouseAdv.containsMouse ? theme.surfaceHover : Qt.rgba(1, 1, 1, 0.04)
                    flatBorder: mouseAdv.containsMouse ? theme.border : "transparent"

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰒓"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            color: theme.blueLight
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Advanced display settings"
                            color: theme.blueLight
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: mouseAdv
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.togglePopup("");
                            applyProc.command = ["/home/ferram/.local/bin/hypr-display-manager", "--gui"];
                            applyProc.running = true;
                        }
                    }
                }
            }
        }
    }
}
