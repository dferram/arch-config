import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import "../theme"

PanelWindow {
    id: desktopWindow

    Theme { id: theme }

    // Position widget canvas on bottom layer (behind all normal windows, above wallpaper)
    WlrLayershell.layer: WlrLayer.Bottom
    property bool requestsKeyboardFocus: false
    // OnDemand, never Exclusive — an exclusive grab locks every key in the
    // session (including compositor binds) while a field is focused
    WlrLayershell.keyboardFocus: (requestsKeyboardFocus || showGridGuide) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    margins {
        top: 0
        bottom: 0
        left: 0
        right: 0
    }

    // Monitor & Workspace Logic: widgets displayed per-workspace (Android style)
    property var modelData: null
    screen: modelData
    readonly property string screenName: (modelData && modelData.name) ? modelData.name : ""

    property var hyprMonitor: modelData ? Hyprland.monitorFor(modelData) : null
    property var monitorActiveWorkspace: hyprMonitor ? hyprMonitor.activeWorkspace : null
    property int currentWorkspaceId: monitorActiveWorkspace ? monitorActiveWorkspace.id : (screenName.indexOf("eDP") !== -1 ? 1 : 6)

    property bool enabled: true
    readonly property bool shouldBeVisible: enabled

    // Pause widget live timers/processes when an opaque non-terminal window covers this workspace
    readonly property bool isOccludedByOpaque: {
        if (showGridGuide || isDraggingAny || showAddGallery) return false;
        try {
            if (typeof Hyprland !== "undefined" && Hyprland.toplevels && Hyprland.toplevels.values) {
                let toplevels = Hyprland.toplevels.values;
                const transparentApps = ["kitty", "alacritty", "foot", "wezterm", "org.wezfurlong.wezterm", "com.mitchellh.ghostty"];
                for (let i = 0; i < toplevels.length; i++) {
                    let tl = toplevels[i];
                    if (!tl || !tl.workspace || tl.workspace.id !== currentWorkspaceId) continue;
                    let ipc = tl.lastIpcObject;
                    if (!ipc) continue;
                    if (ipc.mapped === false || ipc.hidden === true) continue;
                    let isFullscreen = (ipc.fullscreen && ipc.fullscreen > 0) || (ipc.fullscreenClient && ipc.fullscreenClient > 0);
                    let isTiled = !ipc.floating;
                    if (!isFullscreen && !isTiled) continue;
                    let cls = (ipc["class"] || ipc.initialClass || "").toLowerCase();
                    if (transparentApps.indexOf(cls) === -1) {
                        return true;
                    }
                }
            }
        } catch (e) {}
        return false;
    }
    property bool locked: false
    readonly property bool shouldBeLive: enabled && !locked && !isOccludedByOpaque

    // Any MPRIS player currently playing Spider-Verse film content → countdown widget goes into hype mode
    readonly property bool spiderVerseMediaPlaying: {
        let vals = Mpris.players.values;
        if (!vals) return false;
        let kws = ["spider-verse", "spiderverse", "spider verse", "into the spider", "across the spider", "beyond the spider", "miles morales", "gwen stacy", "spider-gwen", "spider gwen", "spider-punk", "spider punk", "hobie brown", "pavitr", "spider-ham", "spider-noir", "spider noir", "peni parker", "miguel o'hara", "miguel ohara", "spider-society", "spider society"];
        for (let i = 0; i < vals.length; i++) {
            let p = vals[i];
            if (!p || p.playbackState !== MprisPlaybackState.Playing) continue;
            let hay = ((p.trackTitle || "") + " " + (p.trackArtist || "") + " " + (p.trackAlbum || "")).toLowerCase();
            for (let k = 0; k < kws.length; k++) {
                if (hay.indexOf(kws[k]) !== -1) return true;
            }
        }
        return false;
    }

    visible: shouldBeVisible || canvasItem.opacity > 0.01

    // =========================================================================
    // Responsive Desktop Grid System (6x4 Symmetric Apple Sonoma Grid)
    // Dynamically scales to any monitor resolution (1440x960, 1080p, 1440p, 4K)
    // =========================================================================
    readonly property int gridCols: 6
    readonly property int gridRows: 4
    readonly property real gridGap: 16
    // Matches the bar's side margin (shell.qml) so widget edges line up with the bar pills
    readonly property real sideMargin: 12
    readonly property real topMargin: 56
    readonly property real bottomMargin: 12
    // Cells snap to device pixels, not logical ones, so the grid fills the width on HiDPI
    readonly property real gridDpr: (modelData && modelData.devicePixelRatio > 0) ? modelData.devicePixelRatio : 1
    readonly property real cellWidth: Math.floor(((desktopWindow.width - (sideMargin * 2) - ((gridCols - 1) * gridGap)) / gridCols) * gridDpr) / gridDpr
    readonly property real cellHeight: Math.floor(((desktopWindow.height - topMargin - bottomMargin - ((gridRows - 1) * gridGap)) / gridRows) * gridDpr) / gridDpr
    readonly property real gridStartX: Math.round(((desktopWindow.width - (gridCols * cellWidth + (gridCols - 1) * gridGap)) / 2) * gridDpr) / gridDpr
    readonly property real gridStartY: topMargin

    // Global drag and grid state
    property bool isDraggingAny: false
    property int snapCol: -1
    property int snapRow: -1
    property bool snapValid: true
    property real snapWidth: cellWidth
    property real snapHeight: cellHeight
    property bool showGridGuide: false

    // Global unified widget aesthetic: "glass" (Obsidian) or "retro" (Mac OS X Dashboard)
    property string widgetTheme: "glass"
    // Global unified widget color mode: "dark" or "light" (applies to both Glass and Retro)
    property string widgetColorMode: "dark"
    property var mediaService: null
    property var telemetryService: null

    function setWidgetTheme(mode) {
        if (mode !== "glass" && mode !== "retro") return;
        if (shell && shell.setWidgetTheme !== undefined) {
            shell.setWidgetTheme(mode);
        } else {
            desktopWindow.widgetTheme = mode;
            Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + mode + "' > '" + Quickshell.env("HOME") + "/.cache/quickshell-widget-theme'"]);
        }
    }

    function setWidgetColorMode(mode) {
        if (mode !== "dark" && mode !== "light") return;
        if (shell && shell.setWidgetColorMode !== undefined) {
            shell.setWidgetColorMode(mode);
        } else {
            desktopWindow.widgetColorMode = mode;
            Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + mode + "' > '" + Quickshell.env("HOME") + "/.cache/quickshell-widget-color-mode'"]);
        }
    }
    onShowGridGuideChanged: {
        if (showGridGuide) {
            editControlsContainer.forceActiveFocus();
        } else {
            showAddGallery = false;
        }
    }

    function exitEditMode() {
        desktopWindow.showAddGallery = false;
        if (shell && shell.showGridGuide !== undefined) {
            shell.showGridGuide = false;
        } else {
            desktopWindow.showGridGuide = false;
        }
    }
    property bool showAddGallery: false

    // Collision Detection API: strictly prevents widgets from overlapping within the same workspace
    function isSlotAvailable(excludeKey, col, row, colSpan, rowSpan, targetWs) {
        if (col < 0 || row < 0 || col + colSpan > gridCols || row + rowSpan > gridRows) {
            return false;
        }
        let m = gridMap;
        if (!m) return true;
        let ws = (targetWs !== undefined) ? targetWs : desktopWindow.currentWorkspaceId;
        for (let k in m) {
            if (k === excludeKey) continue;
            let other = m[k];
            let otherWs = (other.workspace !== undefined) ? other.workspace : 1;
            if (otherWs !== ws) continue; // Different workspace: no collision
            let oc = other.col || 0;
            let or = other.row || 0;
            let ow = other.colSpan || 1;
            let oh = other.rowSpan || 1;

            // AABB non-overlap test
            let noOverlap = (col + colSpan <= oc) || (oc + ow <= col) ||
                            (row + rowSpan <= or) || (or + oh <= row);
            if (!noOverlap) {
                return false;
            }
        }
        return true;
    }

    function findBestFitSlot(excludeKey, preferCol, preferRow, colSpan, rowSpan, targetWs) {
        let ws = (targetWs !== undefined) ? targetWs : desktopWindow.currentWorkspaceId;
        if (isSlotAvailable(excludeKey, preferCol, preferRow, colSpan, rowSpan, ws)) {
            return { "col": preferCol, "row": preferRow, "valid": true };
        }
        // Search outwards for the closest free slot on that workspace that fits without collision
        let bestDist = 999999;
        let bestCol = -1, bestRow = -1;
        for (let r = 0; r <= gridRows - rowSpan; r++) {
            for (let c = 0; c <= gridCols - colSpan; c++) {
                if (isSlotAvailable(excludeKey, c, r, colSpan, rowSpan, ws)) {
                    let d = Math.hypot(c - preferCol, r - preferRow);
                    if (d < bestDist) {
                        bestDist = d;
                        bestCol = c;
                        bestRow = r;
                    }
                }
            }
        }
        if (bestCol >= 0 && bestRow >= 0) {
            return { "col": bestCol, "row": bestRow, "valid": true };
        }
        return { "col": preferCol, "row": preferRow, "valid": false };
    }

    // Grid coordinates map (loaded asynchronously from persistent store)
    property var gridMap: ({})
    property bool gridLoaded: false
    property bool hasPendingSave: false

    // Load saved grid positions
    Process {
        id: loadGridProc
        command: ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "grid-get"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    if (d && typeof d === "object" && Object.keys(d).length > 0) {
                        // A removed widget type would keep its cells without ever being drawn
                        for (let k of Object.keys(d)) {
                            if (!desktopWindow.isPhotoWidgetKey(k, d[k]) && !addGallery.galleryTypes.some(t => t.key === k)) delete d[k];
                        }
                        desktopWindow.gridMap = d;
                        desktopWindow.gridLoaded = true;
                    }
                } catch(e) {}
            }
        }
    }

    // Save grid positions with queueing to prevent dropping concurrent saves
    Process {
        id: saveGridProc
        onExited: {
            if (desktopWindow.hasPendingSave) {
                desktopWindow.hasPendingSave = false;
                desktopWindow.savePositions();
            }
        }
    }

    function savePositions() {
        if (!desktopWindow.gridLoaded || !desktopWindow.gridMap || Object.keys(desktopWindow.gridMap).length === 0) {
            return;
        }
        if (saveGridProc.running) {
            desktopWindow.hasPendingSave = true;
            return;
        }
        let jsonStr = JSON.stringify(desktopWindow.gridMap);
        saveGridProc.command = ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "grid-save", jsonStr];
        saveGridProc.running = true;
    }

    function reloadGrid() {
        loadGridProc.running = true;
    }

    property int reloadTick: (shell && shell.gridReloadTick !== undefined) ? shell.gridReloadTick : 0
    onReloadTickChanged: reloadGrid()

    Process {
        id: resetGridProc
        command: ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "grid-reset"]
        onExited: reloadGrid()
    }

    ListModel {
        id: photoKeysModel
    }

    function isPhotoWidgetKey(k, entry) {
        if (!k) return false;
        if (k.startsWith("photo")) return true;
        return !!(entry && typeof entry.type === "string" && entry.type.startsWith("photo"));
    }

    function photoWidgetId(k) {
        if (!k) return "1";
        let m = k.match(/^photo(.+)$/);
        return m ? m[1] : k;
    }

    function syncPhotoKeysModel() {
        let m = desktopWindow.gridMap || {};
        let desired = [];
        for (let k in m) {
            if (isPhotoWidgetKey(k, m[k])) desired.push(k);
        }
        desired.sort();

        // Remove keys no longer in gridMap
        for (let i = photoKeysModel.count - 1; i >= 0; i--) {
            let existing = photoKeysModel.get(i).widgetKey;
            if (desired.indexOf(existing) === -1) {
                photoKeysModel.remove(i);
            }
        }
        // Append newly added keys without disturbing existing delegates
        for (let j = 0; j < desired.length; j++) {
            let dk = desired[j];
            let found = false;
            for (let i = 0; i < photoKeysModel.count; i++) {
                if (photoKeysModel.get(i).widgetKey === dk) {
                    found = true;
                    break;
                }
            }
            if (!found) {
                photoKeysModel.append({ "widgetKey": dk });
            }
        }
    }

    onGridMapChanged: syncPhotoKeysModel()

    function addNewPhotoWidget() {
        let m = Object.assign({}, desktopWindow.gridMap);
        let n = 1;
        while (m["photo" + n]) n++;
        let newKey = "photo" + n;
        let ws = desktopWindow.currentWorkspaceId;
        let cSpan = 2, rSpan = 2;
        let best = findBestFitSlot(newKey, 0, 0, cSpan, rSpan, ws);
        if (!best.valid) {
            cSpan = 1; rSpan = 1;
            best = findBestFitSlot(newKey, 0, 0, cSpan, rSpan, ws);
        }
        m[newKey] = {
            "col": best.col,
            "row": best.row,
            "colSpan": cSpan,
            "rowSpan": rSpan,
            "type": newKey,
            "workspace": ws
        };
        desktopWindow.gridMap = m;
        desktopWindow.savePositions();
        desktopWindow.showAddGallery = false;
    }

    function addWidgetKey(key, type, defW, defH) {
        let ws = desktopWindow.currentWorkspaceId;
        let m = Object.assign({}, desktopWindow.gridMap);
        let best = findBestFitSlot(key, 0, 0, defW, defH, ws);
        m[key] = {
            "col": best.col,
            "row": best.row,
            "colSpan": defW,
            "rowSpan": defH,
            "type": type,
            "workspace": ws
        };
        desktopWindow.gridMap = m;
        desktopWindow.savePositions();
        desktopWindow.showAddGallery = false;
    }

    property bool wallpaperBlur: true
    FileView {
        path: Quickshell.env("HOME") + "/.cache/quickshell-widget-wallpaper-blur"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: desktopWindow.wallpaperBlur = text().trim() !== "off"
    }

    WidgetWallpaperBlur {
        anchors.fill: parent
        available: desktopWindow.wallpaperBlur
        active: desktopWindow.enabled
            && Object.values(desktopWindow.gridMap || {}).some(w => (w.workspace !== undefined ? w.workspace : 1) === desktopWindow.currentWorkspaceId)
    }

    // Main Desktop Widgets Canvas
    Item {
        id: canvasItem
        anchors.fill: parent

        opacity: desktopWindow.shouldBeVisible ? 1.0 : 0.0
        Behavior on opacity {
            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
        }

        // =====================================================================
        // Apple Desktop Grid Overlay (Visible ONLY when dragging or in Edit Mode)
        // =====================================================================
        Item {
            id: gridOverlay
            anchors.fill: parent
            visible: opacity > 0.01
            opacity: (desktopWindow.isDraggingAny || desktopWindow.showGridGuide) ? 1.0 : 0.0
            Behavior on opacity {
                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
            }

            // Grid Cells Matrix
            Repeater {
                model: desktopWindow.gridCols * desktopWindow.gridRows
                delegate: Rectangle {
                    id: cellRect
                    required property int index
                    readonly property int col: index % desktopWindow.gridCols
                    readonly property int row: Math.floor(index / desktopWindow.gridCols)

                    x: desktopWindow.gridStartX + col * (desktopWindow.cellWidth + desktopWindow.gridGap)
                    y: desktopWindow.gridStartY + row * (desktopWindow.cellHeight + desktopWindow.gridGap)
                    width: desktopWindow.cellWidth
                    height: desktopWindow.cellHeight
                    radius: 20
                    color: Qt.rgba(1, 1, 1, 0.02)
                    border.color: Qt.rgba(255, 255, 255, 0.07)
                    border.width: 1

                    // Subtle dot pattern in center of cell
                    Rectangle {
                        anchors.centerIn: parent
                        width: 4
                        height: 4
                        radius: 2
                        color: Qt.rgba(255, 255, 255, 0.18)
                    }

                    // Coordinate guide label (visible in customize mode)
                    Text {
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        anchors.margins: 6
                        text: cellRect.col + "," + cellRect.row
                        color: Qt.rgba(255, 255, 255, 0.20)
                        font.family: theme.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        visible: desktopWindow.showGridGuide
                    }
                }
            }

            // Snap Target Ghost Indicator
            Rectangle {
                id: snapGhost
                visible: desktopWindow.isDraggingAny && desktopWindow.snapCol >= 0 && desktopWindow.snapRow >= 0
                x: desktopWindow.gridStartX + desktopWindow.snapCol * (desktopWindow.cellWidth + desktopWindow.gridGap)
                y: desktopWindow.gridStartY + desktopWindow.snapRow * (desktopWindow.cellHeight + desktopWindow.gridGap)
                width: desktopWindow.snapWidth
                height: desktopWindow.snapHeight
                radius: 22
                color: desktopWindow.snapValid ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.16) : Qt.rgba(1, 0.2, 0.2, 0.22)
                border.color: desktopWindow.snapValid ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : "#ff453a"
                border.width: 2

                Behavior on x { NumberAnimation { duration: 90 } }
                Behavior on y { NumberAnimation { duration: 90 } }
                Behavior on width { NumberAnimation { duration: 90 } }
                Behavior on height { NumberAnimation { duration: 90 } }
            }
        }

        // =====================================================================
        // WIDGETS INSTANCES ON THE GRID (LAZY-LOADED VIA LOADER)
        // Widgets are only instantiated when mounted in gridMap (0 background overhead)
        // =====================================================================

        // 1. Clock Widget
        GridWidgetWrapper {
            id: itemClock
            overlay: desktopWindow
            widgetKey: "clock"
            Loader {
                anchors.fill: parent
                active: itemClock.opacity > 0.001
                sourceComponent: Component {
                    DesktopClockWidget {
                        anchors.fill: parent
                        isLive: itemClock.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 2. Battery Widget
        GridWidgetWrapper {
            id: itemBattery
            overlay: desktopWindow
            widgetKey: "battery"
            Loader {
                anchors.fill: parent
                active: itemBattery.opacity > 0.001
                sourceComponent: Component {
                    DesktopBatteryWidget {
                        anchors.fill: parent
                        isLive: itemBattery.isLive
                        telemetryService: desktopWindow.telemetryService
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 3. Calendar Widget
        GridWidgetWrapper {
            id: itemCalendar
            overlay: desktopWindow
            widgetKey: "calendar"
            Loader {
                anchors.fill: parent
                active: itemCalendar.opacity > 0.001
                sourceComponent: Component {
                    DesktopCalendarWidget {
                        anchors.fill: parent
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 4. Live Weather Widget
        GridWidgetWrapper {
            id: itemWeather
            overlay: desktopWindow
            widgetKey: "weather"
            Loader {
                anchors.fill: parent
                active: itemWeather.opacity > 0.001
                sourceComponent: Component {
                    DesktopWeatherWidget {
                        anchors.fill: parent
                        isLive: itemWeather.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // Screen Time Tracker (Trabajo vs Ocio / Procrastinación)
        GridWidgetWrapper {
            id: itemScreenTime
            overlay: desktopWindow
            widgetKey: "screentime"
            Loader {
                anchors.fill: parent
                active: itemScreenTime.opacity > 0.001
                sourceComponent: Component {
                    DesktopScreenTimeWidget {
                        anchors.fill: parent
                        isLive: itemScreenTime.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 6. Media Player (Now Playing)
        GridWidgetWrapper {
            id: itemMedia
            overlay: desktopWindow
            widgetKey: "media"
            Loader {
                anchors.fill: parent
                active: itemMedia.opacity > 0.001
                sourceComponent: Component {
                    DesktopMediaWidget {
                        anchors.fill: parent
                        isLive: itemMedia.isLive
                        mediaService: desktopWindow.mediaService
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 7. Reminders Widget
        GridWidgetWrapper {
            id: itemReminders
            overlay: desktopWindow
            widgetKey: "reminders"
            Loader {
                anchors.fill: parent
                active: itemReminders.opacity > 0.001
                sourceComponent: Component {
                    DesktopRemindersWidget {
                        anchors.fill: parent
                        isLive: itemReminders.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 8. Notes Widget
        GridWidgetWrapper {
            id: itemNotes
            overlay: desktopWindow
            widgetKey: "notes"
            Loader {
                anchors.fill: parent
                active: itemNotes.opacity > 0.001
                sourceComponent: Component {
                    DesktopNotesWidget {
                        anchors.fill: parent
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 9. Dynamic Independent Photo Widgets (photo1, photo2, ..., photoN)
        Repeater {
            model: photoKeysModel
            delegate: GridWidgetWrapper {
                id: itemPhotoDyn
                overlay: desktopWindow
                Loader {
                    anchors.fill: parent
                    active: itemPhotoDyn.opacity > 0.001
                    sourceComponent: Component {
                        DesktopPhotoWidget {
                            anchors.fill: parent
                            widgetId: desktopWindow.photoWidgetId(itemPhotoDyn.widgetKey)
                            isLive: itemPhotoDyn.isLive
                            widgetTheme: desktopWindow.widgetTheme
                            widgetColorMode: desktopWindow.widgetColorMode
                        }
                    }
                }
            }
        }

        // 14. Formula 1 Motorsport Hub
        GridWidgetWrapper {
            id: itemF1
            overlay: desktopWindow
            widgetKey: "f1"
            Loader {
                anchors.fill: parent
                active: itemF1.opacity > 0.001
                sourceComponent: Component {
                    DesktopF1Widget {
                        anchors.fill: parent
                        isLive: itemF1.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 15. NBA Scoreboard Hub
        GridWidgetWrapper {
            id: itemNba
            overlay: desktopWindow
            widgetKey: "nba"
            Loader {
                anchors.fill: parent
                active: itemNba.opacity > 0.001
                sourceComponent: Component {
                    DesktopNbaWidget {
                        anchors.fill: parent
                        isLive: itemNba.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 16. GitHub Green Wall Hub
        GridWidgetWrapper {
            id: itemGithub
            overlay: desktopWindow
            widgetKey: "github"
            Loader {
                anchors.fill: parent
                active: itemGithub.opacity > 0.001
                sourceComponent: Component {
                    DesktopGithubWidget {
                        anchors.fill: parent
                        isLive: itemGithub.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 18. Stocks & Currency Markets
        GridWidgetWrapper {
            id: itemStocks
            overlay: desktopWindow
            widgetKey: "stocks"
            Loader {
                anchors.fill: parent
                active: itemStocks.opacity > 0.001
                sourceComponent: Component {
                    DesktopStocksWidget {
                        anchors.fill: parent
                        isLive: itemStocks.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 19. Hacker News & Querétaro Tech Events
        GridWidgetWrapper {
            id: itemTechNews
            overlay: desktopWindow
            widgetKey: "technews"
            Loader {
                anchors.fill: parent
                active: itemTechNews.opacity > 0.001
                sourceComponent: Component {
                    DesktopTechQroWidget {
                        anchors.fill: parent
                        isLive: itemTechNews.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 16b. LeetCode Stats Hub
        GridWidgetWrapper {
            id: itemLeetcode
            overlay: desktopWindow
            widgetKey: "leetcode"
            Loader {
                anchors.fill: parent
                active: itemLeetcode.opacity > 0.001
                sourceComponent: Component {
                    DesktopLeetcodeWidget {
                        anchors.fill: parent
                        isLive: itemLeetcode.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // Goals: habits
        GridWidgetWrapper {
            id: itemHabits
            overlay: desktopWindow
            widgetKey: "habits"
            Loader {
                anchors.fill: parent
                active: itemHabits.opacity > 0.001
                sourceComponent: Component {
                    DesktopHabitsWidget {
                        anchors.fill: parent
                        isLive: itemHabits.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // Goals: workouts
        GridWidgetWrapper {
            id: itemWorkouts
            overlay: desktopWindow
            widgetKey: "workouts"
            Loader {
                anchors.fill: parent
                active: itemWorkouts.opacity > 0.001
                sourceComponent: Component {
                    DesktopWorkoutsWidget {
                        anchors.fill: parent
                        isLive: itemWorkouts.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // Goals: time blocks
        GridWidgetWrapper {
            id: itemBlocks
            overlay: desktopWindow
            widgetKey: "blocks"
            Loader {
                anchors.fill: parent
                active: itemBlocks.opacity > 0.001
                sourceComponent: Component {
                    DesktopBlocksWidget {
                        anchors.fill: parent
                        isLive: itemBlocks.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // Goals: evening countdown
        GridWidgetWrapper {
            id: itemEvening
            overlay: desktopWindow
            widgetKey: "evening"
            Loader {
                anchors.fill: parent
                active: itemEvening.opacity > 0.001
                sourceComponent: Component {
                    DesktopEveningWidget {
                        anchors.fill: parent
                        isLive: itemEvening.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // Goals: savings
        GridWidgetWrapper {
            id: itemSavings
            overlay: desktopWindow
            widgetKey: "savings"
            Loader {
                anchors.fill: parent
                active: itemSavings.opacity > 0.001
                sourceComponent: Component {
                    DesktopSavingsWidget {
                        anchors.fill: parent
                        isLive: itemSavings.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // Goals: macros
        GridWidgetWrapper {
            id: itemMacros
            overlay: desktopWindow
            widgetKey: "macros"
            Loader {
                anchors.fill: parent
                active: itemMacros.opacity > 0.001
                sourceComponent: Component {
                    DesktopMacrosWidget {
                        anchors.fill: parent
                        isLive: itemMacros.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // Goals: milestones
        GridWidgetWrapper {
            id: itemMilestones
            overlay: desktopWindow
            widgetKey: "milestones"
            Loader {
                anchors.fill: parent
                active: itemMilestones.opacity > 0.001
                sourceComponent: Component {
                    DesktopMilestonesWidget {
                        anchors.fill: parent
                        isLive: itemMilestones.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // Goals: quote of the day
        GridWidgetWrapper {
            id: itemQuote
            overlay: desktopWindow
            widgetKey: "quote"
            Loader {
                anchors.fill: parent
                active: itemQuote.opacity > 0.001
                sourceComponent: Component {
                    DesktopQuoteWidget {
                        anchors.fill: parent
                        isLive: itemQuote.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 16c. Today's Agenda / Next Up
        GridWidgetWrapper {
            id: itemAgenda
            overlay: desktopWindow
            widgetKey: "agenda"
            Loader {
                anchors.fill: parent
                active: itemAgenda.opacity > 0.001
                sourceComponent: Component {
                    DesktopAgendaWidget {
                        anchors.fill: parent
                        isLive: itemAgenda.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 17. Avengers: Doomsday Premiere Countdown
        GridWidgetWrapper {
            id: itemDoomsday
            overlay: desktopWindow
            widgetKey: "doomsday"
            Loader {
                anchors.fill: parent
                active: itemDoomsday.opacity > 0.001
                sourceComponent: Component {
                    DesktopDoomsdayWidget {
                        anchors.fill: parent
                        isLive: itemDoomsday.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 18. NSQK: Mosca Tour Concert Countdown
        GridWidgetWrapper {
            id: itemNsqk
            overlay: desktopWindow
            widgetKey: "nsqk"
            Loader {
                anchors.fill: parent
                active: itemNsqk.opacity > 0.001
                sourceComponent: Component {
                    DesktopNsqkWidget {
                        anchors.fill: parent
                        isLive: itemNsqk.isLive
                    }
                }
            }
        }

        // 18b. Spider-Man: Beyond the Spider-Verse Countdown
        GridWidgetWrapper {
            id: itemSpiderVerse
            overlay: desktopWindow
            widgetKey: "spiderverse"
            Loader {
                anchors.fill: parent
                active: itemSpiderVerse.opacity > 0.001
                sourceComponent: Component {
                    DesktopSpiderVerseWidget {
                        anchors.fill: parent
                        isLive: itemSpiderVerse.isLive
                        mediaHype: desktopWindow.spiderVerseMediaPlaying
                    }
                }
            }
        }

        // 18c. Your Friendly Neighborhood Spider-Man Season 2 Countdown
        GridWidgetWrapper {
            id: itemFriendlySpidey
            overlay: desktopWindow
            widgetKey: "friendly_spidey"
            Loader {
                anchors.fill: parent
                active: itemFriendlySpidey.opacity > 0.001
                sourceComponent: Component {
                    DesktopFriendlySpideyWidget {
                        anchors.fill: parent
                        isLive: itemFriendlySpidey.isLive
                    }
                }
            }
        }

        // 18d. Avengers: Secret Wars Countdown
        GridWidgetWrapper {
            id: itemSecretWars
            overlay: desktopWindow
            widgetKey: "secretwars"
            Loader {
                anchors.fill: parent
                active: itemSecretWars.opacity > 0.001
                sourceComponent: Component {
                    DesktopSecretWarsWidget {
                        anchors.fill: parent
                        isLive: itemSecretWars.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 18e. Marvel Rivals: Doctor Doom Release Countdown
        GridWidgetWrapper {
            id: itemRivalsDoom
            overlay: desktopWindow
            widgetKey: "rivalsdoom"
            Loader {
                anchors.fill: parent
                active: itemRivalsDoom.opacity > 0.001
                sourceComponent: Component {
                    DesktopRivalsDoomWidget {
                        anchors.fill: parent
                        isLive: itemRivalsDoom.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 19. AI Agents Live Monitor
        GridWidgetWrapper {
            id: itemAgents
            overlay: desktopWindow
            widgetKey: "agents"
            Loader {
                anchors.fill: parent
                active: itemAgents.opacity > 0.001
                sourceComponent: Component {
                    DesktopAgentWidget {
                        anchors.fill: parent
                        isLive: itemAgents.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 19b. AI usage quota pools
        GridWidgetWrapper {
            id: itemDeckQuota
            overlay: desktopWindow
            widgetKey: "deck_quota"
            Loader {
                anchors.fill: parent
                active: itemDeckQuota.opacity > 0.001
                sourceComponent: Component {
                    DesktopDeckQuotaWidget {
                        anchors.fill: parent
                        isLive: itemDeckQuota.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 20. GitHub Pull Requests & Notifications Hub
        GridWidgetWrapper {
            id: itemGithubPrs
            overlay: desktopWindow
            widgetKey: "github_prs"
            Loader {
                anchors.fill: parent
                active: itemGithubPrs.opacity > 0.001
                sourceComponent: Component {
                    DesktopGithubPrWidget {
                        anchors.fill: parent
                        isLive: itemGithubPrs.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 21. Dev Ports & Docker Stack
        GridWidgetWrapper {
            id: itemDevPorts
            overlay: desktopWindow
            widgetKey: "devports"
            Loader {
                anchors.fill: parent
                active: itemDevPorts.opacity > 0.001
                sourceComponent: Component {
                    DesktopDevPortsWidget {
                        anchors.fill: parent
                        isLive: itemDevPorts.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 22. Local Git Repositories Status
        GridWidgetWrapper {
            id: itemGitRepos
            overlay: desktopWindow
            widgetKey: "gitrepos"
            Loader {
                anchors.fill: parent
                active: itemGitRepos.opacity > 0.001
                sourceComponent: Component {
                    DesktopGitWorkspaceWidget {
                        anchors.fill: parent
                        isLive: itemGitRepos.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // GitHub Actions status per local repo
        GridWidgetWrapper {
            id: itemCi
            overlay: desktopWindow
            widgetKey: "ci"
            Loader {
                anchors.fill: parent
                active: itemCi.opacity > 0.001
                sourceComponent: Component {
                    DesktopCiWidget {
                        anchors.fill: parent
                        isLive: itemCi.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // Deployed sites status
        GridWidgetWrapper {
            id: itemDeploys
            overlay: desktopWindow
            widgetKey: "deploys"
            Loader {
                anchors.fill: parent
                active: itemDeploys.opacity > 0.001
                sourceComponent: Component {
                    DesktopDeploysWidget {
                        anchors.fill: parent
                        isLive: itemDeploys.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // System health checks
        GridWidgetWrapper {
            id: itemHealth
            overlay: desktopWindow
            widgetKey: "health"
            Loader {
                anchors.fill: parent
                active: itemHealth.opacity > 0.001
                sourceComponent: Component {
                    DesktopHealthWidget {
                        anchors.fill: parent
                        isLive: itemHealth.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // 23. Desk Setup & 3D Terport TR69N Peripherals Hub
        GridWidgetWrapper {
            id: itemSetup
            overlay: desktopWindow
            widgetKey: "setup"
            Loader {
                anchors.fill: parent
                active: itemSetup.opacity > 0.001
                sourceComponent: Component {
                    DesktopSetupWidget {
                        anchors.fill: parent
                        isLive: itemSetup.isLive
                        widgetTheme: desktopWindow.widgetTheme
                        widgetColorMode: desktopWindow.widgetColorMode
                    }
                }
            }
        }

        // =====================================================================
        // EDIT MODE CONTROLS OVERLAY (z: 1000 - Guaranteed Clickable)
        // =====================================================================
        Item {
            id: editControlsContainer
            anchors.fill: parent
            z: 1000
            visible: opacity > 0.01
            opacity: desktopWindow.showGridGuide ? 1.0 : 0.0
            focus: desktopWindow.showGridGuide
            Behavior on opacity { NumberAnimation { duration: 200 } }

            Keys.onEscapePressed: (event) => {
                desktopWindow.exitEditMode();
                event.accepted = true;
            }

            // Floating Bottom Control Bar (Obsidian Glass Pill)
            Rectangle {
                id: editModeBar
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 22
                height: 40
                width: editBarRow.implicitWidth + 16
                radius: 20
                color: Qt.rgba(0.06, 0.07, 0.10, 0.92)
                border.color: Qt.rgba(255, 255, 255, 0.14)
                border.width: 1
                z: 1000
                scale: desktopWindow.showGridGuide ? 1.0 : 0.94

                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                Row {
                    id: editBarRow
                    anchors.centerIn: parent
                    spacing: 8

                    // Clean Mode Label (no dot)
                    Text {
                        leftPadding: 8
                        rightPadding: 4
                        text: "Edit Mode"
                        color: theme.textSub
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        width: 1
                        height: 16
                        color: Qt.rgba(255, 255, 255, 0.10)
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    // Global Style Switcher (Dynamic vs Retro)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 28
                        width: themeRow.implicitWidth + 6
                        radius: 14
                        color: Qt.rgba(255, 255, 255, 0.06)
                        border.width: 1
                        border.color: Qt.rgba(255, 255, 255, 0.08)

                        Row {
                            id: themeRow
                            anchors.centerIn: parent
                            spacing: 2

                            Repeater {
                                model: [
                                    { "id": "glass", "label": "Glass" },
                                    { "id": "retro", "label": "Retro" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isSel: desktopWindow.widgetTheme === modelData.id
                                    width: tLbl.implicitWidth + 16
                                    height: 22
                                    radius: 11
                                    color: isSel ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.34) : "transparent"
                                    border.width: isSel ? 1 : 0
                                    border.color: isSel ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : "transparent"

                                    Text {
                                        id: tLbl
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: isSel ? "#ffffff" : theme.textMuted
                                        font.family: theme.fontFamily
                                        font.pixelSize: 10
                                        font.weight: isSel ? Font.Bold : Font.Medium
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: desktopWindow.setWidgetTheme(modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    // Global Color Mode Switcher (Dark vs Light for both Glass & Retro)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 28
                        width: colorModeRow.implicitWidth + 6
                        radius: 14
                        color: Qt.rgba(255, 255, 255, 0.06)
                        border.width: 1
                        border.color: Qt.rgba(255, 255, 255, 0.08)

                        Row {
                            id: colorModeRow
                            anchors.centerIn: parent
                            spacing: 2

                            Repeater {
                                model: [
                                    { "id": "dark", "label": "Dark" },
                                    { "id": "light", "label": "Light" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isSel: desktopWindow.widgetColorMode === modelData.id
                                    width: cmLbl.implicitWidth + 16
                                    height: 22
                                    radius: 11
                                    color: isSel ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.34) : "transparent"
                                    border.width: isSel ? 1 : 0
                                    border.color: isSel ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : "transparent"

                                    Text {
                                        id: cmLbl
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: isSel ? "#ffffff" : theme.textMuted
                                        font.family: theme.fontFamily
                                        font.pixelSize: 10
                                        font.weight: isSel ? Font.Bold : Font.Medium
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: desktopWindow.setWidgetColorMode(modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    // Add Widget Button
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 28
                        width: addTxt.implicitWidth + 20
                        radius: 14
                        color: desktopWindow.showAddGallery
                            ? Qt.rgba(255, 255, 255, 0.16)
                            : (addHover.containsMouse ? Qt.rgba(255, 255, 255, 0.12) : Qt.rgba(255, 255, 255, 0.06))

                        Behavior on color { ColorAnimation { duration: 140 } }

                        Row {
                            id: addTxt
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: desktopWindow.showAddGallery ? "󰅖" : "󰐕"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                color: desktopWindow.showAddGallery ? theme.text : (theme.blueLight != "" ? theme.blueLight : theme.blue)
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: desktopWindow.showAddGallery ? "Close" : "Add Widget"
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: addHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: desktopWindow.showAddGallery = !desktopWindow.showAddGallery
                        }
                    }

                    // Done Button (uses dynamic theme accent)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 28
                        width: doneTxt.implicitWidth + 24
                        radius: 14
                        color: doneHover.containsMouse
                            ? Qt.lighter(theme.blue, 1.15)
                            : theme.blue

                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            id: doneTxt
                            anchors.centerIn: parent
                            text: "Done"
                            color: (0.299 * theme.blue.r + 0.587 * theme.blue.g + 0.114 * theme.blue.b) > 0.70 ? "#0a0d14" : "#ffffff"
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: doneHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: desktopWindow.exitEditMode()
                        }
                    }
                }
            }

            // Apple Sonoma Add Widget Gallery Drawer
            Rectangle {
                id: addGallery
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: editModeBar.top
                anchors.bottomMargin: 14
                width: 680
                height: galleryCol.implicitHeight + 28
                radius: 18
                color: (isRetro && isLight) ? "#dce4ee" : Qt.rgba(0.06, 0.06, 0.10, 0.98)
                border.color: (isRetro && isLight) ? "#b9c2ce" : theme.borderGlow
                border.width: 1
                z: 1001
                visible: opacity > 0.01
                opacity: (desktopWindow.showGridGuide && desktopWindow.showAddGallery) ? 1.0 : 0.0
                scale: (desktopWindow.showGridGuide && desktopWindow.showAddGallery) ? 1.0 : 0.92

                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                readonly property bool isRetro: desktopWindow.widgetTheme === "retro"
                readonly property bool isLight: desktopWindow.widgetColorMode === "light"

                readonly property var galleryTypes: [
                    { "key": "clock",     "name": "Clock",        "icon": "󰥔", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "battery",   "name": "Battery",      "icon": "󱐋", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "calendar",  "name": "Calendar",     "icon": "󰸗", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "weather",   "name": "Weather",      "icon": "󰖐", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "screentime", "name": "Screen Time",  "icon": "󱑎", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "media",     "name": "Now Playing",  "icon": "󰎈", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "reminders",  "name": "Reminders",    "icon": "󰝖", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "notes",      "name": "Quick Notes",  "icon": "󰈔", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "f1",        "name": "Formula 1",    "icon": "󰈼", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "nba",       "name": "NBA Hub",      "icon": "󰠆", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "github",     "name": "GitHub Wall",  "icon": "󰊤", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "github_prs", "name": "GitHub Inbox", "icon": "󰓂", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "gitrepos",   "name": "Git Repos",    "icon": "󰊢", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "ci",         "name": "CI/CD",        "icon": "󰄬", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "deploys",    "name": "Deploys",      "icon": "󰖟", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "health",     "name": "System Health", "icon": "󰓙", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "devports",   "name": "Dev Ports",    "icon": "󰒍", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "leetcode",   "name": "LeetCode",     "icon": "󰅩", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "agenda",    "name": "Today Agenda", "icon": "󰃰", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "habits",    "name": "Habits",       "icon": "󰄲", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "workouts",  "name": "Workouts",     "icon": "󰇦", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "evening",   "name": "Wind Down",    "icon": "󰖔", "span": "2x2", "c": 2, "r": 2 },
                    { "key": "blocks",    "name": "Time Blocks",  "icon": "󰥔", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "savings",   "name": "Savings",      "icon": "󰇁", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "macros",    "name": "Macros",       "icon": "󰉚", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "milestones", "name": "Milestones",   "icon": "󰓕", "span": "2x2", "c": 2, "r": 2 },
                    { "key": "quote",     "name": "Daily Quote",  "icon": "󰝗", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "agents",    "name": "AI Agents",    "icon": "󰚩", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "deck_quota", "name": "AI Usage",     "icon": "󰓅", "span": "1x1", "c": 1, "r": 1 },
                    { "key": "doomsday",        "name": "Doomsday",          "icon": "󰚌", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "nsqk",            "name": "NSQK Tour",         "icon": "󰔘", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "spiderverse",     "name": "Spider-Verse",      "icon": "󰯊", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "friendly_spidey", "name": "Spidey S2",         "icon": "󱇪", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "secretwars",      "name": "Secret Wars",       "icon": "󰚌", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "rivalsdoom",      "name": "Rivals Doom",       "icon": "󰊴", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "setup",     "name": "Desk Setup",   "icon": "󰌌", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "stocks",    "name": "Markets",      "icon": "󰄪", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "technews",  "name": "Tech & QRO",   "icon": "󰈮", "span": "2x1", "c": 2, "r": 1 },
                    { "key": "photo",     "name": "Photos",       "icon": "󰄀", "span": "2x2", "c": 2, "r": 2, "multi": true }
                ]

                readonly property var activeByWs: {
                    let m = desktopWindow.gridMap || {};
                    let groups = {};
                    let add = (def, key) => {
                        let ws = m[key].workspace !== undefined ? m[key].workspace : 1;
                        if (!groups[ws]) groups[ws] = [];
                        groups[ws].push(Object.assign({}, def, { "key": key, "active": true }));
                    };
                    let photoDef = galleryTypes.find(t => t.multi);
                    for (let t of galleryTypes) {
                        if (!t.multi && m[t.key]) add(t, t.key);
                    }
                    let photos = Object.keys(m).filter(k => desktopWindow.isPhotoWidgetKey(k, m[k]));
                    photos.sort((a, b) => a.localeCompare(b, undefined, { numeric: true }));
                    for (let k of photos) {
                        add(Object.assign({}, photoDef, { "name": "Photo " + (k.replace(/^photo/, "") || "1"), "multi": false }), k);
                    }
                    return Object.keys(groups).map(Number).sort((a, b) => a - b).map(ws => ({ "ws": ws, "items": groups[ws] }));
                }
                readonly property var availableTypes: galleryTypes.filter(t => t.multi || !(desktopWindow.gridMap && desktopWindow.gridMap[t.key]))
                readonly property int activeCount: activeByWs.reduce((n, g) => n + g.items.length, 0)

                // iOS 6 skeuomorphic app-icon faces: [top, bottom, glyph]
                function faceFor(key) {
                    let m = {
                        "clock":     ["#5a5a5e", "#1c1c1e", "#ffffff"],
                        "battery":   ["#4cd964", "#1d8a38", "#ffffff"],
                        "calendar":  ["#f8f9fa", "#d5dbe3", "#d23f31"],
                        "weather":   ["#5bc6f5", "#1e7fe8", "#ffffff"],
                        "screentime":["#a76bf5", "#6d28d9", "#ffffff"],
                        "media":     ["#f7a13d", "#d65a12", "#ffffff"],
                        "reminders": ["#fbfbfb", "#dfe3e8", "#3a3a3c"],
                        "notes":     ["#f7e26b", "#ddb311", "#7c5e10"],
                        "f1":        ["#ff5f57", "#c01616", "#ffffff"],
                        "nba":       ["#4a7de2", "#1f3d9c", "#ffffff"],
                        "github":    ["#57606a", "#24292f", "#ffffff"],
                        "github_prs":["#4d5a80", "#2b3245", "#ffffff"],
                        "gitrepos":  ["#f26a4d", "#b02815", "#ffffff"],
                        "ci":        ["#34c759", "#1f8a3b", "#ffffff"],
                        "deploys":   ["#5ac8fa", "#0a6fb8", "#ffffff"],
                        "health":    ["#ff6482", "#c01848", "#ffffff"],
                        "devports":  ["#30b0c7", "#0e7490", "#ffffff"],
                        "leetcode":  ["#ffa116", "#cc6f00", "#ffffff"],
                        "agenda":    ["#6366f1", "#3730a3", "#ffffff"],
                        "habits":    ["#5b81b3", "#324f85", "#ffffff"],
                        "workouts":  ["#a3e635", "#3f6212", "#ffffff"],
                        "evening":   ["#fbbf6b", "#b45309", "#ffffff"],
                        "blocks":    ["#fde047", "#a16207", "#ffffff"],
                        "savings":   ["#34d399", "#047857", "#ffffff"],
                        "macros":    ["#f0994a", "#a85c14", "#ffffff"],
                        "milestones":["#fbbf24", "#c2410c", "#fef3c7"],
                        "quote":     ["#fbfbfb", "#dfe3e8", "#3a3a3c"],
                        "agents":    ["#a78bfa", "#5b21b6", "#ffffff"],
                        "deck_quota":["#67e8f9", "#0e7490", "#ffffff"],
                        "doomsday":  ["#7f1d1d", "#3f0a0a", "#ffffff"],
                        "nsqk":      ["#f472b6", "#a1104f", "#ffffff"],
                        "spiderverse":   ["#ef4444", "#7f1d1d", "#ffffff"],
                        "friendly_spidey":["#3b82f6", "#1e3a8a", "#ffffff"],
                        "secretwars": ["#f8fafc", "#94a3b8", "#ffffff"],
                        "rivalsdoom": ["#3ee6dc", "#065f46", "#ffffff"],
                        "setup":     ["#8e8e93", "#43434a", "#ffffff"],
                        "stocks":    ["#22c55e", "#116932", "#ffffff"],
                        "technews":  ["#64748b", "#2c3e50", "#ffffff"],
                        "photo":     ["#fbfbfb", "#dde2e8", "#3a86ff"]
                    };
                    return m[key] || ["#64748b", "#334155", "#ffffff"];
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: (mouse) => mouse.accepted = true
                }

                Column {
                    id: galleryCol
                    anchors.centerIn: parent
                    width: parent.width - 28
                    spacing: 12

                    // Header
                    Item {
                        width: parent.width
                        height: 22

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Text {
                                id: galleryTitle
                                text: "Widgets"
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }

                            Text {
                                anchors.baseline: galleryTitle.baseline
                                text: addGallery.activeCount + " on the desktop"
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 12
                            }
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 22
                            height: 22
                            radius: 11
                            color: closeGalHover.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                color: closeGalHover.containsMouse ? "#ffffff" : theme.textDim
                            }

                            MouseArea {
                                id: closeGalHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: desktopWindow.showAddGallery = false
                            }
                        }
                    }

                    Flickable {
                        width: parent.width
                        // 62 = panel margins (28) + header (22) + spacing (12)
                        height: Math.min(sectionsCol.implicitHeight, desktopWindow.height - 140 - 62)
                        contentWidth: width
                        contentHeight: sectionsCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: sectionsCol
                            width: parent.width
                            spacing: 12

                            // One section per occupied workspace, then "Available" (ws 0)
                            Repeater {
                                model: addGallery.activeByWs.concat([{ "ws": 0, "items": addGallery.availableTypes }])

                                delegate: Column {
                                    id: section
                                    required property var modelData
                                    width: sectionsCol.width
                                    spacing: 8

                                    Item {
                                        width: parent.width
                                        height: 22

                                        Row {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 8

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: section.modelData.ws ? "Workspace " + section.modelData.ws : "Available"
                                                color: theme.textMuted
                                                font.family: theme.fontFamily
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                            }

                                            Rectangle {
                                                visible: section.modelData.ws === desktopWindow.currentWorkspaceId
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: onScreenTxt.implicitWidth + 14
                                                height: 16
                                                radius: 8
                                                color: addGallery.isRetro ? "#3b6db3" : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.22)
                                                border.width: 1
                                                border.color: addGallery.isRetro ? "#284c80" : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.55)

                                                Gradient {
                                                    id: onScreenGloss
                                                    GradientStop { position: 0.0; color: "#6f9bd6" }
                                                    GradientStop { position: 1.0; color: "#3b6db3" }
                                                }

                                                // Gradient in its own item: clearing a gradient on a translucent Rectangle leaves a hole after a live theme switch
                                                Rectangle {
                                                    visible: addGallery.isRetro
                                                    anchors.fill: parent
                                                    radius: parent.radius
                                                    gradient: onScreenGloss
                                                    border.width: parent.border.width
                                                    border.color: parent.border.color
                                                }

                                                Text {
                                                    id: onScreenTxt
                                                    anchors.centerIn: parent
                                                    text: "On screen"
                                                    color: addGallery.isRetro ? "#ffffff" : theme.text
                                                    font.family: theme.fontFamily
                                                    font.pixelSize: 9
                                                    font.weight: Font.DemiBold
                                                }
                                            }
                                        }

                                        Text {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: section.modelData.items.length + (section.modelData.items.length === 1 ? " widget" : " widgets")
                                            color: theme.textDim
                                            font.family: theme.fontFamily
                                            font.pixelSize: 11
                                        }
                                    }

                                    Grid {
                                        columns: 4
                                        spacing: 8
                                        width: parent.width

                                        Repeater {
                                            model: section.modelData.items

                                            delegate: Rectangle {
                                                id: card
                                                required property var modelData
                                                readonly property bool isMulti: !!modelData.multi
                                                readonly property bool isActive: !!modelData.active
                                                readonly property bool hovered: cardHover.containsMouse
                                                readonly property bool removing: isActive && hovered
                                                readonly property bool dimmed: !isActive && !hovered
                                                readonly property var face: addGallery.faceFor(isActive && modelData.key.startsWith("photo") ? "photo" : modelData.key)
                                                width: (galleryCol.width - 24) / 4
                                                height: addGallery.isRetro ? 74 : 64
                                                radius: 10
                                                border.width: 1
                                                color: {
                                                    let light = addGallery.isLight;
                                                    if (removing) return addGallery.isRetro ? (light ? "#fde8e8" : "#2a1418") : Qt.rgba(theme.red.r, theme.red.g, theme.red.b, 0.14);
                                                    if (!addGallery.isRetro) return isActive ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.16) : (hovered ? theme.surfaceHover : theme.surface);
                                                    if (isActive) return light ? "#ffffff" : "#151e2b";
                                                    if (hovered) return light ? "#ffffff" : "#141d29";
                                                    return light ? "#eef2f8" : "#0c1219";
                                                }
                                                border.color: {
                                                    let light = addGallery.isLight;
                                                    if (removing) return theme.red;
                                                    if (!addGallery.isRetro) return isActive ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.55) : (hovered ? theme.border : theme.borderSubtle);
                                                    if (isActive) return light ? "#4c70a1" : "#3b6db3";
                                                    if (hovered) return "#3d5a78";
                                                    return light ? "#b9c2ce" : "#23303f";
                                                }

                                                Column {
                                                    anchors.centerIn: parent
                                                    spacing: addGallery.isRetro ? 2 : 4

                                                    // iOS 6 skeuomorphic app icon (retro only)
                                                    Item {
                                                        visible: addGallery.isRetro
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        width: 34
                                                        height: 34
                                                        opacity: card.dimmed ? 0.35 : 1.0

                                                        Rectangle {
                                                            anchors.fill: parent
                                                            anchors.topMargin: 2
                                                            radius: 9
                                                            color: Qt.rgba(0, 0, 0, 0.4)
                                                        }

                                                        Rectangle {
                                                            anchors.fill: parent
                                                            radius: 9
                                                            border.color: Qt.rgba(0, 0, 0, 0.5)
                                                            border.width: 1
                                                            gradient: Gradient {
                                                                GradientStop { position: 0.0; color: card.face[0] }
                                                                GradientStop { position: 1.0; color: card.face[1] }
                                                            }
                                                        }

                                                        Rectangle {
                                                            anchors.top: parent.top
                                                            anchors.left: parent.left
                                                            anchors.right: parent.right
                                                            anchors.margins: 1
                                                            height: Math.round(parent.height * 0.5)
                                                            radius: 9
                                                            gradient: Gradient {
                                                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.55) }
                                                                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.08) }
                                                            }
                                                        }

                                                        Text {
                                                            anchors.centerIn: parent
                                                            anchors.verticalCenterOffset: 1
                                                            text: card.modelData.icon
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 17
                                                            color: card.face[2]
                                                            style: Text.Raised
                                                            styleColor: Qt.rgba(0, 0, 0, 0.45)
                                                        }
                                                    }

                                                    Row {
                                                        visible: !addGallery.isRetro
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        spacing: 6
                                                        opacity: card.dimmed ? 0.6 : 1.0
                                                        Text {
                                                            text: card.modelData.icon
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 14
                                                            color: card.isActive ? theme.blueLight : theme.textMuted
                                                            anchors.verticalCenter: parent.verticalCenter
                                                        }
                                                        Text {
                                                            text: card.modelData.name
                                                            color: card.isActive ? theme.text : theme.textMuted
                                                            font.family: theme.fontFamily
                                                            font.pixelSize: 11
                                                            font.weight: Font.DemiBold
                                                            anchors.verticalCenter: parent.verticalCenter
                                                        }
                                                    }

                                                    Text {
                                                        visible: addGallery.isRetro
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: card.modelData.name
                                                        color: card.dimmed
                                                            ? (addGallery.isLight ? "#4c566c" : "#8fa3b8")
                                                            : (addGallery.isLight ? "#0f172a" : "#e8eef5")
                                                        font.family: theme.fontFamily
                                                        font.pixelSize: 11
                                                        font.weight: Font.DemiBold
                                                    }

                                                    Text {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: {
                                                            if (card.isActive) {
                                                                if (card.hovered) return "Remove";
                                                                let g = desktopWindow.gridMap ? desktopWindow.gridMap[card.modelData.key] : null;
                                                                return g ? (g.colSpan || 1) + "x" + (g.rowSpan || 1) : card.modelData.span;
                                                            }
                                                            if (card.hovered) return "Add to workspace " + desktopWindow.currentWorkspaceId;
                                                            if (card.isMulti) return (photoKeysModel.count > 0 ? "Add another \u00b7 " : "Add \u00b7 ") + card.modelData.span;
                                                            return "Add · " + card.modelData.span;
                                                        }
                                                        color: {
                                                            if (card.removing) return theme.red;
                                                            let lightCard = addGallery.isRetro && addGallery.isLight;
                                                            if (card.isActive) return addGallery.isRetro ? (lightCard ? "#4c566c" : "#8fa3b8") : theme.textMuted;
                                                            if (card.hovered) return lightCard ? "#0f172a" : theme.text;
                                                            return lightCard ? "#4c566c" : theme.textDim;
                                                        }
                                                        font.family: theme.fontFamily
                                                        font.pixelSize: 10
                                                        font.weight: Font.Medium
                                                    }
                                                }

                                                MouseArea {
                                                    id: cardHover
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (card.isMulti) {
                                                            desktopWindow.addNewPhotoWidget();
                                                        } else if (!card.isActive) {
                                                            desktopWindow.addWidgetKey(card.modelData.key, card.modelData.key, card.modelData.c, card.modelData.r);
                                                        } else {
                                                            // Reassigning gridMap destroys this delegate, so hold the window
                                                            const win = desktopWindow;
                                                            let m = Object.assign({}, win.gridMap);
                                                            delete m[card.modelData.key];
                                                            win.gridMap = m;
                                                            win.savePositions();
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
