import QtQuick

// Moves the enclosing GridWidgetWrapper; tapped() fires only for a left click that was not a drag.
MouseArea {
    id: area
    property int idleCursor: Qt.OpenHandCursor
    property bool isDragging: false
    property bool dragged: false      // stays true from the start of a drag until the next press
    property real startCanvasX: 0
    property real startCanvasY: 0
    readonly property var wrapper: {
        let p = area.parent;
        while (p) {
            if (p.overlay !== undefined && p.startDrag !== undefined) return p;
            if (p.wrapperRef !== undefined) return p.wrapperRef;
            p = p.parent;
        }
        return null;
    }
    signal tapped(var mouse)
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton
    hoverEnabled: true
    cursorShape: isDragging ? Qt.ClosedHandCursor : idleCursor

    function canvasPoint(mouse) {
        return area.mapToItem(wrapper ? wrapper.parent : area.parent, mouse.x, mouse.y);
    }

    function finishDrag() {
        if (!isDragging) return;
        isDragging = false;
        if (wrapper) wrapper.endDrag();
    }

    onPressed: (mouse) => {
        if (mouse.button !== Qt.LeftButton) return;
        let pt = canvasPoint(mouse);
        startCanvasX = pt.x;
        startCanvasY = pt.y;
        isDragging = false;
        dragged = false;
    }

    onPositionChanged: (mouse) => {
        if (!pressed || (mouse.buttons & Qt.LeftButton) === 0) {
            finishDrag();
            return;
        }
        let pt = canvasPoint(mouse);
        let dx = pt.x - startCanvasX;
        let dy = pt.y - startCanvasY;
        if (!isDragging && Math.hypot(dx, dy) > 4) {
            isDragging = true;
            dragged = true;
            if (wrapper) wrapper.startDrag(mouse.x, mouse.y);
        }
        if (isDragging && wrapper) wrapper.updateDrag(dx, dy);
    }

    onReleased: finishDrag()
    onCanceled: finishDrag()

    onClicked: (mouse) => {
        if (mouse.button === Qt.LeftButton && !dragged) tapped(mouse);
    }
}
