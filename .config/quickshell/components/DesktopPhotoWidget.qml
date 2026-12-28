import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "../theme"

Item {
    id: root
    Theme { id: theme; isLight: root.isLight }

    required property string widgetId

    implicitWidth: 216
    implicitHeight: 207

    readonly property real radius: 20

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

    property string albumName: "Photos"
    property string currentPhoto: ""
    property string photoSubfolder: ""
    property string photoFilename: ""
    property int totalPhotos: 0
    property int currentIndex: 0
    property string mode: "folders"
    property var activeFolders: []
    property string folderPath: ""
    property bool isHovered: false
    property bool selectorOpen: false
    property var availableAlbums: []
    property int hiddenCount: 0
    property bool menuOpen: false
    property real menuX: 0
    property real menuY: 0

    property string widgetTheme: "glass"
    property string widgetColorMode: "dark"
    readonly property bool isRetro: widgetTheme === "retro"
    readonly property bool isLight: widgetColorMode === "light"

    // Customization & Usability Options
    property bool recursive: true
    property bool isLive: (parent && parent.isLive !== undefined) ? parent.isLive : true
    property bool shuffle: true
    property int intervalSecs: 30
    property int lastActiveInterval: 30
    property string fitMode: "crop" // "crop" (PreserveAspectCrop) or "fit" (PreserveAspectFit)
    property string albumSearchText: ""
    property bool multiSelectMode: true
    property int activeTab: 0 // 0 = Albums, 1 = Playback
    readonly property bool isPaused: intervalSecs <= 0

    // Optional Apple Photos Memory Caption (e.g. "Mascotas" / "2005")
    property bool showCaption: false
    property string captionTitle: ""
    property string captionSubtitle: ""
    readonly property string captionCachePath: Quickshell.env("HOME") + "/.cache/quickshell-photo-caption-" + root.widgetId + ".json"

    Process {
        id: loadCaptionProc
        command: ["cat", root.captionCachePath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    if (d.show !== undefined) root.showCaption = !!d.show;
                    if (d.title !== undefined) root.captionTitle = String(d.title);
                    if (d.subtitle !== undefined) root.captionSubtitle = String(d.subtitle);
                } catch (e) {}
            }
        }
    }

    function saveCaption() {
        let payload = JSON.stringify({
            "show": root.showCaption,
            "title": root.captionTitle,
            "subtitle": root.captionSubtitle
        });
        let escaped = payload.replace(/'/g, "'\\''");
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.cache && printf '%s' '" + escaped + "' > '" + root.captionCachePath + "'"]);
    }

    function currentPhotoRaw() {
        return (root.currentPhoto || "").replace(/^file:\/\//, "");
    }

    function getFilteredAlbums() {
        let list = root.availableAlbums || [];
        let q = root.albumSearchText.trim().toLowerCase();
        if (!q) return list;
        return list.filter(a => {
            let n = (a.name || "").toLowerCase();
            let s = (a.shortName || "").toLowerCase();
            return n.indexOf(q) !== -1 || s.indexOf(q) !== -1;
        });
    }

    // Smooth Crossfade State
    property string activePhoto: ""
    property bool useImageA: true

    onSelectorOpenChanged: {
        if (root.selectorOpen) {
            root.menuOpen = false;
            singleClickTimer.stop();
            if (!loadAlbumsListProc.running) loadAlbumsListProc.running = true;
            // Preserve current photo if already loaded instead of randomizing a new one
            if (root.currentPhotoRaw() === "" && !loadAlbumProc.running) {
                loadAlbumProc.running = true;
            }
        } else {
            capTitleInput.focus = false;
            capSubInput.focus = false;
            if (root.wrapper && root.wrapper.overlay && root.wrapper.overlay.requestsKeyboardFocus !== undefined) {
                root.wrapper.overlay.requestsKeyboardFocus = false;
            }
        }
    }

    onIsLiveChanged: {
        if (!root.isLive) root.menuOpen = false;
    }

    function applyWidgetState(d) {
        if (!d || typeof d !== "object") return;
        if (d.album_name !== undefined) root.albumName = d.album_name;
        if (d.current_photo !== undefined) {
            let p = d.current_photo;
            root.currentPhoto = p ? "file://" + p : "";
        }
        if (d.total !== undefined) root.totalPhotos = d.total;
        if (d.current_index !== undefined) root.currentIndex = d.current_index;
        if (d.mode !== undefined) root.mode = d.mode;
        if (d.folders !== undefined) root.activeFolders = d.folders;
        if (d.folder !== undefined) root.folderPath = d.folder;
        if (d.recursive !== undefined) root.recursive = d.recursive;
        if (d.shuffle !== undefined) root.shuffle = d.shuffle;
        if (d.interval !== undefined) {
            root.intervalSecs = d.interval;
            if (d.interval > 0) root.lastActiveInterval = d.interval;
        }
        if (d.fit_mode !== undefined) root.fitMode = d.fit_mode;
        if (d.photo_subfolder !== undefined) root.photoSubfolder = d.photo_subfolder;
        if (d.photo_filename !== undefined) root.photoFilename = d.photo_filename;
        if (d.hidden_count !== undefined) root.hiddenCount = d.hidden_count;
    }

    onCurrentPhotoChanged: {
        let p = root.currentPhoto;
        if (!p) {
            root.activePhoto = "";
            imgA.source = "";
            imgB.source = "";
            return;
        }
        if (!root.activePhoto) {
            root.activePhoto = p;
            imgA.source = p;
            root.useImageA = true;
            return;
        }
        if (p === root.activePhoto) return;

        root.activePhoto = p;
        if (root.useImageA) {
            imgB.source = p;
            root.useImageA = false;
        } else {
            imgA.source = p;
            root.useImageA = true;
        }
    }

    // Read album state
    Process {
        id: loadAlbumProc
        command: ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-get", root.widgetId]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.applyWidgetState(d);
                } catch(e) {}
            }
        }
    }

    // Read albums list for quick selection
    Process {
        id: loadAlbumsListProc
        command: ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "albums-list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let list = JSON.parse(txt);
                    if (Array.isArray(list)) root.availableAlbums = list;
                } catch(e) {}
            }
        }
    }

    // Dedicated process for choosing album folder
    Process {
        id: pickAlbumProc
        command: ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-pick-album", root.widgetId]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.applyWidgetState(d);
                } catch(e) {}
            }
        }
        onExited: (code, status) => {
            loadAlbumsListProc.running = true;
        }
    }

    // Dedicated process for picking multiple photos
    Process {
        id: pickFilesProc
        command: ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-pick-files", root.widgetId]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.applyWidgetState(d);
                } catch(e) {}
            }
        }
    }

    // Dedicated process for opening Dolphin
    Process {
        id: dolphinProc
        command: ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-open-dolphin", root.widgetId]
    }

    // Dedicated process for next photo
    Process {
        id: nextPhotoProc
        command: ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-next", root.widgetId]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.applyWidgetState(d);
                } catch(e) {}
            }
        }
    }

    // Dedicated process for prev photo
    Process {
        id: prevPhotoProc
        command: ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-prev", root.widgetId]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.applyWidgetState(d);
                } catch(e) {}
            }
        }
    }

    Process {
        id: hideProc
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.applyWidgetState(d);
                } catch(e) {}
            }
        }
    }

    // Dedicated process for setting album folder directly
    Process {
        id: setFolderProc
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.applyWidgetState(d);
                } catch(e) {}
            }
        }
    }

    // Dedicated process for toggling album in multi-selection
    Process {
        id: toggleAlbumProc
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.applyWidgetState(d);
                } catch(e) {}
            }
        }
    }

    // Dedicated process for toggling recursive mode
    Process {
        id: toggleRecursiveProc
        command: ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-toggle-recursive", root.widgetId]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.applyWidgetState(d);
                } catch(e) {}
            }
        }
    }

    // Dedicated process for toggling shuffle mode
    Process {
        id: toggleShuffleProc
        command: ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-toggle-shuffle", root.widgetId]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.applyWidgetState(d);
                } catch(e) {}
            }
        }
    }

    // Dedicated process for fit mode
    Process {
        id: setFitProc
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.applyWidgetState(d);
                } catch(e) {}
            }
        }
    }

    // Dedicated process for interval
    Process {
        id: setIntervalProc
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.applyWidgetState(d);
                } catch(e) {}
            }
        }
    }

    function openAlbumPicker() {
        if (!pickAlbumProc.running) pickAlbumProc.running = true;
    }

    function openFilesPicker() {
        if (!pickFilesProc.running) pickFilesProc.running = true;
    }

    function openDolphin() {
        if (!dolphinProc.running) dolphinProc.running = true;
    }

    function nextPhoto() {
        if (!nextPhotoProc.running) {
            let cur = (root.currentPhoto || "").replace(/^file:\/\//, "");
            nextPhotoProc.command = ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-next", root.widgetId, cur];
            nextPhotoProc.running = true;
        }
    }

    function prevPhoto() {
        if (!prevPhotoProc.running) {
            let cur = (root.currentPhoto || "").replace(/^file:\/\//, "");
            prevPhotoProc.command = ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-prev", root.widgetId, cur];
            prevPhotoProc.running = true;
        }
    }

    function runHideCommand(args) {
        root.menuOpen = false;
        if (hideProc.running) return;
        hideProc.command = ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py")].concat(args);
        hideProc.running = true;
    }

    function hideCurrentPhoto() {
        if (root.currentPhotoRaw() !== "") root.runHideCommand(["photos-hide", root.widgetId, root.currentPhotoRaw()]);
    }

    function unhideLast() {
        root.runHideCommand(["photos-unhide-last", root.widgetId]);
    }

    function unhideAll() {
        root.runHideCommand(["photos-unhide-all", root.widgetId, root.currentPhotoRaw()]);
    }

    function setFolder(fPath) {
        setFolderProc.command = ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-set-folder", root.widgetId, fPath];
        setFolderProc.running = true;
    }

    function toggleAlbum(fPath) {
        toggleAlbumProc.command = ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-toggle-album", root.widgetId, fPath];
        toggleAlbumProc.running = true;
    }

    function toggleRecursive() {
        if (!toggleRecursiveProc.running) {
            toggleRecursiveProc.command = ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-toggle-recursive", root.widgetId, root.currentPhotoRaw()];
            toggleRecursiveProc.running = true;
        }
    }

    function toggleShuffle() {
        if (!toggleShuffleProc.running) {
            toggleShuffleProc.command = ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-toggle-shuffle", root.widgetId, root.currentPhotoRaw()];
            toggleShuffleProc.running = true;
        }
    }

    function setFit(mode) {
        root.fitMode = mode;
        setFitProc.command = ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-set-fit", root.widgetId, mode, root.currentPhotoRaw()];
        setFitProc.running = true;
    }

    function setIntervalSec(sec) {
        if (sec > 0) root.lastActiveInterval = sec;
        root.intervalSecs = sec;
        setIntervalProc.command = ["python3", Quickshell.shellPath("scripts/desktop-widgets-helper.py"), "photos-set-interval", root.widgetId, sec.toString(), root.currentPhotoRaw()];
        setIntervalProc.running = true;
    }

    function togglePause() {
        if (root.isPaused) {
            root.setIntervalSec(root.lastActiveInterval > 0 ? root.lastActiveInterval : 30);
        } else {
            root.setIntervalSec(0);
        }
    }

    function setWidgetSize(cspan, rspan) {
        if (root.wrapper && root.wrapper.applyResize) {
            root.wrapper.applyResize(cspan, rspan);
        }
    }

    // Auto rotate every N seconds with subtle light animation (only when live and mounted)
    Timer {
        id: autoRotateTimer
        interval: Math.max(5000, root.intervalSecs * 1000)
        repeat: true
        running: root.isLive && root.totalPhotos > 1 && !root.selectorOpen && !root.menuOpen && root.intervalSecs > 0
        onTriggered: root.nextPhoto()
    }

    // =========================================================================
    // Photo Display with OpacityMask (Exact rounded corners matching all widgets)
    // =========================================================================
    Item {
        id: photoContainer
        anchors.fill: parent

        // Muted Warm Vintage Polaroid Frame (softer contrast on dark desktop, not black)
        Rectangle {
            visible: root.isRetro
            anchors.fill: parent
            radius: 6
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.isLight ? "#faf7f0" : "#4a4640" }
                GradientStop { position: 0.65; color: root.isLight ? "#f2ede2" : "#3f3b36" }
                GradientStop { position: 1.0; color: root.isLight ? "#e8e1d3" : "#33302b" }
            }
            border.width: 1
            border.color: root.isLight ? "#cfc6b4" : "#5c574f"

            // Subtle top-left paper highlight
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: 5
                color: "transparent"
                border.width: 1
                border.color: root.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.14)
            }
        }

        // Main photo display container with clean rounded corner layer mask
        Item {
            id: photoSourceItem
            anchors.fill: parent
            anchors.topMargin: root.isRetro ? 11 : 0
            anchors.leftMargin: root.isRetro ? 11 : 0
            anchors.rightMargin: root.isRetro ? 11 : 0
            anchors.bottomMargin: root.isRetro ? 38 : 0
            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: photoSourceItem.width
                    height: photoSourceItem.height
                    radius: root.isRetro ? 2 : root.radius
                }
            }

            // Obsidian translucent base tint
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0.06, 0.06, 0.09, 0.85)
            }

            // Main sharp photo display (Crop or Fit according to root.fitMode)
            Image {
                id: imgA
                anchors.fill: parent
                fillMode: root.fitMode === "fit" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                horizontalAlignment: Image.AlignHCenter
                verticalAlignment: Image.AlignVCenter
                sourceSize.width: 900
                sourceSize.height: 900
                autoTransform: true
                asynchronous: true
                cache: false
                opacity: (root.useImageA && status === Image.Ready) ? 1.0 : 0.0

                Behavior on opacity {
                    NumberAnimation { duration: 650; easing.type: Easing.InOutQuad }
                }
            }

            Image {
                id: imgB
                anchors.fill: parent
                fillMode: root.fitMode === "fit" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                horizontalAlignment: Image.AlignHCenter
                verticalAlignment: Image.AlignVCenter
                sourceSize.width: 900
                sourceSize.height: 900
                autoTransform: true
                asynchronous: true
                cache: false
                opacity: (!root.useImageA && status === Image.Ready) ? 1.0 : 0.0

                Behavior on opacity {
                    NumberAnimation { duration: 650; easing.type: Easing.InOutQuad }
                }
            }

            // Vintage Film Warm Wash + Inset Print Shadow (Retro only)
            Rectangle {
                visible: root.isRetro
                anchors.fill: parent
                color: Qt.rgba(0.96, 0.78, 0.48, 0.09)
                z: 3
            }

            Rectangle {
                visible: root.isRetro
                anchors.fill: parent
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(0, 0, 0, 0.22)
                z: 3
            }

            // Optional Apple Photos Memory Caption Overlay (Glass mode bottom-left)
            Item {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.min(parent.height * 0.48, 88)
                visible: !root.isRetro && root.showCaption && (root.captionTitle.trim() !== "" || root.captionSubtitle.trim() !== "")
                z: 4

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.72) }
                    }
                }

                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 15
                    anchors.rightMargin: 15
                    anchors.bottomMargin: 13
                    spacing: 1

                    Text {
                        visible: root.captionTitle.trim() !== ""
                        width: parent.width
                        text: root.captionTitle
                        color: "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: Math.max(14, Math.min(20, Math.round(root.width * 0.068)))
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: root.captionSubtitle.trim() !== ""
                        width: parent.width
                        text: root.captionSubtitle
                        color: Qt.rgba(1, 1, 1, 0.88)
                        font.family: theme.fontFamily
                        font.pixelSize: Math.max(10, Math.min(13, Math.round(root.width * 0.044)))
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // Retro Polaroid Bottom Chin Caption (always dark ink on white Polaroid paper)
        Text {
            visible: root.isRetro
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            height: 38
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            text: (root.showCaption && root.captionTitle.trim() !== "") ? root.captionTitle : root.albumName
            color: root.isLight ? "#1e293b" : "#e6e1d6"
            font.family: theme.fontFamily
            font.pixelSize: 13
            font.weight: Font.DemiBold
            font.italic: true
            elide: Text.ElideRight
        }

        // Apple Liquid Glass Border Overlay (Glass only)
        Rectangle {
            visible: !root.isRetro
            anchors.fill: parent
            radius: root.radius
            color: "transparent"
            border.color: Qt.rgba(255, 255, 255, 0.10)
            border.width: 1
        }
    }

    // Empty state placeholder
    Column {
        anchors.centerIn: parent
        spacing: 6
        visible: root.currentPhoto === "" || (imgA.status === Image.Error && imgB.status === Image.Error)

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "󰄀"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 32
            color: theme.textDim
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Click to choose albums"
            color: theme.textMuted
            font.family: theme.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
        }
    }

    // =========================================================================
    // Unified Mouse Handler: Drag & Drop + Double-Click to Open Selector
    // =========================================================================
    Timer {
        id: singleClickTimer
        interval: 230
        repeat: false
        onTriggered: {
            if (!root.selectorOpen) root.nextPhoto();
        }
    }

    MouseArea {
        id: photoMouseArea
        anchors.fill: parent
        hoverEnabled: false
        cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        z: 2

        property real startScreenX: 0
        property real startScreenY: 0
        property bool isDragging: false
        property bool dismissedMenu: false

        onPressed: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                singleClickTimer.stop();
                if (!root.selectorOpen && !isDragging) {
                    root.menuX = mouse.x;
                    root.menuY = mouse.y;
                    root.menuOpen = true;
                }
                return;
            }
            if (mouse.button !== Qt.LeftButton) return;
            let targetParent = (root.wrapper && root.wrapper.parent) ? root.wrapper.parent : root.parent;
            let pt = mapToItem(targetParent, mouse.x, mouse.y);
            startScreenX = pt.x;
            startScreenY = pt.y;
            isDragging = false;
        }

        onPositionChanged: (mouse) => {
            if (!photoMouseArea.pressed || (mouse.buttons & Qt.LeftButton) === 0) {
                if (isDragging) {
                    isDragging = false;
                    if (root.wrapper) root.wrapper.endDrag();
                }
                return;
            }

            let targetParent = (root.wrapper && root.wrapper.parent) ? root.wrapper.parent : root.parent;
            let pt = mapToItem(targetParent, mouse.x, mouse.y);
            let dx = pt.x - startScreenX;
            let dy = pt.y - startScreenY;

            if (!isDragging && Math.hypot(dx, dy) > 4) {
                isDragging = true;
                if (root.wrapper) {
                    root.wrapper.startDrag(mouse.x, mouse.y);
                }
            }
            if (isDragging && root.wrapper) {
                root.wrapper.updateDrag(dx, dy);
            }
        }

        onDoubleClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton) {
                singleClickTimer.stop();
                root.selectorOpen = !root.selectorOpen;
            }
        }

        onReleased: (mouse) => {
            if (mouse.button !== Qt.LeftButton) return;
            dismissedMenu = false;
            if (isDragging) {
                isDragging = false;
                root.menuOpen = false;
                if (root.wrapper) {
                    root.wrapper.endDrag();
                }
            } else if (root.menuOpen) {
                root.menuOpen = false;
                dismissedMenu = true;
            } else {
                // Single click advances photo
                if (!root.selectorOpen) singleClickTimer.restart();
            }
        }

        onCanceled: {
            if (isDragging) {
                isDragging = false;
                if (root.wrapper) root.wrapper.endDrag();
            }
        }

        onClicked: (mouse) => {
            if (mouse.button !== Qt.LeftButton || isDragging || dismissedMenu) return;
            if (!loadAlbumProc.running) loadAlbumProc.running = true;
        }
    }

    // The desktop never sees clicks made outside the photo, so leaving it closes the menu
    HoverHandler {
        id: photoHover
        onHoveredChanged: hovered ? menuLeaveTimer.stop() : menuLeaveTimer.restart()
    }
    Timer {
        id: menuLeaveTimer
        interval: 350
        onTriggered: root.menuOpen = false
    }

    Rectangle {
        id: photoMenu
        z: 6
        width: 176
        height: menuColumn.height + 8
        x: Math.max(8, Math.min(root.width - width - 8, root.menuX))
        y: Math.max(8, Math.min(root.height - height - 8, root.menuY))
        radius: root.isRetro ? 10 : theme.radius
        color: root.isRetro ? (root.isLight ? "#ffffff" : "#151e2b") : Qt.rgba(18/255, 21/255, 32/255, 0.97)
        border.color: root.isRetro ? (root.isLight ? "#b9c2ce" : "#243244") : theme.border
        border.width: 1
        clip: true
        enabled: root.menuOpen
        visible: opacity > 0.01
        opacity: root.menuOpen ? 1 : 0
        scale: root.menuOpen ? 1 : 0.96
        transformOrigin: Item.TopLeft

        Behavior on opacity {
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Column {
            id: menuColumn
            y: 4
            width: parent.width

            Repeater {
                model: [
                    { "label": "Don't show again", "shown": true, "usable": root.currentPhotoRaw() !== "" },
                    { "label": "Restore last hidden", "shown": root.hiddenCount > 0, "usable": true },
                    { "label": "Restore all hidden (" + root.hiddenCount + ")", "shown": root.hiddenCount > 1, "usable": true }
                ]
                delegate: Item {
                    id: menuRow
                    required property var modelData
                    required property int index
                    readonly property int dividerHeight: index === 1 ? 1 : 0
                    width: menuColumn.width
                    height: 32 + dividerHeight
                    visible: modelData.shown

                    Rectangle {
                        width: parent.width
                        height: menuRow.dividerHeight
                        color: root.isRetro ? (root.isLight ? "#e2e6ec" : "#233042") : theme.borderSubtle
                    }

                    Item {
                        y: menuRow.dividerHeight
                        width: parent.width
                        height: 32

                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: root.isRetro ? 1 : 4
                            anchors.rightMargin: root.isRetro ? 1 : 4
                            radius: root.isRetro ? 0 : 6
                            visible: rowMa.containsMouse
                            color: root.isRetro ? (root.isLight ? "#eef2f8" : "#1d293a") : theme.surfaceHover
                        }

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: Text.AlignVCenter
                            text: menuRow.modelData.label
                            color: root.isRetro ? (root.isLight ? "#0f172a" : "#ffffff") : theme.text
                            opacity: menuRow.modelData.usable ? 1 : 0.4
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: rowMa
                            anchors.fill: parent
                            enabled: menuRow.modelData.usable
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (menuRow.index === 0) root.hideCurrentPhoto();
                                else if (menuRow.index === 1) root.unhideLast();
                                else root.unhideAll();
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // Apple Sonoma Quick Switcher & Customizer Sheet
    // =========================================================================
    Rectangle {
        id: selectorSheet
        anchors.fill: parent
        radius: root.radius
        color: Qt.rgba(0.045, 0.048, 0.075, 0.92)
        border.color: Qt.rgba(255, 255, 255, 0.14)
        border.width: 1
        z: 10
        clip: true
        visible: opacity > 0.01
        opacity: root.selectorOpen ? 1.0 : 0.0
        scale: root.selectorOpen ? 1.0 : 0.96

        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onClicked: (mouse) => mouse.accepted = true
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 13
            spacing: 9

            // 1. Clean Header: Album Title + Quick Pause Pill + Close Button
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: 8
                    color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.20)
                    border.color: Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.35)
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰄀"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                        color: theme.blueLight != "" ? theme.blueLight : theme.blue
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: root.albumName + (root.photoSubfolder ? " • " + root.photoSubfolder : "")
                        color: "#ffffff"
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.totalPhotos > 0
                            ? ("Photo " + (root.currentIndex + 1) + " of " + root.totalPhotos + (root.isPaused ? " • Paused" : ""))
                            : "No photos selected"
                        color: root.isPaused ? "#ff9f0a" : theme.textDim
                        font.family: theme.fontFamily
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                }

                // Quick Pause / Play Toggle Pill right in header (never changes current photo!)
                Rectangle {
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: hdrPauseRow.implicitWidth + 14
                    radius: 12
                    color: root.isPaused ? Qt.rgba(255, 159, 10, 0.24) : (hdrPauseMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07))
                    border.color: root.isPaused ? "#ff9f0a" : Qt.rgba(255, 255, 255, 0.14)
                    border.width: 1

                    Row {
                        id: hdrPauseRow
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: root.isPaused ? "󰐊" : "󰏤"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            color: root.isPaused ? "#ff9f0a" : theme.textSub
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: root.isPaused ? "Resume" : "Pause"
                            color: root.isPaused ? "#ffffff" : theme.textSub
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: hdrPauseMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePause()
                    }
                }

                // Close Button
                Rectangle {
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    radius: 12
                    color: closeHover.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.06)
                    border.color: Qt.rgba(255, 255, 255, 0.10)
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        color: closeHover.containsMouse ? "#ffffff" : theme.textDim
                    }

                    MouseArea {
                        id: closeHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectorOpen = false
                    }
                }
            }

            // 2. Apple Sonoma Segmented Tab Control (Albums | Playback)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                radius: 9
                color: Qt.rgba(1, 1, 1, 0.05)
                border.color: Qt.rgba(255, 255, 255, 0.08)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 4

                    Repeater {
                        model: [
                            { "idx": 0, "label": "Albums", "icon": "󰉋" },
                            { "idx": 1, "label": "Playback & Size", "icon": "󰒓" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isAct: root.activeTab === modelData.idx
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 6
                            color: isAct ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.34) : (tabMa.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                            border.color: isAct ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.60) : "transparent"
                            border.width: 1

                            Row {
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    text: modelData.icon
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    color: isAct ? "#ffffff" : theme.textDim
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: modelData.label
                                    color: isAct ? "#ffffff" : theme.textSub
                                    font.family: theme.fontFamily
                                    font.pixelSize: 10
                                    font.weight: isAct ? Font.Bold : Font.Medium
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: tabMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activeTab = modelData.idx
                            }
                        }
                    }
                }
            }

            // =================================================================
            // TAB 0: ALBUMS & SUBFOLDERS (Spacious, searchable pool)
            // =================================================================
            ColumnLayout {
                visible: root.activeTab === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                // Search Bar + Quick Actions Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.06)
                        border.color: filterInput.activeFocus ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : Qt.rgba(255, 255, 255, 0.10)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 7
                            spacing: 6

                            Text {
                                text: "󰍉"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                color: theme.textDim
                            }

                            TextInput {
                                id: filterInput
                                Layout.fillWidth: true
                                color: theme.text
                                font.family: theme.fontFamily
                                font.pixelSize: 10
                                selectByMouse: true
                                clip: true
                                onTextChanged: root.albumSearchText = text

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Search " + root.availableAlbums.length + " albums..."
                                    color: theme.textDim
                                    font.family: theme.fontFamily
                                    font.pixelSize: 10
                                    visible: !filterInput.text && !filterInput.activeFocus
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 16
                                Layout.preferredHeight: 16
                                radius: 8
                                color: clrHover.containsMouse ? theme.surfaceActive : "transparent"
                                visible: filterInput.text.length > 0

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    color: theme.textDim
                                }

                                MouseArea {
                                    id: clrHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        filterInput.text = "";
                                        root.albumSearchText = "";
                                    }
                                }
                            }
                        }
                    }

                    // Open current photo in Dolphin
                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        radius: 8
                        color: dolphMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06)
                        border.color: Qt.rgba(255, 255, 255, 0.10)
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "󰝰"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 13
                            color: theme.textSub
                        }

                        MouseArea {
                            id: dolphMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openDolphin()
                        }
                    }
                }

                // Multi-Select & All Photos Toolbar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        implicitHeight: 22
                        implicitWidth: multiSelectRow.implicitWidth + 14
                        radius: 11
                        color: root.multiSelectMode ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.28) : Qt.rgba(1, 1, 1, 0.06)
                        border.color: root.multiSelectMode ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : Qt.rgba(255, 255, 255, 0.10)
                        border.width: 1

                        Row {
                            id: multiSelectRow
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle {
                                width: 6; height: 6; radius: 3
                                color: root.multiSelectMode ? "#30d158" : theme.textDim
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Multi-Select"
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                                color: root.multiSelectMode ? "#ffffff" : theme.textDim
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.multiSelectMode = !root.multiSelectMode
                        }
                    }

                    Rectangle {
                        id: allPhotosBtn
                        implicitHeight: 22
                        implicitWidth: allPhotosText.implicitWidth + 14
                        radius: 11
                        readonly property bool isAllPhotos: root.activeFolders.length === 1 && root.activeFolders[0].split("/").pop() === "Pictures"
                        color: allPhotosBtn.isAllPhotos ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.28) : Qt.rgba(1, 1, 1, 0.06)
                        border.color: allPhotosBtn.isAllPhotos ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : Qt.rgba(255, 255, 255, 0.10)
                        border.width: 1

                        Text {
                            id: allPhotosText
                            anchors.centerIn: parent
                            text: "All Photos"
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.Medium
                            color: allPhotosBtn.isAllPhotos ? "#ffffff" : theme.textSub
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setFolder(Quickshell.env("HOME") + "/Pictures")
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: root.activeFolders.length + " selected"
                        color: theme.blueLight != "" ? theme.blueLight : theme.blue
                        font.family: theme.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                    }
                }

                // Spacious Scrollable Album Chips Pool
                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: albumFlow.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Flow {
                        id: albumFlow
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: root.getFilteredAlbums()
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isSelected: root.activeFolders.indexOf(modelData.path) !== -1
                                readonly property bool isSubfolder: modelData.depth > 1

                                height: 26
                                width: Math.min(chipRow.implicitWidth + 16, albumFlow.width)
                                radius: 13
                                color: isSelected
                                    ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.34)
                                    : (chipHover.containsMouse ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(1, 1, 1, 0.06))
                                border.color: isSelected
                                    ? (theme.blueLight != "" ? theme.blueLight : theme.blue)
                                    : (chipHover.containsMouse ? Qt.rgba(255, 255, 255, 0.20) : Qt.rgba(255, 255, 255, 0.09))
                                border.width: 1

                                Behavior on color { ColorAnimation { duration: 120 } }

                                Row {
                                    id: chipRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Rectangle {
                                        width: 6
                                        height: 6
                                        radius: 3
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: isSelected ? "#30d158" : (isSubfolder ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.7) : Qt.rgba(1, 1, 1, 0.25))
                                    }

                                    Text {
                                        text: modelData.name
                                        color: isSelected ? "#ffffff" : theme.text
                                        font.family: theme.fontFamily
                                        font.pixelSize: 10
                                        font.weight: isSelected ? Font.Bold : Font.Normal
                                        anchors.verticalCenter: parent.verticalCenter
                                        elide: Text.ElideMiddle
                                        width: Math.min(implicitWidth, albumFlow.width - 60)
                                    }

                                    Text {
                                        text: String(root.recursive ? modelData.totalCount : modelData.count)
                                        color: isSelected ? Qt.rgba(1, 1, 1, 0.80) : theme.textDim
                                        font.family: theme.fontFamily
                                        font.pixelSize: 9
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: chipHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (mouse) => {
                                        if (root.multiSelectMode || (mouse.modifiers & Qt.ControlModifier)) {
                                            root.toggleAlbum(modelData.path);
                                        } else {
                                            root.setFolder(modelData.path);
                                        }
                                    }
                                    onDoubleClicked: root.setFolder(modelData.path)
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // TAB 1: PLAYBACK & SIZE SETTINGS
            // =================================================================
            Flickable {
                visible: root.activeTab === 1
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: playbackCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: playbackCol
                    width: parent.width
                    spacing: 10

                    // Widget Size
                    Column {
                        width: parent.width
                        spacing: 5
                        Text {
                            text: "WIDGET SIZE"
                            color: theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            font.letterSpacing: 0.6
                        }
                        Row {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: [
                                    { "label": "1×1 Small", "c": 1, "r": 1 },
                                    { "label": "2×1 Wide",  "c": 2, "r": 1 },
                                    { "label": "2×2 Large", "c": 2, "r": 2 }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: (parent.width - 12) / 3
                                    height: 28
                                    radius: 8
                                    readonly property bool isActive: (root.wrapper && Math.round(root.wrapper.colSpan) === modelData.c && Math.round(root.wrapper.rowSpan) === modelData.r)
                                    color: isActive ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.36) : (szHover.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                                    border.color: isActive ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : Qt.rgba(255, 255, 255, 0.10)
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: isActive ? "#ffffff" : theme.textSub
                                        font.family: theme.fontFamily
                                        font.pixelSize: 10
                                        font.weight: isActive ? Font.Bold : Font.Normal
                                    }

                                    MouseArea {
                                        id: szHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.setWidgetSize(modelData.c, modelData.r)
                                    }
                                }
                            }
                        }
                    }

                    // Playback Options
                    Column {
                        width: parent.width
                        spacing: 5
                        Text {
                            text: "DISPLAY & ORDER"
                            color: theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            font.letterSpacing: 0.6
                        }
                        Row {
                            width: parent.width
                            spacing: 6

                            Rectangle {
                                width: (parent.width - 12) / 3
                                height: 28
                                radius: 8
                                color: root.recursive ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.32) : (recHover.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                                border.color: root.recursive ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : Qt.rgba(255, 255, 255, 0.10)
                                border.width: 1

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text { text: "󰉋"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: root.recursive ? "#ffffff" : theme.textDim; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: root.recursive ? "Subfolders" : "Top Only"; color: root.recursive ? "#ffffff" : theme.textSub; font.family: theme.fontFamily; font.pixelSize: 9; font.weight: root.recursive ? Font.Bold : Font.Normal; anchors.verticalCenter: parent.verticalCenter }
                                }
                                MouseArea { id: recHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleRecursive() }
                            }

                            Rectangle {
                                width: (parent.width - 12) / 3
                                height: 28
                                radius: 8
                                color: root.shuffle ? Qt.rgba(0.95, 0.60, 0.10, 0.28) : (shufHover.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                                border.color: root.shuffle ? "#ff9f0a" : Qt.rgba(255, 255, 255, 0.10)
                                border.width: 1

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text { text: root.shuffle ? "󰒟" : "󰑋"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: root.shuffle ? "#ff9f0a" : theme.textDim; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: root.shuffle ? "Shuffle" : "In Order"; color: root.shuffle ? "#ffffff" : theme.textSub; font.family: theme.fontFamily; font.pixelSize: 9; font.weight: root.shuffle ? Font.Bold : Font.Normal; anchors.verticalCenter: parent.verticalCenter }
                                }
                                MouseArea { id: shufHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleShuffle() }
                            }

                            Rectangle {
                                id: fitBtn
                                width: (parent.width - 12) / 3
                                height: 28
                                radius: 8
                                readonly property bool isFit: root.fitMode === "fit"
                                color: fitBtn.isFit ? Qt.rgba(0.2, 0.8, 0.4, 0.28) : (fitHover.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                                border.color: fitBtn.isFit ? "#30d158" : Qt.rgba(255, 255, 255, 0.10)
                                border.width: 1

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text { text: fitBtn.isFit ? "󰊓" : "󰹑"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: fitBtn.isFit ? "#30d158" : theme.textDim; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: fitBtn.isFit ? "Fit" : "Crop"; color: fitBtn.isFit ? "#ffffff" : theme.textSub; font.family: theme.fontFamily; font.pixelSize: 9; font.weight: fitBtn.isFit ? Font.Bold : Font.Normal; anchors.verticalCenter: parent.verticalCenter }
                                }
                                MouseArea { id: fitHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.setFit(fitBtn.isFit ? "crop" : "fit") }
                            }
                        }
                    }

                    // Rotation Interval
                    Column {
                        width: parent.width
                        spacing: 5
                        Text {
                            text: "ROTATION"
                            color: theme.textDim
                            font.family: theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            font.letterSpacing: 0.6
                        }
                        Row {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: [
                                    { "label": "15s", "sec": 15 },
                                    { "label": "30s", "sec": 30 },
                                    { "label": "1m",  "sec": 60 },
                                    { "label": "5m",  "sec": 300 },
                                    { "label": "Pause", "sec": 0 }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: (parent.width - 24) / 5
                                    height: 26
                                    radius: 7
                                    readonly property bool isSelected: root.intervalSecs === modelData.sec
                                    readonly property bool isPauseBtn: modelData.sec === 0
                                    color: isSelected
                                        ? (isPauseBtn ? Qt.rgba(255, 159, 10, 0.28) : Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.36))
                                        : (intHover.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                                    border.color: isSelected
                                        ? (isPauseBtn ? "#ff9f0a" : (theme.blueLight != "" ? theme.blueLight : theme.blue))
                                        : Qt.rgba(255, 255, 255, 0.10)
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: isSelected ? "#ffffff" : theme.textSub
                                        font.family: theme.fontFamily
                                        font.pixelSize: 9
                                        font.weight: isSelected ? Font.Bold : Font.Normal
                                    }

                                    MouseArea {
                                        id: intHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.setIntervalSec(modelData.sec)
                                    }
                                }
                            }
                        }
                    }

                    // Current Photo Quick Bar
                    Rectangle {
                        width: parent.width
                        height: 36
                        radius: 9
                        color: Qt.rgba(1, 1, 1, 0.04)
                        border.color: Qt.rgba(255, 255, 255, 0.08)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: root.photoFilename || "No photo"
                                color: theme.textSub
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                elide: Text.ElideMiddle
                            }

                            Rectangle {
                                Layout.preferredWidth: 24; Layout.preferredHeight: 24; radius: 12
                                color: pPrevMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                                Text { anchors.centerIn: parent; text: "󰒮"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: "#ffffff" }
                                MouseArea { id: pPrevMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.prevPhoto() }
                            }

                            Rectangle {
                                Layout.preferredWidth: 24; Layout.preferredHeight: 24; radius: 12
                                color: pNextMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                                Text { anchors.centerIn: parent; text: "󰒭"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: "#ffffff" }
                                MouseArea { id: pNextMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.nextPhoto() }
                            }
                        }
                    }

                    // Optional Caption Editor (Title & Subtitle)
                    Column {
                        width: parent.width
                        spacing: 5

                        RowLayout {
                            width: parent.width
                            Text {
                                Layout.fillWidth: true
                                text: "CAPTION (OPTIONAL)"
                                color: theme.textDim
                                font.family: theme.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                font.letterSpacing: 0.6
                            }

                            Rectangle {
                                Layout.preferredWidth: capToggleTxt.implicitWidth + 14
                                Layout.preferredHeight: 18
                                radius: 9
                                color: root.showCaption ? Qt.rgba(theme.blue.r, theme.blue.g, theme.blue.b, 0.34) : Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1
                                border.color: root.showCaption ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : Qt.rgba(1, 1, 1, 0.12)

                                Text {
                                    id: capToggleTxt
                                    anchors.centerIn: parent
                                    text: root.showCaption ? "Visible" : "Hidden"
                                    color: root.showCaption ? "#ffffff" : theme.textDim
                                    font.family: theme.fontFamily
                                    font.pixelSize: 8
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.showCaption = !root.showCaption;
                                        root.saveCaption();
                                    }
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 6

                            Rectangle {
                                width: (parent.width - 6) * 0.62
                                height: 26
                                radius: 7
                                color: Qt.rgba(1, 1, 1, 0.06)
                                border.width: 1
                                border.color: capTitleInput.activeFocus ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : Qt.rgba(1, 1, 1, 0.10)

                                TextInput {
                                    id: capTitleInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: "#ffffff"
                                    font.family: theme.fontFamily
                                    font.pixelSize: 10
                                    clip: true
                                    text: root.captionTitle
                                    onTextEdited: {
                                        root.captionTitle = text;
                                        if (text.trim() !== "" && !root.showCaption) root.showCaption = true;
                                        root.saveCaption();
                                    }
                                    onActiveFocusChanged: {
                                        if (root.wrapper && root.wrapper.overlay && root.wrapper.overlay.requestsKeyboardFocus !== undefined) {
                                            root.wrapper.overlay.requestsKeyboardFocus = (capTitleInput.activeFocus || capSubInput.activeFocus);
                                        }
                                    }
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Title (e.g. Mascotas)"
                                        color: theme.textDim
                                        font.family: theme.fontFamily
                                        font.pixelSize: 9
                                        visible: capTitleInput.text === "" && !capTitleInput.activeFocus
                                    }
                                }
                            }

                            Rectangle {
                                width: (parent.width - 6) * 0.38
                                height: 26
                                radius: 7
                                color: Qt.rgba(1, 1, 1, 0.06)
                                border.width: 1
                                border.color: capSubInput.activeFocus ? (theme.blueLight != "" ? theme.blueLight : theme.blue) : Qt.rgba(1, 1, 1, 0.10)

                                TextInput {
                                    id: capSubInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: "#ffffff"
                                    font.family: theme.fontFamily
                                    font.pixelSize: 10
                                    clip: true
                                    text: root.captionSubtitle
                                    onTextEdited: {
                                        root.captionSubtitle = text;
                                        if (text.trim() !== "" && !root.showCaption) root.showCaption = true;
                                        root.saveCaption();
                                    }
                                    onActiveFocusChanged: {
                                        if (root.wrapper && root.wrapper.overlay && root.wrapper.overlay.requestsKeyboardFocus !== undefined) {
                                            root.wrapper.overlay.requestsKeyboardFocus = (capTitleInput.activeFocus || capSubInput.activeFocus);
                                        }
                                    }
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Year / Sub"
                                        color: theme.textDim
                                        font.family: theme.fontFamily
                                        font.pixelSize: 9
                                        visible: capSubInput.text === "" && !capSubInput.activeFocus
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
