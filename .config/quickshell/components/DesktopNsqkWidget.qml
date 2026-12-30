import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "../theme"

Rectangle {
    id: root
    Theme { id: theme }

    implicitWidth: 448
    implicitHeight: 207

    // Vintage CRT TV Molded Plastic Cabinet Housing (3D chamfered bevel + dark recessed frame)
    radius: 13
    gradient: Gradient {
        GradientStop { position: 0.0; color: "#4e5360" }
        GradientStop { position: 0.06; color: "#3d424d" }
        GradientStop { position: 0.50; color: "#2f333d" }
        GradientStop { position: 0.94; color: "#252831" }
        GradientStop { position: 1.0; color: "#191c23" }
    }
    border.color: "#616777"
    border.width: 1
    clip: true

    // Inner molded chassis highlight & seam
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1.5
        radius: Math.max(0, root.radius - 1)
        color: "transparent"
        border.color: Qt.rgba(1, 1, 1, 0.09)
        border.width: 1
        z: 1
    }

    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true

    property color accent: "#f5d033" // Canal 600 CRT Gold
    readonly property string digitFont: "Iosevka Nerd Font"
    readonly property string osdFont: "IosevkaTerm Nerd Font"
    readonly property string defaultPosterPath: "file://" + Quickshell.shellPath("assets/nsqk-mosca.jpg")
    property string posterPath: defaultPosterPath

    property int months: 0
    property int days: 0
    property int hours: 0
    property int minutes: 0
    property int seconds: 0
    property bool eventPassed: false
    property bool eventLive: false
    property bool eventEnded: false
    property bool lockPreviewState: false
    property bool glitchActive: false

    property var reminders: []

    // The red button tunes to the tracklist video of nsqk.com; kept in the cache after the first time
    property bool tracklistOn: false
    property bool tuning: false
    property bool tracklistReady: false
    readonly property bool tracklistOnAir: !tuning && !!tracklistLoader.item && tracklistLoader.item.onAir
    readonly property string tracklistFile: Paths.home + "/.cache/quickshell-nsqk-tracklist.mp4"
    readonly property string tracklistSource: "https://cdn.nsqk.com/tv/184c46cce14e242f99b0587f433679f2.mp4"

    function toggleTracklist() {
        tuning = true;
        tuneTimer.restart();
        tracklistOn = !tracklistOn;
        tracklistReady = false;
        if (tracklistOn) fetchTracklistProc.running = true;
    }

    // Static between channels
    Timer {
        id: tuneTimer
        interval: 420
        onTriggered: root.tuning = false
    }

    Process {
        id: fetchTracklistProc
        command: ["sh", "-c", "[ -s \"$1\" ] || { curl -fsSL --max-time 120 -o \"$1.part\" \"$2\" && mv \"$1.part\" \"$1\"; }", "sh", root.tracklistFile, root.tracklistSource]
        onExited: (code) => {
            if (!root.tracklistOn) return;
            if (code === 0) root.tracklistReady = true;
            else root.toggleTracklist();
        }
    }

    // Segment helper component matching nsqk.com Canal 600 tall condensed CRT numerals
    component CountdownPill : Item {
        property string value: "00"
        property string label: "DÍAS"
        width: root.width > 400 ? 52 : 42
        height: root.width > 400 ? 54 : 46

        Column {
            anchors.centerIn: parent
            spacing: 1

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: digitsMain.implicitWidth
                height: digitsMain.implicitHeight

                FallingDigits {
                    id: digitsMain
                    anchors.centerIn: parent
                    value: parent.parent.parent.value
                    fontFamily: root.digitFont
                    pixelSize: root.width > 400 ? 36 : 30
                    fontWeight: Font.Bold
                    fontItalic: false
                    textColor: "#f5d033"
                    textStyle: Text.Raised
                    styleColor: Qt.rgba(0, 0, 0, 0.96)
                }
            }

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: labelMain.implicitWidth
                height: labelMain.implicitHeight

                Text {
                    id: labelMain
                    text: parent.parent.parent.label
                    font.family: root.osdFont
                    font.pixelSize: 9
                    font.weight: Font.Medium
                    font.letterSpacing: 1.5
                    color: "#cbd5e1"
                }
            }
        }
    }

    function pad2(n) {
        return (n < 10 ? "0" : "") + Math.max(0, n);
    }

    function resolveTargetDate() {
        let now = new Date();
        if (root.reminders && Array.isArray(root.reminders)) {
            for (let i = 0; i < root.reminders.length; i++) {
                let r = root.reminders[i];
                let title = (r.title || "").toLowerCase();
                if (title.indexOf("mosca") !== -1 || title.indexOf("nsqk") !== -1 || r.date === "2027-02-27") {
                    if (r.date) {
                        let parts = r.date.split("-");
                        let y = parseInt(parts[0], 10);
                        let m = parseInt(parts[1], 10) - 1;
                        let d = parseInt(parts[2], 10);
                        let hr = 20;
                        let mn = 0;
                        if (r.time) {
                            let tparts = r.time.split(":");
                            hr = parseInt(tparts[0], 10) || 20;
                            mn = parseInt(tparts[1], 10) || 0;
                        }
                        if (r.photo && r.photo.trim()) {
                            root.posterPath = (r.photo.startsWith("http") || r.photo.startsWith("file://")) ? r.photo : ("file://" + r.photo);
                        }
                        let candidate = new Date(y, m, d, hr, mn, 0);
                        if (candidate.getTime() > now.getTime()) {
                            return candidate;
                        }
                    }
                }
            }
        }
        return new Date(2027, 1, 27, 20, 0, 0);
    }

    function updateCountdown() {
        if (root.lockPreviewState) return;
        let target = resolveTargetDate();
        let now = new Date();

        if (target.getTime() <= now.getTime()) {
            let elapsedMs = now.getTime() - target.getTime();
            root.months = 0;
            root.days = 0;
            root.hours = 0;
            root.minutes = 0;
            root.seconds = 0;
            root.eventPassed = true;
            root.eventLive = elapsedMs < (6 * 3600000);
            root.eventEnded = !root.eventLive;
            return;
        }

        root.eventPassed = false;
        root.eventLive = false;
        root.eventEnded = false;

        let yDiff = target.getFullYear() - now.getFullYear();
        let mDiff = target.getMonth() - now.getMonth() + yDiff * 12;

        let anchor = new Date(now.getTime());
        anchor.setFullYear(now.getFullYear() + Math.floor((now.getMonth() + mDiff) / 12));
        anchor.setMonth(((now.getMonth() + mDiff) % 12 + 12) % 12);

        if (anchor.getTime() > target.getTime()) {
            mDiff--;
            anchor = new Date(now.getTime());
            let targetMonthIndex = now.getMonth() + mDiff;
            anchor.setFullYear(now.getFullYear() + Math.floor(targetMonthIndex / 12));
            anchor.setMonth(((targetMonthIndex % 12) + 12) % 12);
        }

        let totalDiffSecs = Math.max(0, Math.floor((target.getTime() - now.getTime()) / 1000));
        let sec = totalDiffSecs % 60;
        let min = Math.floor(totalDiffSecs / 60) % 60;
        let hr = Math.floor(totalDiffSecs / 3600) % 24;
        let dy = Math.floor(totalDiffSecs / 86400);

        root.months = Math.max(0, mDiff);
        root.days = Math.max(0, dy);
        root.hours = Math.max(0, hr);
        root.minutes = Math.max(0, min);
        root.seconds = Math.max(0, sec);
    }

    // Read reminders from backend hypr-reminders
    Process {
        id: readRemindersProc
        command: [Quickshell.env("HOME") + "/.local/bin/hypr-reminders", "list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let list = JSON.parse(txt);
                    if (Array.isArray(list)) {
                        root.reminders = list;
                        root.updateCountdown();
                    }
                } catch(e) {}
            }
        }
    }

    Timer {
        interval: 1000
        running: root.isLive
        repeat: true
        onTriggered: root.updateCountdown()
    }

    // Signal clock for the interference shader; wraps far from any visible period
    property real signalTime: 0
    property real signalBurst: glitchActive ? 1 : 0
    property real signalRoll: 0
    Behavior on signalBurst { NumberAnimation { duration: 70 } }

    NumberAnimation on signalTime {
        from: 0
        to: 650
        duration: 650000
        loops: Animation.Infinite
        running: root.isLive
    }

    // Vertical hold slip: the picture rolls once and locks again
    NumberAnimation {
        id: rollAnim
        target: root
        property: "signalRoll"
        from: 1
        to: 0
        duration: 620
        easing.type: Easing.OutCubic
    }

    Timer {
        id: glitchResetTimer
        repeat: false
        onTriggered: {
            root.glitchActive = false;
        }
    }

    // Signal hits at uneven intervals; about one in nine also loses vertical hold
    Timer {
        interval: 1400
        running: root.isLive
        repeat: true
        onTriggered: {
            interval = (root.eventEnded ? 500 : 900) + Math.random() * 2600;
            root.glitchActive = true;
            glitchResetTimer.interval = 110 + Math.random() * 260;
            glitchResetTimer.restart();
            if (Math.random() < 0.11) rollAnim.restart();
        }
    }

    Component.onCompleted: updateCountdown()

    // =========================================================================
    // DEEP RECESSED 2-STEP CRT BEZEL + GLASS TUBE HOUSING
    // =========================================================================
    Rectangle {
        id: crtBezel
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 9
        anchors.bottomMargin: 28
        radius: 9
        color: "#0b0d11"
        border.color: "#151820"
        border.width: 1.5
        z: 2

        // Bezel inner bottom-right highlight catching ambient light
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: 8
            color: "#050608"
            border.color: Qt.rgba(1, 1, 1, 0.06)
            border.width: 1
        }

        // Inner CRT Glass Surface (Clipped with OpacityMask)
        Item {
            id: crtScreen
            anchors.fill: parent
            anchors.margins: 4
            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: crtScreen.width
                    height: crtScreen.height
                    radius: 7
                }
            }

            // Everything on air goes through the interference shader (tracking band, tearing, snow, ghosting)
            Item {
                id: crtPicture
                anchors.fill: parent
                layer.enabled: true
                layer.effect: ShaderEffect {
                    property real time: root.signalTime
                    property real burst: root.signalBurst
                    property real roll: root.signalRoll
                    property real snow: (root.tuning || root.tracklistOn !== root.tracklistOnAir) ? 0.75 : (root.eventEnded ? 0.11 : 0.026)
                    property real gain: root.tracklistOnAir ? 0.55 : 1
                    property size res: Qt.size(crtPicture.width, crtPicture.height)
                    fragmentShader: "file://" + Quickshell.shellPath("shaders/crt-interference.frag.qsb")
                }

                // 1. Background Mosca Poster (aligned so the top yellow text sits right at the top edge)
                Image {
                    id: posterImg
                    width: parent.width
                    height: parent.width * (858.0 / 600.0)
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -Math.round(height * 0.084)
                    source: root.posterPath
                    fillMode: Image.PreserveAspectFit
                    sourceSize.width: 600
                    sourceSize.height: 858
                    smooth: true
                    asynchronous: true
                    opacity: 0.46
                }

                // 2. Canal 600 Cobalt-Blue CRT Broadcast Wash
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: Qt.rgba(0.05, 0.16, 0.48, 0.60) }
                        GradientStop { position: 0.52; color: Qt.rgba(0.07, 0.22, 0.62, 0.54) }
                        GradientStop { position: 1.0; color: Qt.rgba(0.03, 0.10, 0.34, 0.74) }
                    }
                }

                // 3. Top-Left CANAL 600 + Spotted Dog Badge & Top-Right STANDBY OSD (UNDER CRT interference)
                Item {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.topMargin: 8
                    anchors.leftMargin: 10
                    anchors.rightMargin: 12
                    height: 40
                    z: 4

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        width: 56
                        height: 43
                        radius: 3
                        color: "#090a0d"
                        border.color: Qt.rgba(0, 0, 0, 0.75)
                        border.width: 1
                        opacity: 0.90
                        clip: true

                        Image {
                            anchors.fill: parent
                            anchors.margins: 1
                            sourceSize: Qt.size(160, 124)
                            source: "file://" + Quickshell.shellPath("assets/canal-600.jpg")
                            fillMode: Image.PreserveAspectCrop
                            smooth: true
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: 2
                        text: root.eventLive ? "CH 600 • ON AIR" : (root.eventEnded ? "CH 600 • OFF AIR" : "CH 600 • STANDBY")
                        color: root.eventLive ? "#ef4444" : Qt.rgba(226/255, 232/255, 240/255, 0.84)
                        font.family: root.osdFont
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        font.letterSpacing: 1.4
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.9)
                    }
                }

                // 4. Center Canal 600 Countdown (affected by CRT glitch + scanlines)
                Item {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 2
                    width: root.eventPassed ? broadcastStatusItem.implicitWidth : countdownContent.implicitWidth
                    height: root.eventPassed ? broadcastStatusItem.implicitHeight : countdownContent.implicitHeight
                    z: 4

                    Item {
                        id: broadcastStatusItem
                        visible: root.eventPassed
                        anchors.centerIn: parent
                        implicitWidth: statusMain.implicitWidth
                        implicitHeight: statusMain.implicitHeight

                        readonly property string statusText: root.eventLive ? "TRANSMISIÓN EN CURSO" : "TRANSMISIÓN FINALIZADA"

                        Text {
                            id: statusMain
                            text: broadcastStatusItem.statusText
                            font.family: root.osdFont
                            font.pixelSize: root.width > 400 ? 22 : 18
                            font.weight: Font.Bold
                            font.letterSpacing: 2.0
                            color: root.eventLive ? "#f5d033" : "#cbd5e1"
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.96)
                        }
                    }

                    Row {
                        id: countdownContent
                        visible: !root.eventPassed
                        anchors.centerIn: parent
                        spacing: 8

                        CountdownPill { value: root.pad2(root.days); label: "DÍAS" }

                        Text {
                            text: ":"
                            font.family: root.digitFont
                            font.pixelSize: 28
                            font.weight: Font.Bold
                            color: "#f5d033"
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.96)
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: -7
                        }

                        CountdownPill { value: root.pad2(root.hours); label: "HRS" }

                        Text {
                            text: ":"
                            font.family: root.digitFont
                            font.pixelSize: 28
                            font.weight: Font.Bold
                            color: "#f5d033"
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.96)
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: -7
                        }

                        CountdownPill { value: root.pad2(root.minutes); label: "MIN" }

                        Text {
                            text: ":"
                            font.family: root.digitFont
                            font.pixelSize: 28
                            font.weight: Font.Bold
                            color: "#f5d033"
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.96)
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: -7
                        }

                        CountdownPill { value: root.pad2(root.seconds); label: "SEG" }
                    }
                    }

                // 5. Bottom Broadcast Ticker Bar ("¿ESTÁS PONIENDO ATENCIÓN?")
                Rectangle {
                    id: tickerBand
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 7
                    height: 22
                    color: Qt.rgba(0.02, 0.07, 0.22, 0.46)
                    clip: true
                    z: 4

                    readonly property string phrase: "¿ESTÁS PONIENDO ATENCIÓN?               "

                    Text {
                        id: tickerMeasurer
                        visible: false
                        text: tickerBand.phrase
                        font.family: root.osdFont
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        font.letterSpacing: 1.8
                    }

                    readonly property real chunkWidth: tickerMeasurer.implicitWidth > 0 ? tickerMeasurer.implicitWidth : 340

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0

                        NumberAnimation on x {
                            from: -tickerBand.chunkWidth
                            to: 0
                            duration: 9000
                            loops: Animation.Infinite
                            running: root.isLive
                        }

                        Repeater {
                            model: 4
                            Text {
                                text: tickerBand.phrase
                                font.family: root.osdFont
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                font.letterSpacing: 1.8
                                color: "#f5d033"
                                style: Text.Raised
                                styleColor: Qt.rgba(0, 0, 0, 0.95)
                            }
                        }
                    }
                }

                // 5b. Tracklist channel, on the same tube and under the same interference
                Loader {
                    id: tracklistLoader
                    anchors.fill: parent
                    z: 6
                    active: root.tracklistReady
                    source: "NsqkTracklistPlayer.qml"
                    visible: root.tracklistOnAir
                    onLoaded: {
                        item.live = Qt.binding(() => root.isLive);
                        item.videoUrl = "file://" + root.tracklistFile;
                    }

                    Connections {
                        target: tracklistLoader.item
                        function onFinished() { root.toggleTracklist(); }
                    }
                }
            }

            // 6. Horizontal CRT Scanlines (over ENTIRE tube including Canal 600)
            Canvas {
                id: scanlineCanvas
                anchors.fill: parent
                z: 7
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.fillStyle = "rgba(0, 0, 0, 0.28)";
                    for (let y = 0; y < height; y += 3) {
                        ctx.fillRect(0, y, width, 1);
                    }
                }
            }

            // 7. Realistic 4-Edge CRT Tube Curvature Vignette + Glass Specular Glare
            Rectangle {
                anchors.fill: parent
                z: 9
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.48) }
                    GradientStop { position: 0.08; color: "transparent" }
                    GradientStop { position: 0.92; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.48) }
                }
            }
            Rectangle {
                anchors.fill: parent
                z: 9
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.40) }
                    GradientStop { position: 0.09; color: Qt.rgba(1, 1, 1, 0.05) }
                    GradientStop { position: 0.35; color: "transparent" }
                    GradientStop { position: 0.90; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.50) }
                }
            }
        }
    }

    // =========================================================================
    // VINTAGE TV BOTTOM CHIN (Tactile 3D Buttons, IR Sensor, Speaker Grilles)
    // =========================================================================
    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 28
        z: 3

        // Deep molded bezel seam
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: "#14161c"
        }
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Qt.rgba(1, 1, 1, 0.08)
        }

        // Left Recessed Speaker Vent Slits
        Column {
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1
            spacing: 2.5
            Repeater {
                model: 2
                Row {
                    spacing: 2.5
                    Repeater {
                        model: 5
                        Rectangle {
                            width: 4
                            height: 2
                            radius: 0.5
                            color: "#0b0d12"
                        }
                    }
                }
            }
        }

        // Centered 3D Tactile Buttons + Smoked Acrylic IR Receiver Window
        Row {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 1
            spacing: 9

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                Repeater {
                    model: 4
                    Rectangle {
                        width: 5
                        height: 5
                        radius: 2.5
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#646b7d" }
                            GradientStop { position: 1.0; color: "#2d313b" }
                        }
                        border.color: "#111318"
                        border.width: 0.8
                    }
                }
            }

            // Smoked Infrared Sensor Window (clean dark acrylic, no center red dot)
            Rectangle {
                width: 30
                height: 12
                radius: 2
                color: "#06070a"
                border.color: "#4d5362"
                border.width: 1
                anchors.verticalCenter: parent.verticalCenter
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                Repeater {
                    model: 4
                    Rectangle {
                        width: 5
                        height: 5
                        radius: 2.5
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#646b7d" }
                            GradientStop { position: 1.0; color: "#2d313b" }
                        }
                        border.color: "#111318"
                        border.width: 0.8
                    }
                }
            }
        }

        // Standby LED with subtle glow + Right Speaker Vent Slits
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1
            spacing: 8

            Item {
                width: 8
                height: 8
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    anchors.centerIn: parent
                    width: 8
                    height: 8
                    radius: 4
                    color: Qt.rgba(239/255, 68/255, 68/255, (ledArea.containsMouse || root.tracklistOn) ? 0.55 : 0.25)
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 4
                    height: 4
                    radius: 2
                    color: "#ef4444"

                    SequentialAnimation on opacity {
                        loops: Animation.Infinite
                        running: root.isLive && !root.tracklistOn
                        NumberAnimation { from: 0.45; to: 1.0; duration: 1400; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 1.0; to: 0.45; duration: 1400; easing.type: Easing.InOutSine }
                    }
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2.5
                Repeater {
                    model: 2
                    Row {
                        spacing: 2.5
                        Repeater {
                            model: 5
                            Rectangle {
                                width: 4
                                height: 2
                                radius: 0.5
                                color: "#0b0d12"
                            }
                        }
                    }
                }
            }
        }
    }

    // Drag Interaction Handler
    WidgetDragArea {
        id: dragArea
        hoverEnabled: false
        idleCursor: Qt.PointingHandCursor

        onTapped: (mouse) => {
            if (!readRemindersProc.running) readRemindersProc.running = true;
        }
    }

    // Red button, on top of the drag layer; larger than the LED so it is easy to hit
    Item {
        anchors.right: parent.right
        anchors.rightMargin: 45
        anchors.bottom: parent.bottom
        width: 26
        height: 26
        z: 5

        WidgetDragArea {
            id: ledArea
            idleCursor: Qt.PointingHandCursor
            onTapped: root.toggleTracklist()
        }
    }
}
