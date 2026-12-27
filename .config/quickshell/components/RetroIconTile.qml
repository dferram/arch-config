import QtQuick

// iOS 6 app-icon tile: accent face + clipped icon + curved specular gloss cap.
// Use `bakedTile: true` for sources that already are full iOS icon tiles
// (e.g. instagram-retro.png) — they render full-bleed with no accent behind.
Item {
    id: tile

    property string source: ""
    property bool bakedTile: false
    property color accent: "#3a4660"
    property int radius: 6
    property alias imageStatus: img.status

    implicitWidth: 22
    implicitHeight: 22

    // Curved specular cap — ellipse stretched to the tile, bottom edge ~57% down
    readonly property string glossUri: "data:image/svg+xml;utf8," +
        "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100' preserveAspectRatio='none'>" +
        "<defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'>" +
        "<stop offset='0' stop-color='%23ffffff' stop-opacity='0.32'/>" +
        "<stop offset='0.62' stop-color='%23ffffff' stop-opacity='0.08'/>" +
        "<stop offset='1' stop-color='%23ffffff' stop-opacity='0.0'/></linearGradient></defs>" +
        "<ellipse cx='50' cy='-38' rx='70' ry='95' fill='url(%23g)'/></svg>"

    Rectangle {
        id: face
        anchors.fill: parent
        radius: tile.radius
        clip: true
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, 0.45)
        color: tile.bakedTile ? "transparent" : "#1a2332"

        // Gradient in its own item: clearing a gradient on a translucent Rectangle leaves a hole after a live theme switch
        Rectangle {
            visible: !tile.bakedTile
            anchors.fill: parent
            radius: parent.radius
            gradient: faceGrad
            border.width: parent.border.width
            border.color: parent.border.color
        }

        Image {
            id: img
            source: tile.source
            anchors.centerIn: parent
            width: tile.bakedTile ? face.width : Math.round(face.width * 0.72)
            height: tile.bakedTile ? face.height : width
            fillMode: Image.PreserveAspectFit
            sourceSize: Qt.size(96, 96)
            smooth: true
            mipmap: true
            visible: tile.source !== ""
        }

        // Inner top edge highlight — sells the raised tile edge
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            height: 1
            radius: 1
            color: Qt.rgba(1, 1, 1, 0.22)
        }

        // Curved specular gloss cap (iOS 6 icon shine)
        Image {
            anchors.fill: parent
            source: tile.glossUri
            fillMode: Image.Stretch
            smooth: true
        }
    }

    Gradient {
        id: faceGrad
        GradientStop { position: 0.0; color: Qt.darker(tile.accent, 1.5) }
        GradientStop { position: 0.5; color: Qt.darker(tile.accent, 1.9) }
        GradientStop { position: 1.0; color: Qt.darker(tile.accent, 2.4) }
    }
}
