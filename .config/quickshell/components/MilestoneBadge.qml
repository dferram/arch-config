import QtQuick
import "../theme"

// Brand logo badge of the milestones widget: an iOS 6 squircle with a gloss, the logo
// over its chip color, or a glyph on the well color when the milestone has no icon.
Rectangle {
    id: badge

    required property var card
    property string icon: ""
    property string chip: ""
    property real logoWidth: width - 8
    property real logoHeight: height - 8

    readonly property color chipColor: badge.chip || "#f8fafc"
    readonly property bool darkChip: chipColor.r * 0.299 + chipColor.g * 0.587 + chipColor.b * 0.114 < 0.5

    radius: 8
    color: badge.icon !== "" && logo.status !== Image.Error
        ? Qt.alpha(badge.chip || "#f8fafc", badge.card.isRetro ? 1 : 0.85)
        : badge.card.well
    border.width: 1
    border.color: badge.card.isRetro || badge.darkChip ? badge.card.divider : Qt.rgba(1, 1, 1, 0.22)
    clip: true

    Rectangle {
        visible: badge.card.isRetro
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Math.round(parent.height * 0.46)
        topLeftRadius: badge.radius
        topRightRadius: badge.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.35) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
        }
    }

    Image {
        id: logo
        anchors.centerIn: parent
        width: badge.logoWidth
        height: badge.logoHeight
        visible: badge.icon !== "" && status === Image.Ready
        source: badge.icon !== "" ? Paths.shellIcons + badge.icon : ""
        fillMode: Image.PreserveAspectFit
        mipmap: true
        smooth: true
        sourceSize: Qt.size(width * 2, height * 2)
    }

    Text {
        anchors.centerIn: parent
        visible: badge.icon === "" || logo.status === Image.Error
        text: "󰓕"
        color: badge.card.inkMuted
        font.family: "GeistMono Nerd Font Propo"
        font.pixelSize: Math.round(badge.height * 0.5)
    }
}
