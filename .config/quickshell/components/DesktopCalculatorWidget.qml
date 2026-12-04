import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 216
    implicitHeight: 207
    width: implicitWidth
    height: implicitHeight

    radius: 20
    color: widgetTheme === "retro"
        ? (isLight ? "#cbd5e1" : "#1a2636")
        : (widgetTheme === "dynamic" ? Qt.rgba(theme.blueDeep.r, theme.blueDeep.g, theme.blueDeep.b, 0.74) : (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass))
    border.color: widgetTheme === "retro"
        ? (isLight ? "#94a3b8" : "#64748b")
        : (widgetTheme === "dynamic" ? Qt.rgba(theme.blueLight.r, theme.blueLight.g, theme.blueLight.b, 0.44) : (isLight ? Qt.rgba(1, 1, 1, 0.72) : theme.borderSubtle))
    border.width: widgetTheme === "retro" ? 1.5 : 1
    clip: true

    // Global theme: "dynamic" -> 0 (Dynamic Glass), "retro" -> 1 (Retro Mac Dashboard)
    property string widgetTheme: "dynamic"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"
    readonly property int calcStyle: widgetTheme === "retro" ? 1 : 0

    function findWrapper() {
        let p = root.parent;
        while (p) {
            if (p.overlay !== undefined && p.startDrag !== undefined) return p;
            if (p.wrapperRef !== undefined) return p.wrapperRef;
            p = p.parent;
        }
        return null;
    }
    readonly property var wrapper: findWrapper()

    // Calculator Engine
    property string expression: ""
    property string displayValue: "0"
    property bool justEvaluated: false

    function formatNumber(n) {
        if (!isFinite(n) || isNaN(n)) return "Error";
        let rounded = Math.round(n * 1e9) / 1e9;
        let parts = String(rounded).split(".");
        parts[0] = parts[0].replace(/\B(?=(\d{3})+(?!\d))/g, ",");
        return parts.join(".");
    }

    function tryEval(exprStr) {
        let cleaned = exprStr.replace(/×/g, "*").replace(/÷/g, "/").replace(/,/g, "");
        // Convert trailing % like 50% -> (50/100)
        cleaned = cleaned.replace(/(\d+(?:\.\d+)?)%/g, "($1/100)");
        if (!/^[0-9+\-*/().\s]+$/.test(cleaned)) return null;
        try {
            let fn = new Function("return (" + cleaned + ");");
            let res = fn();
            if (typeof res === "number" && isFinite(res)) return res;
        } catch (e) {}
        return null;
    }

    function pressKey(key) {
        if (key === "C") {
            expression = "";
            displayValue = "0";
            justEvaluated = false;
            return;
        }
        if (key === "⌫") {
            if (justEvaluated) {
                expression = "";
                displayValue = "0";
                justEvaluated = false;
                return;
            }
            if (expression.length > 0) {
                expression = expression.slice(0, -1);
                let live = expression.length > 0 ? tryEval(expression) : 0;
                if (live !== null) displayValue = formatNumber(live);
                else if (expression.length === 0) displayValue = "0";
            }
            return;
        }
        if (key === "=") {
            if (expression.length === 0) return;
            let res = tryEval(expression);
            if (res !== null) {
                displayValue = formatNumber(res);
                expression = String(Math.round(res * 1e9) / 1e9);
                justEvaluated = true;
            } else {
                displayValue = "Error";
            }
            return;
        }

        const isOp = ["+", "-", "×", "÷"].indexOf(key) !== -1;
        if (justEvaluated) {
            if (isOp) {
                justEvaluated = false;
            } else {
                expression = "";
                justEvaluated = false;
            }
        }

        if (isOp && expression.length === 0) {
            if (key === "-") expression = "-";
            return;
        }
        if (isOp && ["+", "-", "×", "÷"].indexOf(expression.slice(-1)) !== -1) {
            expression = expression.slice(0, -1) + key;
            return;
        }

        expression += key;
        let live = tryEval(expression);
        if (live !== null) {
            displayValue = formatNumber(live);
        } else {
            // Show current trailing number or expression
            let m = expression.match(/([0-9.]+)$/);
            if (m) displayValue = m[1];
        }
    }

    // Retro Mac Metallic Background (Dark Slate / Light Brushed Aluminum)
    Rectangle {
        visible: root.calcStyle === 1
        anchors.fill: parent
        radius: 20
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.isLight ? "#e5e7eb" : "#1e293b" }
            GradientStop { position: 0.35; color: root.isLight ? "#cbd5e1" : "#1a2636" }
            GradientStop { position: 0.75; color: root.isLight ? "#b6c0ce" : "#131c28" }
            GradientStop { position: 1.0; color: root.isLight ? "#94a3b8" : "#0e151f" }
        }
        border.width: 1.5
        border.color: root.isLight ? "#94a3b8" : "#64748b"
    }

    // Dynamic Wallpaper Accent Tint
    Rectangle {
        visible: root.widgetTheme === "dynamic"
        anchors.fill: parent
        radius: 20
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Math.min(1, theme.blue.r * 0.55 + 0.10), Math.min(1, theme.blue.g * 0.55 + 0.10), Math.min(1, theme.blue.b * 0.55 + 0.10), 0.56) }
            GradientStop { position: 1.0; color: Qt.rgba(Math.min(1, theme.blueDeep.r * 0.70 + 0.05), Math.min(1, theme.blueDeep.g * 0.70 + 0.05), Math.min(1, theme.blueDeep.b * 0.70 + 0.05), 0.68) }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 11
        spacing: 7

        // =====================================================================
        // DISPLAY AREA (Drag Handle + Click to Cycle Style + Clear Button)
        // =====================================================================
        Rectangle {
            id: displayBox
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(54, Math.round(root.height * 0.29))
            radius: root.calcStyle === 1 ? 10 : 12
            color: root.calcStyle === 1 ? "#8ea2ad" : Qt.rgba(0, 0, 0, 0.16)
            border.width: 1
            border.color: root.calcStyle === 1 ? Qt.rgba(0, 0, 0, 0.35) : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.25)

            MouseArea {
                id: displayDragMa
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                acceptedButtons: Qt.LeftButton

                property real startScreenX: 0
                property real startScreenY: 0
                property bool isDragging: false

                onPressed: (mouse) => {
                    if (mouse.button !== Qt.LeftButton) return;
                    let canvasPt = mapToItem(root.wrapper ? root.wrapper.parent : root.parent, mouse.x, mouse.y);
                    startScreenX = canvasPt.x;
                    startScreenY = canvasPt.y;
                    isDragging = false;
                }
                onPositionChanged: (mouse) => {
                    if (!pressed || (mouse.buttons & Qt.LeftButton) === 0) {
                        if (isDragging) {
                            isDragging = false;
                            if (root.wrapper) root.wrapper.endDrag();
                        }
                        return;
                    }
                    let canvasPt = mapToItem(root.wrapper ? root.wrapper.parent : root.parent, mouse.x, mouse.y);
                    let dx = canvasPt.x - startScreenX;
                    let dy = canvasPt.y - startScreenY;
                    if (!isDragging && Math.hypot(dx, dy) > 4) {
                        isDragging = true;
                        if (root.wrapper) root.wrapper.startDrag(mouse.x, mouse.y);
                    }
                    if (isDragging && root.wrapper) root.wrapper.updateDrag(dx, dy);
                }
                onReleased: {
                    if (isDragging) {
                        isDragging = false;
                        if (root.wrapper) root.wrapper.endDrag();
                    }
                }
                onCanceled: {
                    if (isDragging) {
                        isDragging = false;
                        if (root.wrapper) root.wrapper.endDrag();
                    }
                }
            }

            // Clear button (top-right of display)
            Rectangle {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 6
                width: 16
                height: 16
                radius: 8
                z: 5
                color: root.calcStyle === 1 ? Qt.rgba(0, 0, 0, 0.16) : (root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.14))

                Text {
                    anchors.centerIn: parent
                    text: "C"
                    color: root.calcStyle === 1 ? "#1e293b" : (root.isLight ? "#0f172a" : "#ffffff")
                    font.family: theme.fontFamily
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.pressKey("C")
                }
            }

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.bottomMargin: 6
                spacing: 0

                Text {
                    width: parent.width - 18
                    text: root.expression === "" ? " " : root.expression
                    color: root.calcStyle === 1 ? "#334155" : (root.isLight ? "#475569" : theme.textDim)
                    font.family: root.calcStyle === 1 ? "JetBrainsMono Nerd Font" : theme.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideLeft
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: root.displayValue
                    color: root.calcStyle === 1 ? "#0f172a" : (root.isLight ? "#0f172a" : "#ffffff")
                    font.family: root.calcStyle === 1 ? "JetBrainsMono Nerd Font" : theme.fontFamily
                    font.pixelSize: Math.max(22, Math.min(30, Math.round(root.height * 0.13)))
                    font.weight: root.calcStyle === 1 ? Font.Bold : Font.Light
                    elide: Text.ElideLeft
                }
            }
        }

        // =====================================================================
        // KEYPAD GRID (4x5: Operators + Numbers)
        // =====================================================================
        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 4
            rowSpacing: root.calcStyle === 1 ? 5 : 4
            columnSpacing: root.calcStyle === 1 ? 5 : 4

            Repeater {
                model: [
                    { "t": "+", "op": true }, { "t": "-", "op": true }, { "t": "×", "op": true }, { "t": "÷", "op": true },
                    { "t": "7", "op": false }, { "t": "8", "op": false }, { "t": "9", "op": false }, { "t": "(", "op": false },
                    { "t": "4", "op": false }, { "t": "5", "op": false }, { "t": "6", "op": false }, { "t": ")", "op": false },
                    { "t": "1", "op": false }, { "t": "2", "op": false }, { "t": "3", "op": false }, { "t": "%", "op": false },
                    { "t": ".", "op": false }, { "t": "0", "op": false }, { "t": "=", "eq": true },  { "t": "⌫", "op": false }
                ]

                delegate: Rectangle {
                    id: btn
                    required property var modelData
                    readonly property bool isOp: !!modelData.op
                    readonly property bool isEq: !!modelData.eq

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: root.calcStyle === 1 ? Math.min(width, height) / 2 : 8

                    color: {
                        if (root.calcStyle === 1) {
                            if (btnMa.pressed) return "#cbd5e1";
                            if (root.isLight) {
                                if (isEq) return "#93c5fd";
                                if (isOp) return "#cbd5e1";
                                return "#f8fafc";
                            }
                            if (isEq) return "#1e293b";
                            if (isOp) return "#334155";
                            return "#f1f5f9";
                        } else {
                            if (btnMa.pressed) return Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.45);
                            if (isEq) return Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.55);
                            if (isOp) return Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.28);
                            if (root.isLight) return btnMa.containsMouse ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(0, 0, 0, 0.06);
                            return btnMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08);
                        }
                    }

                    border.width: root.calcStyle === 1 ? 1 : 0
                    border.color: root.calcStyle === 1 ? Qt.rgba(0, 0, 0, 0.45) : "transparent"

                    // Aqua Top Gloss Cap on Retro Buttons
                    Rectangle {
                        visible: root.calcStyle === 1
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: 1.5
                        anchors.leftMargin: 4
                        anchors.rightMargin: 4
                        height: parent.height * 0.42
                        radius: height / 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, (btn.isOp || btn.isEq) ? 0.38 : 0.88) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.06) }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: btn.modelData.t
                        color: {
                            if (root.calcStyle === 1) {
                                if (root.isLight) return "#0f172a";
                                return (btn.isOp || btn.isEq) ? "#f8fafc" : "#0f172a";
                            }
                            if (root.isLight && !btn.isOp && !btn.isEq) return "#0f172a";
                            return "#ffffff";
                        }
                        font.family: theme.fontFamily
                        font.pixelSize: 12
                        font.weight: (btn.isOp || btn.isEq) ? Font.Bold : Font.Medium
                    }

                    MouseArea {
                        id: btnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pressKey(btn.modelData.t)
                    }
                }
            }
        }
    }
}
