import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

// Calories left today over the three macros. A tap opens the form that adds to the day.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 211
    retroTitle: adding ? "Add" : "Calories"

    readonly property var total: macros.status ? macros.status.total : ({ kcal: 0, protein: 0, carbs: 0, fat: 0 })
    readonly property var goal: macros.status ? macros.status.goal : null
    readonly property int remaining: goal ? goal.kcal - total.kcal : 0
    readonly property color teal: isLight ? "#0f766e" : "#5ed3b8"
    readonly property color blue: isLight ? "#2563ab" : "#5ab8f5"
    property bool adding: false

    function number(v) { return Number(v).toLocaleString(Qt.locale("en_US"), "f", 0); }
    function open() {
        for (const f of [protein, carbs, fat, kcal]) f.text = "";
        adding = true;
        protein.input.forceActiveFocus();
    }
    function submit() {
        const figures = [kcal, protein, carbs, fat].map(f => /\d/.test(f.text) ? f.text : "");
        if (figures.some(f => f !== "")) macros.run(["add", ...figures]);
        adding = false;
    }

    onAddingChanged: if (overlay) overlay.requestsKeyboardFocus = adding
    onIsLiveChanged: if (!isLive) adding = false
    onEditingChanged: adding = false
    Component.onDestruction: if (adding && overlay) overlay.requestsKeyboardFocus = false

    GoalsData {
        id: macros
        script: "macros.py"
        isLive: root.isLive
    }

    WidgetDragArea {
        idleCursor: root.adding ? Qt.ArrowCursor : Qt.PointingHandCursor
        onTapped: if (!root.editing && !root.adding) root.open()
    }

    Item {
        id: charts
        anchors.fill: parent
        visible: macros.status !== null && !root.adding

        Item {
            id: arc
            readonly property real r: root.isRetro ? 54 : 62
            readonly property real progress: root.goal ? Math.min(1, root.total.kcal / root.goal.kcal) : 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.isRetro ? 10 : 16
            width: 2 * r + 12
            height: width

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                // Rim of the recessed groove
                ShapePath {
                    strokeWidth: root.isRetro ? 13 : 0
                    strokeColor: root.isRetro ? (root.isLight ? "#8595a8" : "#04070d") : "transparent"
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: arc.width / 2; centerY: arc.width / 2; radiusX: arc.r; radiusY: arc.r; startAngle: 145; sweepAngle: 250 }
                }
                ShapePath {
                    strokeWidth: root.isRetro ? 11 : 10
                    strokeColor: root.isRetro ? (root.isLight ? "#c9d3df" : "#121b29") : root.track
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: arc.width / 2; centerY: arc.width / 2; radiusX: arc.r; radiusY: arc.r; startAngle: 145; sweepAngle: 250 }
                }
                ShapePath {
                    strokeWidth: root.isRetro ? 9 : 10
                    strokeColor: arc.progress > 0 ? (root.isRetro ? "#4fa045" : root.teal) : "transparent"
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: arc.width / 2; centerY: arc.width / 2; radiusX: arc.r; radiusY: arc.r; startAngle: 145; sweepAngle: 250 * arc.progress }
                }
                // Gloss of the fill
                ShapePath {
                    strokeWidth: root.isRetro ? 3 : 0
                    strokeColor: root.isRetro && arc.progress > 0 ? "#a3dc99" : "transparent"
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: arc.width / 2; centerY: arc.width / 2; radiusX: arc.r + 1.5; radiusY: arc.r + 1.5; startAngle: 145; sweepAngle: 250 * arc.progress }
                }
            }
        }

        // Calories eaten, left and target; only the first one until there is a target
        Repeater {
            model: root.goal ? [
                { value: root.total.kcal, label: "Kcal", at: 0.17, size: 22 },
                { value: Math.abs(root.remaining), label: root.remaining < 0 ? "Over" : "Remaining", at: 0.5, size: 30 },
                { value: root.goal.kcal, label: "Goal", at: 0.83, size: 22 }
            ] : [{ value: root.total.kcal, label: "Kcal", at: 0.5, size: 30 }]

            delegate: Column {
                id: figure
                required property var modelData
                x: charts.width * modelData.at - width / 2
                y: arc.y + arc.height / 2 - height / 2

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.number(figure.modelData.value)
                    color: root.ink
                    font.family: root.fontFamily
                    font.pixelSize: figure.modelData.size
                    font.weight: Font.Bold
                    font.features: { "tnum": 1 }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: figure.modelData.label
                    color: root.inkMuted
                    font.family: root.fontFamily
                    font.pixelSize: 13
                }
            }
        }

        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 22
            anchors.rightMargin: 22
            anchors.bottomMargin: root.isRetro ? 10 : 16
            spacing: 24

            Repeater {
                model: [{ key: "carbs", name: "Carbs" }, { key: "protein", name: "Protein" }, { key: "fat", name: "Fat" }]

                delegate: Item {
                    id: macro
                    required property var modelData
                    readonly property int eaten: root.total[modelData.key]
                    readonly property int target: root.goal ? root.goal[modelData.key] : 0
                    readonly property real progress: target > 0 ? Math.min(1, eaten / target) : 0

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 51

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: macro.modelData.name
                        color: root.inkMuted
                        font.family: root.fontFamily
                        font.pixelSize: 13
                    }
                    Rectangle {
                        visible: !root.isRetro
                        y: 21
                        width: parent.width
                        height: 7
                        radius: 3.5
                        color: root.track

                        Rectangle {
                            visible: macro.progress > 0
                            width: Math.max(height, parent.width * macro.progress)
                            height: parent.height
                            radius: 3.5
                            color: root.blue
                            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        }
                    }
                    RetroProgressBar {
                        visible: root.isRetro
                        y: 18
                        width: parent.width
                        height: 13
                        isRetro: true
                        isLight: root.isLight
                        value: macro.progress * 100
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        text: macro.eaten + (macro.target > 0 ? " / " + macro.target : "") + " g"
                        color: root.ink
                        font.family: root.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.features: { "tnum": 1 }
                    }
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: root.isRetro ? 14 : 22
        visible: root.adding

        Row {
            id: fields
            width: parent.width
            height: root.isRetro ? 78 : 88
            spacing: 12
            readonly property real cell: (width - 3 * spacing) / 4
            // What the grams add up to, used when the calories are left empty
            readonly property int estimate: 4 * (Number(protein.text) || 0) + 4 * (Number(carbs.text) || 0) + 9 * (Number(fat.text) || 0)

            GoalsNumberField { id: protein; card: root; label: "Protein"; width: fields.cell; height: fields.height; onAccepted: root.submit(); onClosed: root.adding = false }
            GoalsNumberField { id: carbs; card: root; label: "Carbs"; width: fields.cell; height: fields.height; onAccepted: root.submit(); onClosed: root.adding = false }
            GoalsNumberField { id: fat; card: root; label: "Fat"; width: fields.cell; height: fields.height; onAccepted: root.submit(); onClosed: root.adding = false }
            GoalsNumberField { id: kcal; card: root; label: "Calories"; hint: fields.estimate; width: fields.cell; height: fields.height; onAccepted: root.submit(); onClosed: root.adding = false }
        }

        Row {
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: 12

            Repeater {
                model: ["Cancel", "Add"]

                delegate: RetroMetalButton {
                    id: button
                    required property string modelData
                    readonly property bool primary: modelData === "Add"
                    width: (parent.width - 12) / 2
                    height: 40
                    isRetro: root.isRetro
                    isLight: root.isLight && !primary
                    hovered: buttonArea.containsMouse
                    pressed: buttonArea.pressed
                    flatRadius: 10
                    flatBorder: Qt.rgba(1, 1, 1, primary ? 0 : 0.11)
                    flatColor: primary ? (hovered ? Qt.lighter(root.teal, 1.12) : root.teal) : (hovered ? root.wellHover : root.well)

                    Text {
                        anchors.centerIn: parent
                        text: button.modelData
                        color: root.isRetro ? (root.isLight && !button.primary ? "#1e293b" : "#ffffff") : (button.primary ? "#08231d" : root.ink)
                        font.family: root.fontFamily
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        id: buttonArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: button.primary ? root.submit() : root.adding = false
                    }
                }
            }
        }
    }
}
