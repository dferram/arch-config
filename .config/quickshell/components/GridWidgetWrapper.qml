import QtQuick
import "../theme"

Item {
    id: wrapper

    Theme { id: theme }

    required property var overlay
    required property string widgetKey
    default property alias content: innerContainer.children

    readonly property bool isLive: wrapper.visible && !!(overlay && overlay.shouldBeLive)

    readonly property var pos: (overlay && overlay.gridMap && overlay.gridMap[widgetKey]) ? overlay.gridMap[widgetKey] : { "col": 0, "row": 0, "colSpan": 1, "rowSpan": 1 }
    property int targetCol: (pos && pos.col !== undefined) ? pos.col : 0
    property int targetRow: (pos && pos.row !== undefined) ? pos.row : 0
    property int colSpan: (pos && pos.colSpan !== undefined) ? pos.colSpan : 1
    property int rowSpan: (pos && pos.rowSpan !== undefined) ? pos.rowSpan : 1
    property int widgetWorkspace: (pos && pos.workspace !== undefined) ? pos.workspace : 1

    readonly property bool isMounted: !!(overlay && overlay.gridMap && overlay.gridMap[widgetKey])
    readonly property bool isCurrentWorkspace: (widgetWorkspace === (overlay ? overlay.currentWorkspaceId : 1))
    readonly property bool shouldBeActive: isMounted && isCurrentWorkspace && (overlay ? overlay.shouldBeVisible : true)

    visible: isMounted && (opacity > 0.001)

    function moveToWorkspace(targetWs) {
        if (!overlay) return;
        let ws = parseInt(targetWs);
        if (isNaN(ws) || ws < 1) return;
        let m = Object.assign({}, overlay.gridMap);
        let best = overlay.findBestFitSlot ? overlay.findBestFitSlot(wrapper.widgetKey, targetCol, targetRow, colSpan, rowSpan, ws) : { "col": targetCol, "row": targetRow, "valid": true };
        m[wrapper.widgetKey] = {
            "col": best.col,
            "row": best.row,
            "colSpan": wrapper.colSpan,
            "rowSpan": wrapper.rowSpan,
            "type": wrapper.widgetKey,
            "workspace": ws
        };
        overlay.gridMap = m;
        wrapper.targetCol = best.col;
        wrapper.targetRow = best.row;
        overlay.savePositions();
    }

    onPosChanged: {
        if (!pos) return;
        if (pos.col !== undefined) targetCol = pos.col;
        if (pos.row !== undefined) targetRow = pos.row;
        if (pos.colSpan !== undefined && !resizing) colSpan = pos.colSpan;
        if (pos.rowSpan !== undefined && !resizing) rowSpan = pos.rowSpan;
    }

    // Dynamic Sizing State
    property bool resizing: false
    property int previewColSpan: colSpan
    property int previewRowSpan: rowSpan
    property real resizeLiveW: 0
    property real resizeLiveH: 0

    readonly property real currentSpanW: resizing ? previewColSpan : colSpan
    readonly property real currentSpanH: resizing ? previewRowSpan : rowSpan

    readonly property real gridX: overlay ? (overlay.gridStartX + targetCol * (overlay.cellWidth + overlay.gridGap)) : 0
    readonly property real gridY: overlay ? (overlay.gridStartY + targetRow * (overlay.cellHeight + overlay.gridGap)) : 0
    readonly property real widgetW: overlay ? (currentSpanW * overlay.cellWidth + (currentSpanW - 1) * overlay.gridGap) : 216
    readonly property real widgetH: overlay ? (currentSpanH * overlay.cellHeight + (currentSpanH - 1) * overlay.gridGap) : 207

    width: resizing ? resizeLiveW : widgetW
    height: resizing ? resizeLiveH : widgetH

    // Smooth resize animations
    Behavior on width {
        enabled: !wrapper.resizing && (!overlay || overlay.gridLoaded)
        NumberAnimation { duration: 240; easing.type: Easing.OutBack }
    }
    Behavior on height {
        enabled: !wrapper.resizing && (!overlay || overlay.gridLoaded)
        NumberAnimation { duration: 240; easing.type: Easing.OutBack }
    }

    // Declarative Binding with drag offset (PRESERVES BINDING FOREVER - NEVER BREAKS!)
    property real dragOffsetX: 0
    property real dragOffsetY: 0
    x: gridX + dragOffsetX
    y: gridY + dragOffsetY

    property bool dragging: false
    property real pressMouseX: 0
    property real pressMouseY: 0

    // Smooth snap animation when not dragging
    Behavior on x {
        enabled: !wrapper.dragging && (!overlay || overlay.gridLoaded)
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }
    Behavior on y {
        enabled: !wrapper.dragging && (!overlay || overlay.gridLoaded)
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    // Elevation, scale, directional slide and opacity feedback
    readonly property real wsSlideOffset: shouldBeActive ? 0 : (overlay ? -16 * overlay.wsSlideDir : 0)
    transform: Translate {
        x: wrapper.wsSlideOffset
        Behavior on x {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }
    }
    scale: dragging ? 1.04 : (shouldBeActive ? 1.0 : 0.96)
    opacity: dragging ? 0.90 : (shouldBeActive ? 1.0 : 0.0)
    z: (dragging || resizing) ? 200 : 1

    Behavior on scale {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }
    Behavior on opacity {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    // Hover handler for mouse detection across child items
    HoverHandler {
        id: wrapperHover
    }

    // Sizing API with collision check
    function applyResize(newCols, newRows) {
        let maxCols = overlay ? overlay.gridCols : 6;
        let maxRows = overlay ? overlay.gridRows : 4;
        let c = Math.max(1, Math.min(maxCols - targetCol, newCols));
        let r = Math.max(1, Math.min(maxRows - targetRow, newRows));

        // Prevent expanding over another widget
        if (overlay && overlay.isSlotAvailable) {
            while (c > 1 && !overlay.isSlotAvailable(wrapper.widgetKey, targetCol, targetRow, c, r, wrapper.widgetWorkspace)) {
                c--;
            }
            while (r > 1 && !overlay.isSlotAvailable(wrapper.widgetKey, targetCol, targetRow, c, r, wrapper.widgetWorkspace)) {
                r--;
            }
            if (!overlay.isSlotAvailable(wrapper.widgetKey, targetCol, targetRow, c, r, wrapper.widgetWorkspace)) {
                c = wrapper.colSpan;
                r = wrapper.rowSpan;
            }
        }

        wrapper.colSpan = c;
        wrapper.rowSpan = r;
        wrapper.previewColSpan = c;
        wrapper.previewRowSpan = r;

        if (overlay) {
            let m = Object.assign({}, overlay.gridMap);
            if (!m[wrapper.widgetKey]) {
                m[wrapper.widgetKey] = { "type": wrapper.widgetKey };
            }
            m[wrapper.widgetKey].col = targetCol;
            m[wrapper.widgetKey].row = targetRow;
            m[wrapper.widgetKey].colSpan = c;
            m[wrapper.widgetKey].rowSpan = r;
            m[wrapper.widgetKey].type = wrapper.widgetKey;
            m[wrapper.widgetKey].workspace = wrapper.widgetWorkspace;
            overlay.gridMap = m;
            overlay.savePositions();
        }
    }

    // Public drag API for widgets
    function startDrag(mouseX, mouseY) {
        wrapper.dragging = true;
        wrapper.pressMouseX = mouseX;
        wrapper.pressMouseY = mouseY;
        wrapper.dragOffsetX = 0;
        wrapper.dragOffsetY = 0;
        if (overlay) {
            overlay.isDraggingAny = true;
            overlay.snapValid = true;
            overlay.snapWidth = wrapper.width;
            overlay.snapHeight = wrapper.height;
            overlay.snapCol = wrapper.targetCol;
            overlay.snapRow = wrapper.targetRow;
        }
    }

    function updateDrag(totalDeltaX, totalDeltaY) {
        if (!wrapper.dragging || !overlay) return;
        wrapper.dragOffsetX = totalDeltaX;
        wrapper.dragOffsetY = totalDeltaY;

        // Calculate nearest snap cell
        let currentAbsX = wrapper.gridX + totalDeltaX;
        let currentAbsY = wrapper.gridY + totalDeltaY;
        let c = Math.round((currentAbsX - overlay.gridStartX) / (overlay.cellWidth + overlay.gridGap));
        let r = Math.round((currentAbsY - overlay.gridStartY) / (overlay.cellHeight + overlay.gridGap));
        c = Math.max(0, Math.min(overlay.gridCols - Math.ceil(wrapper.colSpan), c));
        r = Math.max(0, Math.min(overlay.gridRows - Math.ceil(wrapper.rowSpan), r));

        // Smart Snap: check collisions and find nearest free slot
        if (overlay.findBestFitSlot) {
            let res = overlay.findBestFitSlot(wrapper.widgetKey, c, r, wrapper.colSpan, wrapper.rowSpan, wrapper.widgetWorkspace);
            overlay.snapCol = res.col;
            overlay.snapRow = res.row;
            overlay.snapValid = res.valid;
        } else {
            overlay.snapCol = c;
            overlay.snapRow = r;
            overlay.snapValid = true;
        }
    }

    function endDrag() {
        if (!wrapper.dragging) return;
        wrapper.dragging = false;

        // Strictly prevent overlapping: only move if valid and non-colliding
        let isValid = overlay && (overlay.snapValid !== false) && overlay.snapCol >= 0 && overlay.snapRow >= 0;
        let c = isValid ? overlay.snapCol : wrapper.targetCol;
        let r = isValid ? overlay.snapRow : wrapper.targetRow;

        wrapper.dragOffsetX = 0;
        wrapper.dragOffsetY = 0;

        if (overlay) {
            overlay.isDraggingAny = false;
            let m = Object.assign({}, overlay.gridMap);
            m[wrapper.widgetKey] = {
                "col": c,
                "row": r,
                "colSpan": wrapper.colSpan,
                "rowSpan": wrapper.rowSpan,
                "type": wrapper.widgetKey,
                "workspace": wrapper.widgetWorkspace
            };
            overlay.gridMap = m;
            wrapper.targetCol = c;
            wrapper.targetRow = r;
            overlay.savePositions();
        }
    }

    // Base MouseArea for widgets without interactive sub-elements (Clock, Battery, Calendar, Reminders)
    MouseArea {
        id: baseDragArea
        anchors.fill: parent
        z: 0
        hoverEnabled: true
        cursorShape: wrapper.dragging ? Qt.ClosedHandCursor : (containsMouse ? Qt.OpenHandCursor : Qt.ArrowCursor)
        acceptedButtons: Qt.LeftButton

        property real startScreenX: 0
        property real startScreenY: 0
        property bool isDragging: false

        onPressed: (mouse) => {
            if (mouse.button !== Qt.LeftButton) return;

            let canvasPt = mapToItem(wrapper.parent, mouse.x, mouse.y);
            startScreenX = canvasPt.x;
            startScreenY = canvasPt.y;
            isDragging = false;
        }

        onPositionChanged: (mouse) => {
            if (!baseDragArea.pressed || (mouse.buttons & Qt.LeftButton) === 0) {
                if (isDragging) {
                    isDragging = false;
                    wrapper.endDrag();
                }
                return;
            }
            let canvasPt = mapToItem(wrapper.parent, mouse.x, mouse.y);
            let dx = canvasPt.x - startScreenX;
            let dy = canvasPt.y - startScreenY;

            if (!isDragging && Math.hypot(dx, dy) > 4) {
                isDragging = true;
                wrapper.startDrag(mouse.x, mouse.y);
            }
            if (isDragging) {
                wrapper.updateDrag(dx, dy);
            }
        }

        onReleased: {
            if (isDragging) {
                isDragging = false;
                wrapper.endDrag();
            }
        }

        onCanceled: {
            if (isDragging) {
                isDragging = false;
                wrapper.endDrag();
            }
        }

        onClicked: (mouse) => {
            if (mouse.button !== Qt.LeftButton || isDragging) return;
            for (let i = 0; i < innerContainer.children.length; i++) {
                let c = innerContainer.children[i];
                let w = (c && c.item) ? c.item : c;
                if (w && typeof w.refreshNow === "function") { w.refreshNow(); return; }
            }
        }
    }

    // Container for the actual widget
    Item {
        id: innerContainer
        anchors.fill: parent
        z: 1
        readonly property bool isLive: wrapper.isLive
        readonly property var wrapperRef: wrapper
        function startDrag(mx, my) { wrapper.startDrag(mx, my); }
        function updateDrag(dx, dy) { wrapper.updateDrag(dx, dy); }
        function endDrag() { wrapper.endDrag(); }
    }

    // =========================================================================
    // iOS 26 Liquid Glass universal finish (glass mode only)
    // Specular top rim + soft sheen + inner edge light + bottom density shadow.
    // Renders above widget content but never intercepts input.
    // =========================================================================
    readonly property bool isGlassMode: !overlay || overlay.widgetTheme !== "retro"
    readonly property bool isLightMode: !!(overlay && overlay.widgetColorMode === "light")
    readonly property real glassRadius: {
        let r12 = { "media": 1, "f1": 1, "moon": 1, "nba": 1, "stocks": 1, "technews": 1 };
        if (wrapper.widgetKey === "nsqk") return 13;
        return r12[wrapper.widgetKey] ? 12 : 20;
    }
    Item {
        id: liquidGlassEdge
        anchors.fill: parent
        z: 2
        visible: wrapper.isGlassMode

        // Specular crown sheen (rounded top corners; bottom corners fade out)
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.min(52, parent.height * 0.30)
            radius: wrapper.glassRadius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, wrapper.isLightMode ? 0.20 : 0.14) }
                GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, wrapper.isLightMode ? 0.07 : 0.05) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }

        // Bright refractive top hairline
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 0.5
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: wrapper.glassRadius * 0.9
            anchors.rightMargin: wrapper.glassRadius * 0.9
            height: 1.2
            radius: 0.6
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.15; color: Qt.rgba(1, 1, 1, wrapper.isLightMode ? 0.40 : 0.30) }
                GradientStop { position: 0.50; color: Qt.rgba(1, 1, 1, wrapper.isLightMode ? 0.55 : 0.42) }
                GradientStop { position: 0.85; color: Qt.rgba(1, 1, 1, wrapper.isLightMode ? 0.40 : 0.30) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Inner refractive rim all around
        Rectangle {
            anchors.fill: parent
            anchors.margins: 0.5
            radius: wrapper.glassRadius
            color: "transparent"
            border.color: Qt.rgba(1, 1, 1, wrapper.isLightMode ? 0.16 : 0.10)
            border.width: 1
        }

        // Density shadow along the bottom edge
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.min(40, parent.height * 0.22)
            radius: wrapper.glassRadius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.0) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, wrapper.isLightMode ? 0.08 : 0.16) }
            }
        }
    }

    // Edit Mode universal drag & menu layer: guarantees EVERY widget (even ones with TextAreas/Lists) moves cleanly in Edit Mode
    MouseArea {
        id: editDragOverlay
        anchors.fill: parent
        z: 45
        visible: !!(overlay && overlay.showGridGuide)
        enabled: visible
        hoverEnabled: true
        cursorShape: wrapper.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        acceptedButtons: Qt.LeftButton

        property real startScreenX: 0
        property real startScreenY: 0
        property bool isDragging: false

        onPressed: (mouse) => {
            if (mouse.button !== Qt.LeftButton) return;
            let canvasPt = mapToItem(wrapper.parent, mouse.x, mouse.y);
            startScreenX = canvasPt.x;
            startScreenY = canvasPt.y;
            isDragging = false;
        }

        onPositionChanged: (mouse) => {
            if (!editDragOverlay.pressed || (mouse.buttons & Qt.LeftButton) === 0) {
                if (isDragging) {
                    isDragging = false;
                    wrapper.endDrag();
                }
                return;
            }
            let canvasPt = mapToItem(wrapper.parent, mouse.x, mouse.y);
            let dx = canvasPt.x - startScreenX;
            let dy = canvasPt.y - startScreenY;
            if (!isDragging && Math.hypot(dx, dy) > 4) {
                isDragging = true;
                wrapper.startDrag(mouse.x, mouse.y);
            }
            if (isDragging) {
                wrapper.updateDrag(dx, dy);
            }
        }

        onReleased: {
            if (isDragging) {
                isDragging = false;
                wrapper.endDrag();
            }
        }

        onCanceled: {
            if (isDragging) {
                isDragging = false;
                wrapper.endDrag();
            }
        }
    }

    // Active Dragging Glow & Border (Sonoma style subtle accent halo)
    Rectangle {
        anchors.fill: parent
        radius: 22
        color: "transparent"
        border.color: (wrapper.dragging || wrapper.resizing) ? (theme.blueLight != "" ? theme.blueLight : "#0a84ff") : (overlay && overlay.showGridGuide ? Qt.rgba(0.2, 0.6, 1.0, 0.35) : "transparent")
        border.width: (wrapper.dragging || wrapper.resizing) ? 2 : 1
        z: 50
        visible: wrapper.dragging || wrapper.resizing || (overlay && overlay.showGridGuide)
        Behavior on border.color { ColorAnimation { duration: 150 } }
    }

    // =========================================================================
    // Android / Apple Interactive Bottom-Right Corner Resize Handle
    // =========================================================================
    Item {
        id: resizeHandleContainer
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: 36
        height: 36
        z: 60

        // Handle is ONLY visible and active when grid edit mode is on
        visible: !!(overlay && overlay.showGridGuide)
        enabled: !!(overlay && overlay.showGridGuide)
        opacity: (overlay && overlay.showGridGuide) ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 150 } }

        // Apple Sonoma Glass Handle Pill
        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 7
            width: 22
            height: 22
            radius: 8
            color: resizeMouseArea.containsMouse ? (theme.blueLight != "" ? theme.blueLight : "#0a84ff") : Qt.rgba(0.08, 0.08, 0.14, 0.85)
            border.color: resizeMouseArea.containsMouse ? "#ffffff" : Qt.rgba(255, 255, 255, 0.30)
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "󰧈"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
                color: "#ffffff"
            }
        }

        MouseArea {
            id: resizeMouseArea
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.SizeFDiagCursor
            acceptedButtons: Qt.LeftButton

            property real startScreenX: 0
            property real startScreenY: 0
            property real origWidth: 0
            property real origHeight: 0

            onPressed: (mouse) => {
                if (mouse.button !== Qt.LeftButton) return;
                let canvasPt = mapToItem(wrapper.parent, mouse.x, mouse.y);
                startScreenX = canvasPt.x;
                startScreenY = canvasPt.y;
                origWidth = wrapper.width;
                origHeight = wrapper.height;
                wrapper.resizeLiveW = origWidth;
                wrapper.resizeLiveH = origHeight;
                wrapper.previewColSpan = wrapper.colSpan;
                wrapper.previewRowSpan = wrapper.rowSpan;
                wrapper.resizing = true;
                if (overlay) {
                    overlay.isDraggingAny = true;
                    overlay.snapCol = wrapper.targetCol;
                    overlay.snapRow = wrapper.targetRow;
                    overlay.snapWidth = wrapper.width;
                    overlay.snapHeight = wrapper.height;
                    overlay.snapValid = true;
                }
            }

            onPositionChanged: (mouse) => {
                if (!wrapper.resizing || !overlay) return;
                let canvasPt = mapToItem(wrapper.parent, mouse.x, mouse.y);
                let maxCols = overlay.gridCols - wrapper.targetCol;
                let maxRows = overlay.gridRows - wrapper.targetRow;
                let maxW = maxCols * overlay.cellWidth + (maxCols - 1) * overlay.gridGap;
                let maxH = maxRows * overlay.cellHeight + (maxRows - 1) * overlay.gridGap;

                let currentTotalW = Math.max(overlay.cellWidth, Math.min(maxW, origWidth + (canvasPt.x - startScreenX)));
                let currentTotalH = Math.max(overlay.cellHeight, Math.min(maxH, origHeight + (canvasPt.y - startScreenY)));

                wrapper.resizeLiveW = currentTotalW;
                wrapper.resizeLiveH = currentTotalH;

                let stepW = overlay.cellWidth + overlay.gridGap;
                let stepH = overlay.cellHeight + overlay.gridGap;

                let cols = Math.round((currentTotalW + overlay.gridGap / 2) / stepW);
                let rows = Math.round((currentTotalH + overlay.gridGap / 2) / stepH);

                cols = Math.max(1, Math.min(maxCols, cols));
                rows = Math.max(1, Math.min(maxRows, rows));

                // Only perform snap/collision updates when column or row span actually changes
                if (cols !== wrapper.previewColSpan || rows !== wrapper.previewRowSpan) {
                    wrapper.previewColSpan = cols;
                    wrapper.previewRowSpan = rows;

                    overlay.snapCol = wrapper.targetCol;
                    overlay.snapRow = wrapper.targetRow;
                    overlay.snapValid = overlay.isSlotAvailable ? overlay.isSlotAvailable(wrapper.widgetKey, wrapper.targetCol, wrapper.targetRow, cols, rows, wrapper.widgetWorkspace) : true;
                    overlay.snapWidth = cols * overlay.cellWidth + (cols - 1) * overlay.gridGap;
                    overlay.snapHeight = rows * overlay.cellHeight + (rows - 1) * overlay.gridGap;
                }
            }

            onReleased: {
                if (!wrapper.resizing) return;
                wrapper.resizing = false;
                if (overlay) overlay.isDraggingAny = false;
                wrapper.applyResize(wrapper.previewColSpan, wrapper.previewRowSpan);
            }

            onCanceled: {
                if (!wrapper.resizing) return;
                wrapper.resizing = false;
                if (overlay) overlay.isDraggingAny = false;
            }
        }
    }

    // =========================================================================
    // Apple Sonoma Delete Badge (Visible ONLY when in Edit Mode)
    // =========================================================================
    Rectangle {
        id: deleteBadge
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: -7
        width: 22
        height: 22
        radius: 11
        color: delHover.containsMouse ? "#d70015" : "#ff453a"
        border.color: "#ffffff"
        border.width: 1.5
        z: 75
        visible: opacity > 0.01
        opacity: (overlay && overlay.showGridGuide) ? 1.0 : 0.0
        scale: (overlay && overlay.showGridGuide) ? 1.0 : 0.5

        Behavior on opacity { NumberAnimation { duration: 150 } }
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

        Text {
            anchors.centerIn: parent
            text: "󰅖"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 11
            color: "#ffffff"
        }

        MouseArea {
            id: delHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (overlay) {
                    let m = Object.assign({}, overlay.gridMap);
                    delete m[wrapper.widgetKey];
                    overlay.gridMap = m;
                    overlay.savePositions();
                }
            }
        }
    }

}
