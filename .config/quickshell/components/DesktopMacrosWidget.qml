import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

// Calories left today over the three macros. A tap opens what today has, ready to correct;
// the chart icon opens the weeks, where a tap on a day opens that one.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 211
    retroTitle: view === "history" ? weekName : (view === "charts" ? "Calories" : dayName(formDate))

    readonly property var total: macros.status ? macros.status.total : ({ kcal: 0, protein: 0, carbs: 0, fat: 0 })
    readonly property var goal: macros.status ? macros.status.goal : null
    readonly property var days: macros.status ? macros.status.days : ({})
    readonly property string today: macros.status ? macros.status.today : isoDate(new Date())
    readonly property int remaining: goal ? goal.kcal - total.kcal : 0
    readonly property color accent: isLight ? "#d97a1f" : "#f0994a"
    property string view: "charts"    // or "log", "form", "history"
    property string formDate: today
    property bool fromHistory: false
    property int editIndex: -1
    property string pickedMeal: ""
    readonly property var entries: macros.status ? macros.status.entries : ({})

    property int weeksAgo: 0
    property int hoveredDay: -1
    readonly property var week: {
        const monday = dateOf(today);
        monday.setDate(monday.getDate() - (monday.getDay() + 6) % 7 - 7 * weeksAgo);
        return [0, 1, 2, 3, 4, 5, 6].map(i => isoDate(new Date(monday.getFullYear(), monday.getMonth(), monday.getDate() + i)));
    }
    readonly property var logged: week.filter(d => days[d])
    readonly property string weekName: weeksAgo === 0 ? "This Week" : (weeksAgo === 1 ? "Last Week" : shortDate(week[0]) + " – " + shortDate(week[6]))
    readonly property bool hasOlder: Object.keys(days).some(d => d < week[0])

    function number(v) { return Number(v).toLocaleString(Qt.locale("en_US"), "f", 0); }
    function isoDate(d) { return Qt.formatDate(d, "yyyy-MM-dd"); }
    function dateOf(iso) {
        const p = iso.split("-");
        return new Date(p[0], p[1] - 1, p[2]);
    }
    function shortDate(iso) { return Qt.locale("en_US").toString(dateOf(iso), "MMM d"); }
    function dayName(iso) { return iso === today ? "Today" : Qt.locale("en_US").toString(dateOf(iso), "dddd, MMM d"); }
    function average(key) { return logged.length > 0 ? Math.round(logged.reduce((sum, d) => sum + days[d][key], 0) / logged.length) : 0; }

    function shiftDay(iso, delta) {
        const d = dateOf(iso);
        d.setDate(d.getDate() + delta);
        return isoDate(d);
    }
    function suggestedMeal() {
        const hour = new Date().getHours();
        return hour < 11 ? "breakfast" : hour < 17 ? "lunch" : hour < 22 ? "dinner" : "snack";
    }
    // Each section keeps the index the entry has in the whole day, for edit and remove
    function sectionRows(section) {
        const list = entries[formDate] || [];
        const rows = [];
        for (let i = 0; i < list.length; i++)
            if ((list[i].meal || "other") === section)
                rows.push({ index: i, entry: list[i] });
        return rows;
    }
    function macroLine(entry) {
        const parts = [];
        if (entry.protein) parts.push("P " + entry.protein);
        if (entry.carbs) parts.push("C " + entry.carbs);
        if (entry.fat) parts.push("F " + entry.fat);
        return parts.join(" · ");
    }
    function openLog(date) {
        fromHistory = view === "history";
        formDate = date;
        view = "log";
    }
    function openAdd(date, meal) {
        protein.text = carbs.text = fat.text = kcal.text = "";
        editIndex = -1;
        pickedMeal = meal || suggestedMeal();
        formDate = date;
        view = "form";
        protein.input.forceActiveFocus();
    }
    function openEdit(date, index, entry) {
        const text = v => v ? String(v) : "";
        formDate = date;
        editIndex = index;
        pickedMeal = entry.meal || "";
        protein.text = text(entry.protein);
        carbs.text = text(entry.carbs);
        fat.text = text(entry.fat);
        kcal.text = entry.estimated ? "" : text(entry.kcal);
        view = "form";
        protein.input.forceActiveFocus();
    }
    function openHistory() {
        weeksAgo = 0;
        view = "history";
    }
    function closeForm() { view = fromHistory ? "history" : "charts"; }
    function submit() {
        const meal = pickedMeal ? [pickedMeal] : [];
        macros.run(editIndex >= 0 ? ["edit", formDate, editIndex, ...meal, kcal.value, protein.value, carbs.value, fat.value] : ["add", formDate, ...meal, kcal.value, protein.value, carbs.value, fat.value]);
        view = "log";
    }

    onViewChanged: if (overlay) overlay.requestsKeyboardFocus = view === "form"
    onIsLiveChanged: if (!isLive) view = "charts"
    onEditingChanged: view = "charts"
    Component.onDestruction: if (view === "form" && overlay) overlay.requestsKeyboardFocus = false

    GoalsData {
        id: macros
        script: "macros.py"
        isLive: root.isLive
    }

    WidgetDragArea {
        idleCursor: root.view === "charts" ? Qt.PointingHandCursor : Qt.ArrowCursor
        onTapped: if (!root.editing && root.view === "charts") root.openLog(root.today)
    }

    Item {
        id: charts
        anchors.fill: parent
        visible: macros.status !== null && root.view === "charts"

        GoalsGlyph {
            anchors.right: parent.right
            anchors.rightMargin: 16
            y: root.isRetro ? 10 : 14
            card: root
            text: "󰄨"
            onClicked: if (!root.editing) root.openHistory()
        }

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
                    strokeColor: arc.progress > 0 ? (root.isRetro ? "#cf852e" : root.accent) : "transparent"
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: arc.width / 2; centerY: arc.width / 2; radiusX: arc.r; radiusY: arc.r; startAngle: 145; sweepAngle: 250 * arc.progress }
                }
                // Gloss of the fill
                ShapePath {
                    strokeWidth: root.isRetro ? 3 : 0
                    strokeColor: root.isRetro && arc.progress > 0 ? "#f2c26e" : "transparent"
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
                            color: root.accent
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
                        tint: root.accent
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
        id: logView
        anchors.fill: parent
        anchors.margins: root.isRetro ? 14 : 22
        visible: root.view === "log"

        readonly property var dayTotal: root.days[root.formDate] || ({ kcal: 0, protein: 0, carbs: 0, fat: 0 })
        readonly property var dayEntries: root.entries[root.formDate] || []

        Text {
            id: logTitle
            visible: !root.isRetro
            text: root.dayName(root.formDate)
            color: root.ink
            font.family: root.fontFamily
            font.pixelSize: 15
            font.weight: Font.Bold
        }
        Row {
            anchors.right: parent.right
            spacing: 20

            GoalsGlyph { card: root; text: "󰅁"; onClicked: root.formDate = root.shiftDay(root.formDate, -1) }
            GoalsGlyph { card: root; text: "󰅂"; enabled: root.formDate < root.today; onClicked: root.formDate = root.shiftDay(root.formDate, 1) }
            GoalsGlyph { card: root; text: "󰅖"; onClicked: root.closeForm() }
        }
        Text {
            id: logSub
            anchors.top: logTitle.visible ? logTitle.bottom : logTitle.top
            anchors.topMargin: 2
            text: root.number(logView.dayTotal.kcal) + (root.goal ? " / " + root.number(root.goal.kcal) : "") + " kcal" + (root.macroLine(logView.dayTotal) ? " · " + root.macroLine(logView.dayTotal) + " g" : "")
            color: root.inkMuted
            font.family: root.fontFamily
            font.pixelSize: 12
            font.features: { "tnum": 1 }
        }

        Flickable {
            anchors.top: logSub.bottom
            anchors.topMargin: 8
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            clip: true
            contentHeight: logColumn.height

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: parent.contentY = Math.max(0, Math.min(parent.contentHeight - parent.height, parent.contentY - wheel.angleDelta.y / 2))
            }

            Column {
                id: logColumn
                width: logView.width
                spacing: 8

                Repeater {
                    model: ["breakfast", "lunch", "dinner", "snack", "other"]

                    delegate: Column {
                        id: section
                        required property string modelData
                        readonly property var rows: root.sectionRows(modelData)
                        readonly property int kcalSum: rows.reduce((sum, row) => sum + row.entry.kcal, 0)
                        visible: modelData !== "other" || rows.length > 0
                        width: logColumn.width
                        spacing: 0

                        // The meal always shows, even with nothing in it: the four slots are the layout
                        Item {
                            width: parent.width
                            height: 21

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: section.modelData.charAt(0).toUpperCase() + section.modelData.slice(1)
                                color: root.inkMuted
                                font.family: root.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                font.letterSpacing: 1
                            }
                            Text {
                                anchors.right: mealAdd.left
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: section.kcalSum > 0 ? root.number(section.kcalSum) + " kcal" : "—"
                                color: section.kcalSum > 0 ? root.ink : root.inkMuted
                                font.family: root.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                font.features: { "tnum": 1 }
                            }
                            Text {
                                id: mealAdd
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: "+"
                                color: mealAddArea.containsMouse ? root.ink : root.inkMuted
                                font.family: root.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.DemiBold

                                MouseArea {
                                    id: mealAddArea
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.openAdd(root.formDate, section.modelData === "other" ? "" : section.modelData)
                                }
                            }
                        }

                        Repeater {
                            model: section.rows

                            delegate: Item {
                                id: entryRow
                                required property var modelData
                                readonly property int idx: modelData.index
                                readonly property var entry: modelData.entry
                                x: 10
                                width: section.width - 10
                                height: 20

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.leftMargin: -10
                                    width: 2
                                    height: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    radius: 1
                                    color: root.accent
                                    opacity: 0.6
                                }
                                Text {
                                    id: entryKcal
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.number(entryRow.entry.kcal) + " kcal"
                                    color: root.ink
                                    font.family: root.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    font.features: { "tnum": 1 }
                                }
                                Text {
                                    anchors.left: entryKcal.right
                                    anchors.leftMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.macroLine(entryRow.entry)
                                    color: root.inkMuted
                                    font.family: root.fontFamily
                                    font.pixelSize: 11
                                    font.features: { "tnum": 1 }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.openEdit(root.formDate, entryRow.idx, entryRow.entry)
                                }
                                GoalsGlyph {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    card: root
                                    size: 13
                                    text: "󰆴"
                                    onClicked: macros.run(["remove", root.formDate, entryRow.idx])
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: root.isRetro ? 14 : 22
        visible: root.view === "form"

        Row {
            id: meals
            width: parent.width
            height: 26
            spacing: 8

            Repeater {
                model: [{ key: "breakfast", name: "Breakfast" }, { key: "lunch", name: "Lunch" }, { key: "dinner", name: "Dinner" }, { key: "snack", name: "Snack" }]

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool picked: root.pickedMeal === modelData.key
                    width: (parent.width - 3 * meals.spacing) / 4
                    height: meals.height
                    radius: height / 2
                    color: picked ? root.accent : root.track

                    Text {
                        anchors.centerIn: parent
                        text: modelData.name
                        color: picked ? "#08231d" : root.inkMuted
                        font.family: root.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pickedMeal = modelData.key
                    }
                }
            }
        }

        Row {
            id: fields
            anchors.top: meals.bottom
            anchors.topMargin: 10
            width: parent.width
            height: root.isRetro ? 60 : 66
            spacing: 12
            readonly property real cell: (width - 3 * spacing) / 4
            // What the grams add up to, used when the calories are left empty
            readonly property int estimate: 4 * (Number(protein.value)) + 4 * (Number(carbs.value)) + 9 * (Number(fat.value))

            GoalsNumberField { id: protein; card: root; label: "Protein"; width: fields.cell; height: fields.height; onAccepted: root.submit(); onClosed: root.view = "log" }
            GoalsNumberField { id: carbs; card: root; label: "Carbs"; width: fields.cell; height: fields.height; onAccepted: root.submit(); onClosed: root.view = "log" }
            GoalsNumberField { id: fat; card: root; label: "Fat"; width: fields.cell; height: fields.height; onAccepted: root.submit(); onClosed: root.view = "log" }
            GoalsNumberField { id: kcal; card: root; label: "Calories"; hint: fields.estimate; width: fields.cell; height: fields.height; onAccepted: root.submit(); onClosed: root.view = "log" }
        }

        RowLayout {
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: 12

            GoalsButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                card: root
                label: "Cancel"
                onClicked: root.view = "log"
            }
            GoalsButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                card: root
                label: "Save"
                tint: root.accent
                onClicked: root.submit()
            }
        }
    }

    Item {
        id: history
        anchors.fill: parent
        anchors.margins: root.isRetro ? 14 : 20
        anchors.topMargin: root.isRetro ? 9 : 16
        anchors.bottomMargin: root.isRetro ? 9 : 14
        visible: root.view === "history"

        // The day under the pointer, or the average of the week
        readonly property var day: root.hoveredDay >= 0 ? root.days[root.week[root.hoveredDay]] || null : null
        readonly property var shown: day || { kcal: root.average("kcal"), protein: root.average("protein"), carbs: root.average("carbs"), fat: root.average("fat") }

        Text {
            id: headline
            y: -4
            text: root.number(history.shown.kcal)
            color: root.ink
            font.family: root.fontFamily
            font.pixelSize: 28
            font.weight: Font.Bold
            font.features: { "tnum": 1 }
        }
        Text {
            anchors.left: headline.right
            anchors.leftMargin: 6
            anchors.baseline: headline.baseline
            text: history.day ? "kcal" : (root.isRetro ? "kcal a day" : "kcal a day, " + root.weekName.toLowerCase().replace(/^[a-z]{3} \d.*/, root.weekName))
            color: root.inkMuted
            font.family: root.fontFamily
            font.pixelSize: 13
        }
        Text {
            anchors.top: headline.bottom
            text: "Protein " + history.shown.protein + "    Carbs " + history.shown.carbs + "    Fat " + history.shown.fat
            color: root.inkMuted
            font.family: root.fontFamily
            font.pixelSize: 12
            font.features: { "tnum": 1 }
        }

        Row {
            anchors.right: parent.right
            spacing: 20

            GoalsGlyph { card: root; text: "󰅁"; enabled: root.hasOlder; onClicked: root.weeksAgo++ }
            GoalsGlyph { card: root; text: "󰅂"; enabled: root.weeksAgo > 0; onClicked: root.weeksAgo-- }
            GoalsGlyph { card: root; text: "󰅖"; onClicked: root.view = "charts" }
        }

        Item {
            id: chart
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: headline.bottom
            anchors.topMargin: 28
            anchors.bottom: parent.bottom

            readonly property real plot: height - 20
            readonly property real peak: Math.max(1, root.goal ? root.goal.kcal * 1.1 : 0, ...root.logged.map(d => root.days[d].kcal))

            Row {
                anchors.fill: parent

                Repeater {
                    model: root.week

                    delegate: Item {
                        id: column
                        required property string modelData
                        required property int index
                        readonly property var day: root.days[modelData] || null
                        readonly property bool isToday: modelData === root.today
                        readonly property bool open: modelData <= root.today
                        width: chart.width / 7
                        height: chart.height

                        Rectangle {
                            id: bar
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: chart.plot - height
                            width: 26
                            height: column.day ? Math.max(6, chart.plot * column.day.kcal / chart.peak) : 4
                            radius: root.isRetro ? 4 : Math.min(8, height / 2)
                            color: column.day ? root.accent : root.track
                            opacity: !column.day || column.isToday || root.hoveredDay === column.index ? 1 : 0.6
                            Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 120 } }

                            // Glossy bar, lit from the left
                            Rectangle {
                                visible: root.isRetro && column.day !== null
                                anchors.fill: parent
                                radius: parent.radius
                                border.width: 1
                                border.color: "#6b4710"
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#f2c26e" }
                                    GradientStop { position: 0.49; color: "#e09a3e" }
                                    GradientStop { position: 0.50; color: "#cf852e" }
                                    GradientStop { position: 1.0; color: "#a8661d" }
                                }
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            text: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][column.index]
                            color: column.isToday || root.hoveredDay === column.index ? root.ink : root.inkMuted
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            font.weight: column.isToday ? Font.Bold : Font.Medium
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: column.open
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.hoveredDay = column.index
                            onExited: if (root.hoveredDay === column.index) root.hoveredDay = -1
                            onClicked: root.openLog(column.modelData)
                        }
                    }
                }
            }

            // Target
            Row {
                visible: root.goal !== null
                y: root.goal ? chart.plot * (1 - root.goal.kcal / chart.peak) : 0
                spacing: 4

                Repeater {
                    model: Math.max(0, Math.floor(chart.width / 8))
                    delegate: Rectangle { width: 4; height: 1; color: root.inkMuted; opacity: 0.55 }
                }
            }
        }
    }
}
