import QtQuick
import "../theme"

Item {
    id: root

    property url frameSource
    property string kind: "photo"
    property string shape: "area"
    property bool audio: true
    property bool showToolbar: true
    property bool isRetro: false
    property bool isLight: false
    property var windows: []

    signal kindChosen(string kind)
    signal shapeChosen(string shape)
    signal audioToggled()
    signal picked(int x, int y, int w, int h)
    signal colorPicked(string hex)
    signal colorKey(int dx, int dy, bool pick)
    signal pointerEntered()
    signal screenRequested()
    signal cancelled()
    signal frameLost()

    property bool dragging: false
    property point dragStart
    property point pointer

    readonly property bool pickingColor: kind === "color"
    readonly property real frameRatio: frame.implicitWidth / Math.max(1, width)

    // Arrow keys move the picker one image pixel at a time
    function nudge(dx, dy) {
        pointer = Qt.point(Math.max(0, Math.min(width - 1 / frameRatio, pointer.x + dx / frameRatio)),
                           Math.max(0, Math.min(height - 1 / frameRatio, pointer.y + dy / frameRatio)));
    }

    function pickHere() {
        if (loupeLoader.item) loupeLoader.item.pick();
    }

    readonly property rect selection: {
        if (pickingColor) return Qt.rect(0, 0, 0, 0);
        if (shape === "area") {
            if (!dragging) return Qt.rect(0, 0, 0, 0);
            const x = Math.round(Math.min(dragStart.x, pointer.x));
            const y = Math.round(Math.min(dragStart.y, pointer.y));
            return Qt.rect(x, y,
                           Math.round(Math.max(dragStart.x, pointer.x)) - x,
                           Math.round(Math.max(dragStart.y, pointer.y)) - y);
        }
        if (!input.containsMouse) return Qt.rect(0, 0, 0, 0);
        if (shape === "screen") return Qt.rect(0, 0, width, height);
        const hit = windows.find(w => pointer.x >= w.x && pointer.x < w.x + w.w && pointer.y >= w.y && pointer.y < w.y + w.h);
        return hit ? Qt.rect(hit.x, hit.y, hit.w, hit.h) : Qt.rect(0, 0, 0, 0);
    }
    readonly property bool hasSelection: selection.width > 0 && selection.height > 0

    onShapeChanged: dragging = false
    onKindChanged: dragging = false
    focus: true
    Component.onCompleted: forceActiveFocus()

    Keys.onPressed: (event) => {
        event.accepted = true;
        if (event.key === Qt.Key_Escape) root.cancelled();
        else if (event.key === Qt.Key_P) root.kindChosen("photo");
        else if (event.key === Qt.Key_R) root.kindChosen("record");
        else if (event.key === Qt.Key_C) root.kindChosen("color");
        else if (root.pickingColor && event.key === Qt.Key_Left) root.colorKey(-1, 0, false);
        else if (root.pickingColor && event.key === Qt.Key_Right) root.colorKey(1, 0, false);
        else if (root.pickingColor && event.key === Qt.Key_Up) root.colorKey(0, -1, false);
        else if (root.pickingColor && event.key === Qt.Key_Down) root.colorKey(0, 1, false);
        else if (root.pickingColor && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) root.colorKey(0, 0, true);
        else if (event.key === Qt.Key_1) root.shapeChosen("area");
        else if (event.key === Qt.Key_2) root.shapeChosen("window");
        else if (event.key === Qt.Key_3) root.shapeChosen("screen");
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.shape === "screen") root.screenRequested();
        else event.accepted = false;
    }

    Theme { id: theme }

    Image {
        id: frame
        anchors.fill: parent
        source: root.frameSource
        cache: false
        asynchronous: true
        fillMode: Image.Stretch
        onStatusChanged: if (status === Image.Error) root.frameLost()
    }

    Item {
        id: shade
        anchors.fill: parent
        visible: frame.status === Image.Ready && !root.pickingColor

        readonly property real holeX: root.hasSelection ? root.selection.x : 0
        readonly property real holeY: root.hasSelection ? root.selection.y : 0
        readonly property real holeW: root.hasSelection ? root.selection.width : 0
        readonly property real holeH: root.hasSelection ? root.selection.height : 0
        readonly property color dim: Qt.rgba(0, 0, 0, 0.45)

        Rectangle { color: shade.dim; width: parent.width; height: shade.holeY }
        Rectangle { color: shade.dim; y: shade.holeY + shade.holeH; width: parent.width; height: parent.height - y }
        Rectangle { color: shade.dim; y: shade.holeY; width: shade.holeX; height: shade.holeH }
        Rectangle { color: shade.dim; x: shade.holeX + shade.holeW; y: shade.holeY; width: parent.width - x; height: shade.holeH }

        Rectangle {
            id: outline
            readonly property int out: root.shape === "screen" ? -2 : 1
            visible: root.hasSelection
            x: root.selection.x - out
            y: root.selection.y - out
            width: root.selection.width + 2 * out
            height: root.selection.height + 2 * out
            color: "transparent"
            border.width: 1
            border.color: "#ffffff"
        }

        Rectangle {
            id: sizeLabel
            readonly property real below: root.selection.y + root.selection.height + 8
            readonly property bool fitsBelow: below + height <= root.height - 8
            visible: root.hasSelection
            width: sizeText.implicitWidth + 16
            height: 24
            radius: 6
            color: "#e6121520"
            x: Math.max(8, Math.min(root.width - width - 8, root.selection.x + root.selection.width - width - (fitsBelow ? 0 : 8)))
            y: fitsBelow ? below : root.selection.y + root.selection.height - height - 8

            Text {
                id: sizeText
                anchors.centerIn: parent
                text: Math.round(root.selection.width * root.frameRatio) + " × " + Math.round(root.selection.height * root.frameRatio)
                color: "#ffffff"
                font.family: theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }
    }

    MouseArea {
        id: input
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.pickingColor || root.shape === "area" ? Qt.CrossCursor : Qt.PointingHandCursor

        function track(mouse) {
            root.pointer = Qt.point(Math.max(0, Math.min(root.width, mouse.x)),
                                    Math.max(0, Math.min(root.height, mouse.y)));
        }

        onEntered: {
            root.pointer = Qt.point(mouseX, mouseY);
            root.pointerEntered();
        }
        onPositionChanged: (mouse) => track(mouse)
        onPressed: (mouse) => {
            track(mouse);
            if (root.pickingColor || root.shape !== "area") return;
            root.dragStart = root.pointer;
            root.dragging = true;
        }
        onReleased: (mouse) => {
            track(mouse);
            if (root.pickingColor) {
                root.pickHere();
                return;
            }
            const s = root.selection;
            if (root.shape === "area") {
                if (root.dragging && s.width >= 5 && s.height >= 5) root.picked(s.x, s.y, s.width, s.height);
                else root.dragging = false;
            } else if (root.hasSelection) {
                root.picked(s.x, s.y, s.width, s.height);
            }
        }
        onCanceled: root.dragging = false
    }

    Loader {
        id: loupeLoader
        active: root.pickingColor && frame.status === Image.Ready
        visible: input.containsMouse
        x: root.pointer.x + 22 + width > root.width ? root.pointer.x - 22 - width : root.pointer.x + 22
        y: root.pointer.y + 22 + height > root.height ? root.pointer.y - 22 - height : root.pointer.y + 22
        sourceComponent: ColorLoupe {
            source: String(root.frameSource).replace("file://", "")
            onPicked: (hex) => root.colorPicked(hex)
            px: Math.min(frame.implicitWidth - 1, Math.floor(root.pointer.x * root.frameRatio + 0.001))
            py: Math.min(frame.implicitHeight - 1, Math.floor(root.pointer.y * root.frameRatio + 0.001))
        }
    }

    Rectangle {
        id: toolbar
        visible: root.showToolbar && frame.status === Image.Ready && !root.dragging
        anchors.horizontalCenter: parent.horizontalCenter
        y: 16
        width: tools.implicitWidth + 12
        height: 44
        radius: root.isRetro ? 10 : theme.radiusLarge
        color: root.isRetro ? "transparent" : "#eb121520"
        border.width: root.isRetro ? 0 : 1
        border.color: theme.border

        Rectangle {
            visible: root.isRetro
            anchors.fill: parent
            radius: parent.radius
            border.width: 1
            border.color: root.isLight ? "#43648f" : "#090d14"
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.isLight ? "#9ebae0" : "#334357" }
                GradientStop { position: 0.49; color: root.isLight ? "#6e93c2" : "#222f40" }
                GradientStop { position: 0.50; color: root.isLight ? "#5b81b3" : "#1a2533" }
                GradientStop { position: 1.0; color: root.isLight ? "#4c70a1" : "#131c27" }
            }

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: 1
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                height: 1
                color: Qt.rgba(1, 1, 1, root.isLight ? 0.6 : 0.2)
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
        }

        Row {
            id: tools
            anchors.centerIn: parent
            spacing: 4

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: kinds.implicitWidth + 4
                height: 36
                radius: root.isRetro ? 8 : theme.radius
                color: root.isRetro ? Qt.rgba(0, 0, 0, 0.18) : theme.surface

                Row {
                    id: kinds
                    anchors.centerIn: parent

                    CaptureButton {
                        icon: "󰄀"
                        label: "Photo"
                        tooltip: "Photo (P)"
                        selected: root.kind === "photo"
                        isRetro: root.isRetro
                        isLight: root.isLight
                        onClicked: root.kindChosen("photo")
                    }
                    CaptureButton {
                        icon: "󰕧"
                        label: "Record"
                        tooltip: "Record (R)"
                        selected: root.kind === "record"
                        isRetro: root.isRetro
                        isLight: root.isLight
                        iconColor: root.kind === "record" && !root.isRetro ? theme.red : "#ffffff"
                        onClicked: root.kindChosen("record")
                    }
                    CaptureButton {
                        icon: "󰈊"
                        label: "Color"
                        tooltip: "Color (C)"
                        selected: root.pickingColor
                        isRetro: root.isRetro
                        isLight: root.isLight
                        onClicked: root.kindChosen("color")
                    }
                }
            }

            Item {
                visible: root.kind !== "color"
                width: 9
                height: 36
                Rectangle { anchors.centerIn: parent; width: 1; height: 20; color: Qt.rgba(1, 1, 1, 0.22) }
            }

            Repeater {
                model: [
                    { shape: "area", icon: "󰩭", tip: "Area (1)" },
                    { shape: "window", icon: "󰖯", tip: "Window (2)" },
                    { shape: "screen", icon: "󰍹", tip: "Screen (3)" }
                ]
                CaptureButton {
                    required property var modelData
                    visible: !root.pickingColor
                    anchors.verticalCenter: parent.verticalCenter
                    icon: modelData.icon
                    tooltip: modelData.tip
                    selected: root.shape === modelData.shape
                    isRetro: root.isRetro
                    isLight: root.isLight
                    onClicked: root.shapeChosen(modelData.shape)
                }
            }

            Item {
                width: 9
                height: 36
                Rectangle { anchors.centerIn: parent; width: 1; height: 20; color: Qt.rgba(1, 1, 1, 0.22) }
            }

            CaptureButton {
                visible: root.kind === "record"
                anchors.verticalCenter: parent.verticalCenter
                icon: root.audio ? "󰕾" : "󰖁"
                iconColor: root.audio ? "#ffffff" : Qt.rgba(1, 1, 1, 0.55)
                tooltip: root.audio ? "System sound on" : "System sound off"
                isRetro: root.isRetro
                isLight: root.isLight
                onClicked: root.audioToggled()
            }

            CaptureButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "󰅖"
                tooltip: "Close (Esc)"
                isRetro: root.isRetro
                isLight: root.isLight
                onClicked: root.cancelled()
            }
        }
    }
}
