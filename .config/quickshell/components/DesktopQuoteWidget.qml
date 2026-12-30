import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io

// One quote per day, in file order. A tap shows the next one; tomorrow starts from its own quote.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 211

    property var quotes: []
    property int dayNumber: today()
    property int skipped: 0
    readonly property var quote: quotes.length > 0 ? quotes[(dayNumber + skipped) % quotes.length] : null

    onDayNumberChanged: skipped = 0

    function today() {
        let d = new Date();
        return Math.floor(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 86400000);
    }

    FontLoader {
        id: serif
        source: "file://" + Quickshell.shellPath("assets/fonts/InstrumentSerif-Italic.ttf")
    }

    FileView {
        path: Quickshell.shellPath("assets/quotes.json")
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.quotes = JSON.parse(text());
            } catch (e) {
                console.warn("quotes.json:", e);
            }
        }
    }

    Timer {
        interval: 60000
        repeat: true
        triggeredOnStart: true
        running: root.isLive
        onTriggered: root.dayNumber = root.today()
    }

    WidgetDragArea {
        idleCursor: Qt.PointingHandCursor
        onTapped: if (!root.editing) root.skipped++
    }

    Text {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: author.top
        anchors.leftMargin: 28
        anchors.rightMargin: 28
        anchors.topMargin: 18
        anchors.bottomMargin: 6
        text: root.quote ? "“" + root.quote.text + "”" : ""
        color: root.ink
        font.family: serif.name
        font.italic: true
        font.pixelSize: 28
        fontSizeMode: Text.Fit
        minimumPixelSize: 17
        wrapMode: Text.WordWrap
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    // White strokes, painted with the ink of the skin
    Image {
        id: author
        anchors.left: parent.left
        anchors.leftMargin: 28
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        width: 180
        height: 46
        source: root.quote ? "file://" + Quickshell.shellPath("assets/signatures/" + root.quote.signature) : ""
        sourceSize: Qt.size(540, 138)
        fillMode: Image.PreserveAspectFit
        horizontalAlignment: Image.AlignLeft
        opacity: 0.85
        layer.enabled: root.isLight
        layer.effect: ColorOverlay { color: root.ink }
    }
}
