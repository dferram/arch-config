import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "../theme"

// One quote per day, in file order. A tap shows the next one, which stays; tomorrow follows from it.
GoalsCard {
    id: root

    implicitWidth: 460
    implicitHeight: 211
    retroTitle: "Quote of the Day"
    readonly property int side: isRetro ? 26 : 28
    readonly property int bottomGap: isRetro ? 18 : 14

    property var quotes: []
    property int dayNumber: today()
    property var chosen: ({ day: 0, index: 0 })    // the quote of that day; the others count from it
    property bool chosenLoaded: false
    readonly property int index: quotes.length > 0 ? (chosen.index + Math.max(0, dayNumber - chosen.day)) % quotes.length : 0
    readonly property var quote: quotes.length > 0 && chosenLoaded ? quotes[index] : null

    function showNext() {
        if (!quote) return;
        chosen = { day: dayNumber, index: (index + 1) % quotes.length };
        chosenFile.setText(JSON.stringify(chosen));
    }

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

    // On disk: the widget is unloaded on every change of workspace
    FileView {
        id: chosenFile
        path: Paths.home + "/.local/share/desktop-widgets/quote.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const saved = JSON.parse(text());
                if (Number.isInteger(saved.day) && Number.isInteger(saved.index) && saved.index >= 0) root.chosen = saved;
            } catch (e) {
                console.warn("quote.json:", e);
            }
            root.chosenLoaded = true;
        }
        onLoadFailed: root.chosenLoaded = true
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
        onTapped: if (!root.editing) root.showNext()
    }

    GoalsGroup {
        visible: root.isRetro
        anchors.fill: parent
        anchors.margins: 12
        card: root
    }

    Text {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: signature.top
        anchors.leftMargin: root.side
        anchors.rightMargin: root.side
        anchors.topMargin: 14
        anchors.bottomMargin: 6
        text: root.quote ? "“" + root.quote.text + "”" : ""
        color: root.ink
        font.family: serif.name
        font.italic: true
        font.pixelSize: root.isRetro ? 25 : 28
        fontSizeMode: Text.Fit
        minimumPixelSize: 17
        wrapMode: Text.WordWrap
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    // White strokes, painted with the ink of the skin
    Image {
        id: signature
        anchors.left: parent.left
        anchors.leftMargin: root.side
        anchors.bottom: author.top
        anchors.bottomMargin: 5
        width: 180
        height: root.isRetro ? 34 : 42
        source: root.quote ? "file://" + Quickshell.shellPath("assets/signatures/" + root.quote.signature) : ""
        sourceSize: Qt.size(540, 138)
        fillMode: Image.PreserveAspectFit
        horizontalAlignment: Image.AlignLeft
        opacity: 0.85
        layer.enabled: root.isLight
        layer.effect: ColorOverlay { color: root.ink }
    }

    Text {
        id: author
        anchors.left: parent.left
        anchors.leftMargin: root.side
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.bottomGap
        text: root.quote ? root.quote.author : ""
        color: root.inkMuted
        font.family: root.fontFamily
        font.pixelSize: 11
    }
}
