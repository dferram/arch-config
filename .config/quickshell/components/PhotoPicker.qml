import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../theme"

// Sheet over a photo widget: its albums, by cover, and how it plays them.
// A click adds an album or takes it out; a double click leaves only that one.
Rectangle {
    id: picker
    required property var photo    // the DesktopPhotoWidget

    readonly property bool open: photo.selectorOpen
    readonly property bool isRetro: photo.isRetro
    readonly property bool isLight: isRetro && photo.isLight
    readonly property color ink: isLight ? "#0f172a" : "#ffffff"
    readonly property color inkMuted: isLight ? "#475569" : "#a9b3c1"
    readonly property color field: isRetro ? (isLight ? "#ffffff" : "#0b111a") : Qt.rgba(1, 1, 1, 0.09)
    readonly property color line: isLight ? "#b9c2ce" : "#2c3c52"
    readonly property color accent: isRetro ? (isLight ? "#4c70a1" : "#6e93c2") : theme.blueLight
    readonly property string fontFamily: theme.fontFamily

    property var first: []    // the albums in use when it opened go first, and do not move while picking
    readonly property var albums: {
        const query = photo.isBoardLink ? "" : photo.albumSearchText.trim().toLowerCase();
        const rank = a => first.includes(a.path) ? 0 : (a.depth === 0 ? 1 : 2);
        return photo.availableAlbums.filter(a => a.name.toLowerCase().includes(query)).sort((a, b) => rank(a) - rank(b) || a.name.localeCompare(b.name));
    }
    readonly property bool typing: search.active || captionTitle.active || captionSubtitle.active

    function clearSearch() {
        search.text = "";
        photo.albumSearchText = "";
    }
    function release() {
        for (const f of [search, captionTitle, captionSubtitle]) f.release();
    }
    function requestKeys(on) {
        if (photo.wrapper && photo.wrapper.overlay) photo.wrapper.overlay.requestsKeyboardFocus = on;
    }

    onTypingChanged: requestKeys(typing)
    onOpenChanged: {
        if (open) {
            first = photo.activeFolders;
            grid.positionViewAtBeginning();
            return;
        }
        release();
        clearSearch();
    }
    Component.onDestruction: if (typing) requestKeys(false)

    Theme { id: theme }

    color: isRetro ? (isLight ? "#dce3ec" : "#131b27") : Qt.rgba(0.055, 0.06, 0.08, 0.97)
    border.width: 1
    border.color: isRetro ? line : theme.borderSubtle
    clip: true
    visible: opacity > 0.01
    opacity: open ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onWheel: wheel => wheel.accepted = true
    }

    Item {
        id: header
        x: 14
        y: 12
        width: parent.width - 28
        height: 28

        PhotoSegments {
            width: Math.min(190, header.width - tools.width - 14)
            card: picker
            options: [{ label: "Albums", value: 0 }, { label: "Settings", value: 1 }]
            value: picker.photo.activeTab
            onPicked: value => {
                picker.release();
                picker.photo.activeTab = value;
            }
        }

        Row {
            id: tools
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 18

            GoalsGlyph {
                visible: header.width > 260
                card: picker
                text: "󰝰"
                onClicked: picker.photo.openDolphin()
            }
            GoalsGlyph {
                card: picker
                text: picker.photo.isPaused ? "󰐊" : "󰏤"
                onClicked: picker.photo.togglePause()
            }
            GoalsGlyph {
                card: picker
                text: "󰅖"
                onClicked: picker.photo.selectorOpen = false
            }
        }
    }

    Item {
        id: page
        anchors.top: header.bottom
        anchors.topMargin: 12
        anchors.bottom: parent.bottom
        x: 14
        width: parent.width - 28

        ColumnLayout {
            anchors.fill: parent
            visible: picker.photo.activeTab === 0
            spacing: 10

            PhotoInput {
                id: search
                Layout.fillWidth: true
                card: picker
                hint: "Search, or paste a Pinterest board"
                onTextChanged: picker.photo.albumSearchText = text
                onAccepted: if (picker.photo.isBoardLink) picker.photo.addBoard()
            }

            Rectangle {
                visible: picker.photo.isBoardLink
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: picker.isRetro ? 6 : 8
                border.width: picker.isRetro ? 1 : 0
                border.color: "#a80019"
                color: boardArea.containsMouse && !picker.photo.addingBoard ? "#f0112f" : "#e60023"
                opacity: picker.photo.addingBoard ? 0.7 : 1

                Text {
                    anchors.centerIn: parent
                    width: parent.width - 20
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: picker.photo.addingBoard ? "Downloading…" : (picker.photo.boardError ? "Try again" : "Add this board")
                    color: "#ffffff"
                    font.family: picker.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: boardArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: picker.photo.addBoard()
                }
            }

            Text {
                visible: picker.photo.isBoardLink && picker.photo.boardError !== ""
                Layout.fillWidth: true
                text: picker.photo.boardError
                color: picker.inkMuted
                wrapMode: Text.Wrap
                font.family: picker.fontFamily
                font.pixelSize: 12
            }

            Text {
                visible: picker.albums.length === 0
                Layout.fillWidth: true
                Layout.topMargin: 20
                horizontalAlignment: Text.AlignHCenter
                text: "No albums found"
                color: picker.inkMuted
                font.family: picker.fontFamily
                font.pixelSize: 12
            }

            GridView {
                id: grid
                readonly property int gap: 10
                readonly property int columns: Math.max(1, Math.floor((width + gap) / 130))
                Layout.fillWidth: true
                Layout.fillHeight: true
                // The cells carry their gap on the right; the last one falls outside the page
                Layout.rightMargin: -gap
                cellWidth: Math.floor(width / columns)
                cellHeight: Math.round((cellWidth - gap) * 0.72) + 48
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: picker.visible ? picker.albums : []    // no covers in memory while it is closed

                delegate: Item {
                    id: tile
                    required property var modelData
                    readonly property bool picked: picker.photo.activeFolders.includes(modelData.path)
                    readonly property var path: modelData.name.split(" › ")
                    width: grid.cellWidth - grid.gap
                    height: grid.cellHeight

                    Item {
                        id: cover
                        width: parent.width
                        height: parent.height - 48
                        layer.enabled: true
                        layer.effect: OpacityMask {
                            maskSource: Rectangle {
                                width: cover.width
                                height: cover.height
                                radius: 10
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            color: picker.field
                        }
                        Image {
                            anchors.fill: parent
                            source: tile.modelData.cover ? picker.photo.fileUrl(tile.modelData.cover) : ""
                            sourceSize.width: 320
                            fillMode: Image.PreserveAspectCrop
                            autoTransform: true
                            asynchronous: true
                            opacity: status === Image.Ready ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 160 } }
                        }
                        Rectangle {
                            anchors.fill: parent
                            color: "#ffffff"
                            opacity: tileArea.containsMouse ? 0.12 : 0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                        }
                    }

                    Rectangle {
                        visible: tile.picked
                        anchors.fill: cover
                        radius: 10
                        color: "transparent"
                        border.width: 2.5
                        border.color: picker.accent
                    }
                    Rectangle {
                        visible: tile.picked
                        anchors.right: cover.right
                        anchors.bottom: cover.bottom
                        anchors.margins: 8
                        width: 22
                        height: 22
                        radius: 11
                        color: picker.accent

                        Text {
                            anchors.centerIn: parent
                            text: "󰄬"
                            color: picker.accent.hslLightness > 0.6 ? "#111318" : "#ffffff"
                            font.family: "GeistMono Nerd Font Propo"
                            font.pixelSize: 15
                        }
                    }

                    Text {
                        id: name
                        anchors.top: cover.bottom
                        anchors.topMargin: 5
                        width: parent.width
                        text: tile.modelData.depth === 0 ? "All Photos" : tile.path[tile.path.length - 1]
                        color: picker.ink
                        elide: Text.ElideRight
                        font.family: picker.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    Text {
                        anchors.top: name.bottom
                        anchors.topMargin: 1
                        width: parent.width
                        text: {
                            const count = Number(picker.photo.recursive ? tile.modelData.totalCount : tile.modelData.count).toLocaleString(Qt.locale("en_US"), "f", 0);
                            return tile.path.length > 1 ? tile.path[tile.path.length - 2] + ", " + count : count;
                        }
                        color: picker.inkMuted
                        elide: Text.ElideRight
                        font.family: picker.fontFamily
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: tileArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tile.modelData.depth === 0 ? picker.photo.setFolder(tile.modelData.path) : picker.photo.toggleAlbum(tile.modelData.path)
                        onDoubleClicked: picker.photo.setFolder(tile.modelData.path)
                    }
                }
            }
        }

        Flickable {
            anchors.fill: parent
            visible: picker.photo.activeTab === 1
            contentHeight: settings.height + 14
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: settings
                width: parent.width
                spacing: 12

                Rectangle {
                    width: parent.width
                    height: rows.height
                    radius: 10
                    color: picker.isRetro ? (picker.isLight ? "#ffffff" : "#151e2b") : "transparent"
                    border.width: picker.isRetro ? 1 : 0
                    border.color: picker.line

                    Column {
                        id: rows
                        x: picker.isRetro ? 10 : 0
                        width: parent.width - 2 * x
                        spacing: picker.isRetro ? 0 : 12

                        Repeater {
                            model: [
                                { name: "Size", key: "size", options: [{ label: "Small", value: "1x1" }, { label: "Wide", value: "2x1" }, { label: "Large", value: "2x2" }] },
                                { name: "Change", key: "interval", options: [{ label: "15 s", value: 15 }, { label: "30 s", value: 30 }, { label: "1 min", value: 60 }, { label: "5 min", value: 300 }, { label: "Never", value: 0 }] },
                                { name: "Order", key: "shuffle", options: [{ label: "Shuffle", value: true }, { label: "By name", value: false }] },
                                { name: "Photo", key: "fit", options: [{ label: "Fill", value: "crop" }, { label: "Whole", value: "fit" }] },
                                { name: "Subfolders", key: "recursive", options: [{ label: "Include", value: true }, { label: "Skip", value: false }] },
                                { name: "Caption", key: "caption", options: [{ label: "Show", value: true }, { label: "Hide", value: false }] }
                            ]

                            delegate: Item {
                                id: setting
                                required property var modelData
                                required property int index
                                readonly property bool narrow: settings.width < 300
                                width: rows.width
                                height: picker.isRetro ? (narrow ? 58 : 40) : (narrow ? 48 : 28)

                                Rectangle {
                                    visible: picker.isRetro && setting.index > 0
                                    width: parent.width
                                    height: 1
                                    color: picker.isLight ? "#e2e6ec" : "#233042"
                                }

                                Item {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: setting.narrow ? 48 : 28

                                    Text {
                                        height: setting.narrow ? 18 : parent.height
                                        verticalAlignment: Text.AlignVCenter
                                        text: setting.modelData.name
                                        color: picker.ink
                                        font.family: picker.fontFamily
                                        font.pixelSize: 13
                                    }
                                    PhotoSegments {
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        width: setting.narrow ? parent.width : parent.width - 100
                                        card: picker
                                        options: setting.modelData.options
                                        value: {
                                            const p = picker.photo;
                                            switch (setting.modelData.key) {
                                            case "size": return p.wrapper ? Math.round(p.wrapper.colSpan) + "x" + Math.round(p.wrapper.rowSpan) : "";
                                            case "interval": return p.intervalSecs;
                                            case "shuffle": return p.shuffle;
                                            case "fit": return p.fitMode;
                                            case "recursive": return p.recursive;
                                            default: return p.showCaption;
                                            }
                                        }
                                        onPicked: choice => {
                                            const p = picker.photo;
                                            if (choice === value) return;
                                            switch (setting.modelData.key) {
                                            case "size": return p.setWidgetSize(Number(choice[0]), Number(choice[2]));
                                            case "interval": return p.setIntervalSec(choice);
                                            case "shuffle": return p.toggleShuffle();
                                            case "fit": return p.setFit(choice);
                                            case "recursive": return p.toggleRecursive();
                                            default:
                                                p.showCaption = choice;
                                                p.saveCaption();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Row {
                    visible: picker.photo.showCaption
                    width: parent.width
                    spacing: 8

                    PhotoInput {
                        id: captionTitle
                        width: Math.round((parent.width - 8) * 0.6)
                        card: picker
                        hint: "Title"
                        text: picker.photo.captionTitle
                        onEdited: text => {
                            picker.photo.captionTitle = text;
                            picker.photo.saveCaption();
                        }
                    }
                    PhotoInput {
                        id: captionSubtitle
                        width: parent.width - captionTitle.width - 8
                        card: picker
                        hint: "Subtitle"
                        text: picker.photo.captionSubtitle
                        onEdited: text => {
                            picker.photo.captionSubtitle = text;
                            picker.photo.saveCaption();
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 28

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: picker.photo.totalPhotos > 0 ? (picker.photo.currentIndex + 1) + " of " + picker.photo.totalPhotos : "No photos"
                        color: picker.inkMuted
                        font.family: picker.fontFamily
                        font.pixelSize: 13
                        font.features: { "tnum": 1 }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 22
                        GoalsGlyph { card: picker; text: "󰅁"; onClicked: picker.photo.prevPhoto() }
                        GoalsGlyph { card: picker; text: "󰅂"; onClicked: picker.photo.nextPhoto() }
                    }
                }
            }
        }
    }
}
