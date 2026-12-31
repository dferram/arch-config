import QtQuick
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
    // A board link in the search box turns into the button that adds it
    readonly property bool isBoardLink: /(^|\/\/|\.)(pinterest\.[a-z.]+\/|pin\.it\/)/i.test(albumSearchText.trim())
    property string boardError: ""
    readonly property bool addingBoard: addBoardProc.running
    onAlbumSearchTextChanged: boardError = ""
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

    // A "#" or "?" in a name would cut the URL short
    function fileUrl(path) {
        return "file://" + encodeURI(path.replace(/^file:\/\//, "")).replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    function currentPhotoRaw() {
        return (root.currentPhoto || "").replace(/^file:\/\//, "");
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
            imgA.source = root.fileUrl(p);
            root.useImageA = true;
            return;
        }
        if (p === root.activePhoto) return;

        root.activePhoto = p;
        if (root.useImageA) {
            imgB.source = root.fileUrl(p);
            root.useImageA = false;
        } else {
            imgA.source = root.fileUrl(p);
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

    Process {
        id: addBoardProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (d.error) {
                        root.boardError = d.error;
                        return;
                    }
                    if (root.isBoardLink) picker.clearSearch();
                    root.setFolder(d.folder);
                    loadAlbumsListProc.running = false;
                    loadAlbumsListProc.running = true;
                } catch (e) {
                    root.boardError = "Pinterest did not answer";
                }
            }
        }
    }

    // New pins of the boards on show
    Timer {
        interval: 1800000
        repeat: true
        triggeredOnStart: true
        running: root.isLive && root.activeFolders.some(f => f.indexOf("/desktop-widgets/pinterest/") !== -1)
        onTriggered: Quickshell.execDetached(["python3", Quickshell.shellPath("scripts/pinterest.py"), "sync"])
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

    function addBoard() {
        if (addBoardProc.running) return;
        boardError = "";
        addBoardProc.command = ["python3", Quickshell.shellPath("scripts/pinterest.py"), "add", albumSearchText.trim()];
        addBoardProc.running = true;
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
            text: "Double-click to choose albums"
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
            if (root.selectorOpen) return;
            root.nextPhoto();
            if (autoRotateTimer.running) autoRotateTimer.restart();    // a full turn for the new photo
        }
    }

    WidgetDragArea {
        id: photoMouseArea
        hoverEnabled: false
        idleCursor: Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        z: 2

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
        }

        onDoubleClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton) {
                singleClickTimer.stop();
                root.selectorOpen = !root.selectorOpen;
            }
        }

        onReleased: (mouse) => {
            if (mouse.button !== Qt.LeftButton) return;
            if (dragged || root.menuOpen) {
                root.menuOpen = false;
            } else {
                // Single click advances photo
                if (!root.selectorOpen) singleClickTimer.restart();
            }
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

    PhotoPicker {
        id: picker
        anchors.fill: parent
        radius: root.isRetro ? 6 : root.radius
        z: 10
        photo: root
    }
}
