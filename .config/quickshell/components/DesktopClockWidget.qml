import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"

Rectangle {
    id: root
    Theme { id: theme; isLight: root.isLight }

    implicitWidth: 165
    implicitHeight: 165
    width: implicitWidth
    height: implicitHeight

    radius: 20
    // Glass (Obsidian) | Retro (Mac OS X Tiger Dashboard Clock)
    color: widgetTheme === "retro"
        ? (isLight ? "#f1f5f9" : "#1a2636")
        : (isLight ? Qt.rgba(0.95, 0.97, 1.0, 0.56) : theme.widgetGlass)
    border.color: widgetTheme === "retro"
        ? (isLight ? "#94a3b8" : "#64748b")
        : (isLight ? Qt.rgba(1, 1, 1, 0.72) : theme.borderSubtle)
    border.width: widgetTheme === "retro" ? 1.5 : 1
    clip: true

    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    readonly property bool isLight: widgetColorMode === "light"

    // Retro Mac OS X Dashboard Dark Brushed Housing + 4 Corner Rivets
    Item {
        visible: root.widgetTheme === "retro"
        anchors.fill: parent
        z: 0

        Rectangle {
            anchors.fill: parent
            radius: 20
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.isLight ? "#dce3ec" : "#273446" }
                GradientStop { position: 0.5; color: root.isLight ? "#cfd8e4" : "#182231" }
                GradientStop { position: 1.0; color: root.isLight ? "#bec9d8" : "#0e151f" }
            }

            // Glossy curved iOS 6 top reflection
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 2
                height: 36
                radius: 18
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.isLight ? Qt.rgba(1, 1, 1, 0.44) : Qt.rgba(1, 1, 1, 0.22) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
                }
            }
        }

        Repeater {
            model: [
                { "ax": 11, "ay": 11 },
                { "ax": -1, "ay": 11 },
                { "ax": 11, "ay": -1 },
                { "ax": -1, "ay": -1 }
            ]
            delegate: Rectangle {
                required property var modelData
                width: 6
                height: 6
                radius: 3
                x: modelData.ax > 0 ? modelData.ax : (parent.width - 17)
                y: modelData.ay > 0 ? modelData.ay : (parent.height - 17)
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.isLight ? "#f1f5f9" : "#94a3b8" }
                    GradientStop { position: 1.0; color: root.isLight ? "#cbd5e1" : "#334155" }
                }
                border.width: 0.6
                border.color: root.isLight ? "#94a3b8" : "#0f172a"

                Rectangle {
                    anchors.centerIn: parent
                    width: 4
                    height: 0.8
                    rotation: 35
                    color: root.isLight ? "#64748b" : "#0f172a"
                }
            }
        }
    }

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
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    // 0 = Classic Light, 1 = Minimal City, 2 = Digital Ticks, 3 = World Clock, 4 = Flip, 5 = Typographic,
    // 6 = Midnight (iOS smoked-glass analog)
    property int clockStyle: 0
    readonly property var styleNames: ["Classic", "Minimal", "Digital", "World", "Flip", "Typographic", "Midnight"]
    readonly property string styleCachePath: Quickshell.env("HOME") + "/.cache/quickshell-clock-style"

    Process {
        id: loadStyleProc
        command: ["cat", root.styleCachePath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let v = parseInt(text.trim(), 10);
                if (!isNaN(v) && v >= 0 && v <= 6) root.clockStyle = v;
            }
        }
    }

    function cycleStyle() {
        root.clockStyle = (root.clockStyle + 1) % 7;
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + root.clockStyle + "' > '" + root.styleCachePath + "'"]);
        styleBadgeTimer.restart();
        styleBadge.opacity = 1.0;
    }

    SystemClock {
        id: sysClock
        precision: root.isLive ? SystemClock.Seconds : SystemClock.Hours
    }

    property date now: sysClock.date
    property int hours24: now.getHours()
    property int hours: hours24 % 12
    property int minutes: now.getMinutes()
    property int seconds: now.getSeconds()

    property real secondAngle: seconds * 6
    property real minuteAngle: minutes * 6 + seconds * 0.1
    property real hourAngle: (hours * 30) + (minutes * 0.5)

    readonly property real dialSize: Math.max(100, Math.min(width, height) - 24)

    // Drag & Click-to-Cycle-Style MouseArea
    MouseArea {
        id: bgMouseArea
        anchors.fill: parent
        z: 10
        hoverEnabled: true
        cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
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
            if (!bgMouseArea.pressed || (mouse.buttons & Qt.LeftButton) === 0) {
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

        onClicked: (mouse) => {
            if (mouse.button !== Qt.LeftButton || isDragging) return;
            root.cycleStyle();
        }
    }

    // =========================================================================
    // STYLE 0: Classic Ceramic Analog Dial (iOS watch-face finish)
    // =========================================================================
    Rectangle {
        id: classicDial
        visible: root.clockStyle === 0
        anchors.centerIn: parent
        width: root.widgetTheme === "retro" ? root.dialSize * 0.88 : root.dialSize
        height: width
        radius: width / 2
        color: root.widgetTheme === "retro" ? "#f5efe0" : "transparent"
        border.color: root.widgetTheme === "retro" ? "#94a3b8" : Qt.rgba(0, 0, 0, 0.10)
        border.width: root.widgetTheme === "retro" ? 5 : 1

        // Ceramic face: soft radial depth (bright core, denser rim)
        gradient: root.widgetTheme === "retro" ? null : ceramicFace
        Gradient {
            id: ceramicFace
            GradientStop { position: 0.0; color: "#ffffff" }
            GradientStop { position: 0.55; color: "#f5f6fa" }
            GradientStop { position: 1.0; color: "#e7eaf1" }
        }

        // Inner bezel rail
        Rectangle {
            anchors.fill: parent
            anchors.margins: Math.max(3, classicDial.width * 0.028)
            radius: width / 2
            color: "transparent"
            border.color: root.widgetTheme === "retro" ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(0, 0, 0, 0.07)
            border.width: 1
        }

        // Crown sheen (glass light falling on the ceramic)
        Rectangle {
            visible: root.widgetTheme !== "retro"
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 2
            height: parent.height * 0.46
            radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.95) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }

        // Subtle Retro Dial Label ("PM" / "AM")
        Text {
            visible: root.widgetTheme === "retro"
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.27
            text: root.hours24 >= 12 ? "PM" : "AM"
            color: "#64748b"
            font.family: theme.fontFamily
            font.pixelSize: Math.max(8, Math.round(classicDial.width * 0.075))
            font.weight: Font.Bold
            font.letterSpacing: 1.0
        }

        // Minute track: 60 fine ticks, bold every 5
        Repeater {
            model: 60
            delegate: Item {
                required property int index
                anchors.centerIn: classicDial
                width: classicDial.width
                height: classicDial.height
                rotation: index * 6

                Rectangle {
                    readonly property bool major: (index % 5) === 0
                    width: major ? Math.max(1.5, classicDial.width * 0.014) : 1
                    height: major ? Math.max(6, classicDial.height * 0.052) : Math.max(3, classicDial.height * 0.024)
                    color: major ? "#2c2c2e" : Qt.rgba(0, 0, 0, 0.22)
                    radius: width / 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Math.max(4, classicDial.width * 0.03)
                }
            }
        }

        // Numerals inside the tick ring
        Repeater {
            model: 12
            delegate: Item {
                required property int index
                anchors.centerIn: classicDial
                width: classicDial.width
                height: classicDial.height
                rotation: index * 30

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Math.max(8, classicDial.width * 0.085)
                    rotation: -parent.rotation
                    text: (index === 0 ? 12 : index).toString()
                    color: "#1c1c1e"
                    font.family: theme.fontFamily
                    font.pixelSize: Math.max(9, Math.round(classicDial.width * 0.092))
                    font.weight: Font.Bold
                }
            }
        }

        // Hour hand — broad, tapered feel via stacked segments
        Item {
            anchors.fill: parent
            rotation: root.hourAngle
            Behavior on rotation { RotationAnimation { duration: 200; direction: RotationAnimation.Shortest } }

            Rectangle {
                width: Math.max(4, classicDial.width * 0.032)
                height: classicDial.height * 0.24
                radius: width / 2
                color: "#1c1c1e"
                anchors.horizontalCenter: parent.horizontalCenter
                y: classicDial.height / 2 - height + Math.max(3, classicDial.height * 0.028)
            }
            Rectangle {
                width: Math.max(4, classicDial.width * 0.032)
                height: Math.max(4, classicDial.height * 0.045)
                radius: width / 2
                color: "#1c1c1e"
                anchors.horizontalCenter: parent.horizontalCenter
                y: classicDial.height / 2 - height / 2 + 2
            }
        }

        // Minute hand — slimmer, longer
        Item {
            anchors.fill: parent
            rotation: root.minuteAngle
            Behavior on rotation { RotationAnimation { duration: 150; direction: RotationAnimation.Shortest } }

            Rectangle {
                width: Math.max(2.5, classicDial.width * 0.022)
                height: classicDial.height * 0.35
                radius: width / 2
                color: "#1c1c1e"
                anchors.horizontalCenter: parent.horizontalCenter
                y: classicDial.height / 2 - height + Math.max(3, classicDial.height * 0.028)
            }
            Rectangle {
                width: Math.max(2.5, classicDial.width * 0.022)
                height: Math.max(4, classicDial.height * 0.05)
                radius: width / 2
                color: "#1c1c1e"
                anchors.horizontalCenter: parent.horizontalCenter
                y: classicDial.height / 2 - height / 2 + 2
            }
        }

        // Second hand — iOS orange needle with counterweight tail
        Item {
            anchors.fill: parent
            rotation: root.secondAngle
            Behavior on rotation { RotationAnimation { duration: 150; direction: RotationAnimation.Shortest } }

            Rectangle {
                width: 1.2
                height: classicDial.height * 0.42
                radius: 0.6
                color: "#ff9500"
                anchors.horizontalCenter: parent.horizontalCenter
                y: classicDial.height / 2 - height + Math.max(2, classicDial.height * 0.02)
            }
            Rectangle {
                width: 1.6
                height: classicDial.height * 0.14
                radius: 0.8
                color: "#ff9500"
                anchors.horizontalCenter: parent.horizontalCenter
                y: classicDial.height / 2
            }
        }

        // Center cap: orange ring over graphite hub
        Rectangle {
            width: Math.max(8, classicDial.width * 0.055)
            height: width
            radius: width / 2
            color: "#ff9500"
            anchors.centerIn: parent
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.62
                height: width
                radius: width / 2
                color: "#1c1c1e"
            }
        }
    }

    // =========================================================================
    // STYLE 1: Minimal Radial Bars (Apple City Dial)
    // =========================================================================
    Rectangle {
        id: minimalDial
        visible: root.clockStyle === 1
        anchors.centerIn: parent
        width: root.widgetTheme === "retro" ? root.dialSize * 0.88 : root.dialSize
        height: width
        radius: width / 2
        color: root.widgetTheme === "retro" ? "#f5efe0" : "#f8f9fc"
        border.color: root.widgetTheme === "retro" ? "#94a3b8" : "#e2e8f0"
        border.width: root.widgetTheme === "retro" ? 5 : 1

        Repeater {
            model: 12
            delegate: Item {
                required property int index
                anchors.centerIn: minimalDial
                width: minimalDial.width
                height: minimalDial.height
                rotation: index * 30

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Math.max(6, minimalDial.width * 0.05)
                    width: Math.max(2, minimalDial.width * 0.022)
                    height: Math.max(8, minimalDial.height * 0.085)
                    radius: width / 2
                    color: "#94a3b8"
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: minimalDial.height * 0.25
            text: "LOCAL"
            color: "#94a3b8"
            font.family: theme.fontFamily
            font.pixelSize: Math.max(8, Math.round(minimalDial.width * 0.075))
            font.weight: Font.Bold
            font.letterSpacing: 0.8
        }

        Rectangle {
            width: Math.max(3.5, minimalDial.width * 0.028)
            height: minimalDial.height * 0.25
            radius: 2
            color: "#1c1c1e"
            x: minimalDial.width / 2 - width / 2
            y: minimalDial.height / 2 - height + 4
            transformOrigin: Item.Bottom
            rotation: root.hourAngle
            Behavior on rotation { RotationAnimation { duration: 200; direction: RotationAnimation.Shortest } }
        }

        Rectangle {
            width: Math.max(2.5, minimalDial.width * 0.02)
            height: minimalDial.height * 0.36
            radius: 1.5
            color: "#1c1c1e"
            x: minimalDial.width / 2 - width / 2
            y: minimalDial.height / 2 - height + 4
            transformOrigin: Item.Bottom
            rotation: root.minuteAngle
            Behavior on rotation { RotationAnimation { duration: 150; direction: RotationAnimation.Shortest } }
        }

        Item {
            anchors.fill: parent
            rotation: root.secondAngle
            Behavior on rotation { RotationAnimation { duration: 150; direction: RotationAnimation.Shortest } }

            Rectangle {
                width: 1.5
                height: minimalDial.height * 0.42
                radius: 0.75
                color: "#ff9500"
                anchors.horizontalCenter: parent.horizontalCenter
                y: minimalDial.height / 2 - height + 10
            }
            Rectangle {
                width: 6
                height: 6
                radius: 3
                color: "#ff9500"
                anchors.centerIn: parent
                border.color: "#ffffff"
                border.width: 1
            }
        }
    }

    // =========================================================================
    // STYLE 2: Digital with Perimeter Seconds Tick Ring
    // =========================================================================
    Item {
        id: digitalView
        visible: root.clockStyle === 2
        anchors.fill: parent

        Canvas {
            id: tickRingCanvas
            anchors.fill: parent
            antialiasing: true
            property int sec: root.seconds
            property bool isRetro: root.widgetTheme === "retro"
            onSecChanged: requestPaint()
            onIsRetroChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let w = width;
                let h = height;
                let cx = w / 2;
                let cy = h / 2;
                let pad = 12;
                let rx = w / 2 - pad;
                let ry = h / 2 - pad;
                let corner = Math.min(rx, ry) * 0.35;

                // Superellipse-like rounded rect perimeter helper
                for (let i = 0; i < 60; i++) {
                    let angle = (i / 60.0) * Math.PI * 2 - Math.PI / 2;
                    let cosA = Math.cos(angle);
                    let sinA = Math.sin(angle);
                    // Squircle mapping for smooth rounded-rectangle perimeter
                    let scale = 1.0 / Math.pow(Math.pow(Math.abs(cosA), 4) + Math.pow(Math.abs(sinA), 4), 0.25);
                    let px = cx + cosA * scale * (rx - 4);
                    let py = cy + sinA * scale * (ry - 4);

                    // Outward normal approximation
                    let nx = cosA;
                    let ny = sinA;
                    let len = (i % 5 === 0) ? 7.5 : 5.5;

                    ctx.beginPath();
                    ctx.moveTo(px - nx * (len * 0.5), py - ny * (len * 0.5));
                    ctx.lineTo(px + nx * (len * 0.5), py + ny * (len * 0.5));
                    ctx.lineWidth = (i % 5 === 0) ? 2.2 : 1.5;
                    ctx.lineCap = "round";
                    if (i <= sec) {
                        ctx.strokeStyle = isRetro ? "#86efac" : "rgba(255, 255, 255, 0.92)";
                    } else {
                        ctx.strokeStyle = isRetro ? "rgba(134, 239, 172, 0.22)" : "rgba(255, 255, 255, 0.18)";
                    }
                    ctx.stroke();
                }
            }
        }

        Column {
            anchors.centerIn: parent
            spacing: 2

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: {
                    let h = root.hours24 % 12;
                    if (h === 0) h = 12;
                    let m = root.minutes < 10 ? ("0" + root.minutes) : ("" + root.minutes);
                    return h + ":" + m;
                }
                color: root.widgetTheme === "retro" ? "#bbf7d0" : theme.text
                font.family: theme.fontFamily
                font.pixelSize: Math.max(30, Math.round(Math.min(root.width, root.height) * 0.28))
                font.weight: Font.Black
                font.letterSpacing: -1
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: (root.hours24 >= 12 ? "PM" : "AM") + " · " + (root.seconds < 10 ? "0" + root.seconds : root.seconds)
                color: root.widgetTheme === "retro" ? "#94a3b8" : theme.textDim
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(9, Math.round(Math.min(root.width, root.height) * 0.065))
                font.weight: Font.Bold
            }
        }
    }

    // =========================================================================
    // STYLE 3: World Clock (4 Cities - adapts 2x2 or 4x1)
    // =========================================================================
    Item {
        id: worldView
        visible: root.clockStyle === 3
        anchors.fill: parent
        anchors.margins: 12

        readonly property bool isWide: root.width > root.height * 1.4
        readonly property var cities: [
            { "code": "LOC", "name": "Local",    "offsetMin": -root.now.getTimezoneOffset(), "dark": false },
            { "code": "NYC", "name": "New York", "offsetMin": -5 * 60, "dark": false },
            { "code": "LON", "name": "London",   "offsetMin": 0,       "dark": true  },
            { "code": "TYO", "name": "Tokyo",    "offsetMin": 9 * 60,  "dark": true  }
        ]

        GridLayout {
            anchors.fill: parent
            columns: worldView.isWide ? 4 : 2
            rows: worldView.isWide ? 1 : 2
            columnSpacing: 8
            rowSpacing: 8

            Repeater {
                model: worldView.cities
                delegate: Item {
                    id: cityCell
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    readonly property date cityDate: new Date(root.now.getTime() + (modelData.offsetMin + root.now.getTimezoneOffset()) * 60000)
                    readonly property int cHour: cityDate.getHours() % 12
                    readonly property int cMin: cityDate.getMinutes()
                    readonly property int cSec: cityDate.getSeconds()
                    readonly property int diffHrs: Math.round((modelData.offsetMin + root.now.getTimezoneOffset()) / 60)

                    readonly property real cDialSize: Math.max(40, Math.min(width, worldView.isWide ? height - 28 : height) - 4)

                    Column {
                        anchors.centerIn: parent
                        spacing: 4

                        Rectangle {
                            id: miniDial
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: cityCell.cDialSize
                            height: cityCell.cDialSize
                            radius: width / 2
                            color: cityCell.modelData.dark ? "#1c1c1e" : "#f8f9fc"
                            border.color: cityCell.modelData.dark ? Qt.rgba(1, 1, 1, 0.16) : "#e2e8f0"
                            border.width: 1

                            Repeater {
                                model: 12
                                delegate: Item {
                                    required property int index
                                    anchors.centerIn: miniDial
                                    width: miniDial.width
                                    height: miniDial.height
                                    rotation: index * 30

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: 2.5
                                        width: 1.2
                                        height: (index % 3 === 0) ? 4 : 2.5
                                        color: cityCell.modelData.dark ? "#94a3b8" : "#64748b"
                                    }
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: miniDial.height * 0.24
                                text: cityCell.modelData.code
                                color: cityCell.modelData.dark ? "#94a3b8" : "#64748b"
                                font.family: theme.fontFamily
                                font.pixelSize: Math.max(6, Math.round(miniDial.width * 0.12))
                                font.weight: Font.Bold
                            }

                            Rectangle {
                                width: 2
                                height: miniDial.height * 0.25
                                radius: 1
                                color: cityCell.modelData.dark ? "#ffffff" : "#1c1c1e"
                                x: miniDial.width / 2 - width / 2
                                y: miniDial.height / 2 - height + 2
                                transformOrigin: Item.Bottom
                                rotation: (cityCell.cHour * 30) + (cityCell.cMin * 0.5)
                            }

                            Rectangle {
                                width: 1.5
                                height: miniDial.height * 0.36
                                radius: 0.75
                                color: cityCell.modelData.dark ? "#ffffff" : "#1c1c1e"
                                x: miniDial.width / 2 - width / 2
                                y: miniDial.height / 2 - height + 2
                                transformOrigin: Item.Bottom
                                rotation: cityCell.cMin * 6 + cityCell.cSec * 0.1
                            }

                            Item {
                                anchors.fill: parent
                                rotation: cityCell.cSec * 6
                                Rectangle {
                                    width: 1
                                    height: miniDial.height * 0.40
                                    color: "#ff9500"
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: miniDial.height / 2 - height + 5
                                }
                                Rectangle {
                                    width: 3.5
                                    height: 3.5
                                    radius: 1.75
                                    color: "#ff9500"
                                    anchors.centerIn: parent
                                }
                            }
                        }

                        Column {
                            visible: worldView.isWide
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 0

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: cityCell.modelData.name
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: (cityCell.diffHrs >= 0 ? "+" : "") + cityCell.diffHrs + "HRS"
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 8
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 4: Flip Clock (Split HH : MM Cards + Date Pill)
    // =========================================================================
    Item {
        id: flipClockView
        visible: root.clockStyle === 4
        anchors.fill: parent
        anchors.margins: 14

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 8

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6

                Repeater {
                    model: [
                        String(root.hours24).padStart(2, "0"),
                        String(root.minutes).padStart(2, "0")
                    ]
                    delegate: Item {
                        required property string modelData
                        width: Math.max(48, Math.round((flipClockView.width - 10) / 2))
                        height: Math.max(76, Math.round(flipClockView.height * 0.58))

                        // Real 3D Split-Flap Card in Retro
                        FlipClockCard {
                            visible: root.widgetTheme === "retro"
                            anchors.fill: parent
                            value: modelData
                            outlined: true
                            accent: root.isLight ? "#94a3b8" : "#475569"
                        }

                        // Flat Translucent Card in Glass
                        Rectangle {
                            visible: root.widgetTheme !== "retro"
                            anchors.fill: parent
                            radius: 12
                            color: root.isLight ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(0.08, 0.11, 0.17, 0.88)
                            border.width: 1
                            border.color: root.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.12)

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: root.isLight ? "#0f172a" : "#f8fafc"
                                font.family: theme.fontFamily
                                font.pixelSize: Math.max(40, Math.round(height * 0.72))
                                font.weight: Font.Black
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 1.5
                                color: root.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(0, 0, 0, 0.45)
                            }
                        }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(root.now, "ddd, MMM d")
                color: root.isLight ? "#475569" : theme.textSub
                font.family: theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
        }
    }

    // =========================================================================
    // STYLE 5: Typographic Stacked Clock (Bold HH / Accent MM + Seconds Bar)
    // =========================================================================
    Item {
        id: typoClockView
        visible: root.clockStyle === 5
        anchors.fill: parent
        anchors.margins: 14

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 2

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(root.now, "dddd").toUpperCase()
                color: root.isLight ? "#475569" : theme.textDim
                font.family: theme.fontFamily
                font.pixelSize: 9
                font.weight: Font.Bold
                font.letterSpacing: 1.4
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: String(root.hours24).padStart(2, "0")
                color: root.isLight ? "#0f172a" : "#ffffff"
                font.family: theme.fontFamily
                font.pixelSize: Math.max(34, Math.round(typoClockView.height * 0.30))
                font.weight: Font.Black
                lineHeight: 0.85
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: String(root.minutes).padStart(2, "0")
                color: root.isLight ? theme.blue : (theme.blueLight != "" ? theme.blueLight : theme.blue)
                font.family: theme.fontFamily
                font.pixelSize: Math.max(34, Math.round(typoClockView.height * 0.30))
                font.weight: Font.Black
                lineHeight: 0.85
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 16, 110)
                height: 3
                radius: 1.5
                color: root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.10)

                Rectangle {
                    height: parent.height
                    width: Math.max(3, Math.round(parent.width * (root.seconds / 59.0)))
                    radius: 1.5
                    color: root.isLight ? theme.blue : (theme.blueLight != "" ? theme.blueLight : theme.blue)
                }
            }
        }
    }

    // =========================================================================
    // STYLE 6: Midnight — iOS 26 smoked-glass analog (white on dark lens)
    // =========================================================================
    Rectangle {
        id: midnightDial
        visible: root.clockStyle === 6
        anchors.centerIn: parent
        width: root.dialSize
        height: width
        radius: width / 2
        color: root.isLight ? Qt.rgba(0.10, 0.12, 0.16, 0.55) : Qt.rgba(0.02, 0.03, 0.06, 0.42)
        border.color: Qt.rgba(1, 1, 1, 0.24)
        border.width: 1

        // Specular sheen — light pools top-left like the iOS glass lens
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.14) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.03) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }

        // Numerals + minute ticks (white on smoked glass)
        Repeater {
            model: 12
            delegate: Item {
                required property int index
                anchors.centerIn: midnightDial
                width: midnightDial.width
                height: midnightDial.height
                rotation: index * 30

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Math.max(5, midnightDial.width * 0.045)
                    rotation: -parent.rotation
                    text: (index === 0 ? 12 : index).toString()
                    color: "#f8fafc"
                    font.family: theme.fontFamily
                    font.pixelSize: Math.max(9, Math.round(midnightDial.width * 0.085))
                    font.weight: Font.DemiBold
                }

                Repeater {
                    model: 4
                    delegate: Rectangle {
                        required property int index
                        width: 1
                        height: 3
                        color: Qt.rgba(1, 1, 1, 0.40)
                        x: midnightDial.width / 2 - 0.5
                        y: 3
                        transformOrigin: Item.Bottom
                        rotation: (index + 1) * 6
                    }
                }
            }
        }

        // Hour hand — white
        Rectangle {
            width: Math.max(3.5, midnightDial.width * 0.028)
            height: midnightDial.height * 0.26
            radius: 2
            color: "#f8fafc"
            x: midnightDial.width / 2 - width / 2
            y: midnightDial.height / 2 - height + 5
            transformOrigin: Item.Bottom
            rotation: root.hourAngle
            Behavior on rotation { RotationAnimation { duration: 200; direction: RotationAnimation.Shortest } }
        }

        // Minute hand — white
        Rectangle {
            width: Math.max(2.5, midnightDial.width * 0.020)
            height: midnightDial.height * 0.36
            radius: 1.5
            color: "#f8fafc"
            x: midnightDial.width / 2 - width / 2
            y: midnightDial.height / 2 - height + 5
            transformOrigin: Item.Bottom
            rotation: root.minuteAngle
            Behavior on rotation { RotationAnimation { duration: 150; direction: RotationAnimation.Shortest } }
        }

        // Second hand — thin white with counterweight, iOS style
        Item {
            anchors.fill: parent
            rotation: root.secondAngle
            Behavior on rotation { RotationAnimation { duration: 150; direction: RotationAnimation.Shortest } }

            Rectangle {
                width: 1.2
                height: midnightDial.height * 0.42
                radius: 0.6
                color: Qt.rgba(1, 1, 1, 0.92)
                anchors.horizontalCenter: parent.horizontalCenter
                y: midnightDial.height / 2 - height + 8
            }
            Rectangle {
                width: 1.6
                height: midnightDial.height * 0.13
                radius: 0.8
                color: Qt.rgba(1, 1, 1, 0.85)
                anchors.horizontalCenter: parent.horizontalCenter
                y: midnightDial.height / 2
            }
            Rectangle {
                width: 5
                height: 5
                radius: 2.5
                color: "#f8fafc"
                anchors.centerIn: parent
            }
        }
    }

    // Brief Style Indicator Pill when cycling styles
    Rectangle {
        id: styleBadge
        z: 20
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        width: styleBadgeTxt.implicitWidth + 14
        height: 18
        radius: 9
        color: Qt.rgba(0, 0, 0, 0.75)
        border.color: Qt.rgba(1, 1, 1, 0.18)
        border.width: 1
        opacity: 0.0
        visible: opacity > 0.01

        Behavior on opacity { NumberAnimation { duration: 180 } }

        Text {
            id: styleBadgeTxt
            anchors.centerIn: parent
            text: root.styleNames[root.clockStyle]
            color: "#ffffff"
            font.family: theme.fontFamily
            font.pixelSize: 9
            font.weight: Font.Bold
        }

        Timer {
            id: styleBadgeTimer
            interval: 1100
            onTriggered: styleBadge.opacity = 0.0
        }
    }
}
