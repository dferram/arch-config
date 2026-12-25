import QtQuick
import Qt5Compat.GraphicalEffects
import "../theme"

Rectangle {
    id: root

    readonly property bool isLight: (root.parent && root.parent.parentWindow && root.parent.parentWindow.isLight) ? true : false
    readonly property bool isRetro: (root.parent && root.parent.parentWindow && root.parent.parentWindow.isRetro) ? true : false
    Theme {
        id: theme
        isLight: root.isLight
    }

    property string iconSource: ""
    property int iconSize: 16
    property bool preserveIconColor: false
    property color iconColor: theme.text
    property string text: ""
    property string subText: ""
    property bool active: false
    property color accentColor: theme.blue
    property string badgeText: ""
    property color badgeColor: theme.blue
    property bool showText: true
    property int customPadding: 10
    property string tooltipText: ""
    property bool pulsingIcon: false
    property real iconOffsetX: 0

    readonly property bool hovered: mouseArea.containsMouse

    signal clicked()
    signal rightClicked()
    signal entered()
    signal exited()

    implicitHeight: 28
    implicitWidth: {
        let w = contentRow.implicitWidth + (customPadding * 2);
        return Math.max(28, w);
    }
    Behavior on implicitWidth { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    radius: root.isRetro ? 8 : theme.radiusSmall

    color: {
        if (root.isRetro) return "transparent";
        if (root.active) return Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.72);
        if (mouseArea.containsMouse) return theme.surfaceHover;
        return "transparent";
    }

    border.color: {
        if (root.active) return (root.isRetro && root.isLight) ? "#1e3759" : root.accentColor;
        if (mouseArea.containsMouse) return theme.border;
        return root.isRetro ? (root.isLight ? "#32527e" : "#475569") : "transparent";
    }
    border.width: 1

    // Retro 3D Aqua / iOS 6 Bevelled Pill Base
    Rectangle {
        visible: root.isRetro
        anchors.fill: parent
        radius: root.radius
        z: 0
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.active ? ((root.isRetro && root.isLight) ? "#4a73a8" : Qt.lighter(root.accentColor, 1.35)) : (root.isLight ? "#84a6d1" : "#525d6e") }
            GradientStop { position: 0.49; color: root.active ? ((root.isRetro && root.isLight) ? "#355a8c" : root.accentColor) : (root.isLight ? "#5b83b6" : "#2f3846") }
            GradientStop { position: 0.50; color: root.active ? ((root.isRetro && root.isLight) ? "#294975" : Qt.darker(root.accentColor, 1.25)) : (root.isLight ? "#4870a6" : "#121720") }
            GradientStop { position: 1.0; color: root.active ? ((root.isRetro && root.isLight) ? "#325585" : Qt.darker(root.accentColor, 1.1)) : (root.isLight ? "#3f6599" : "#232b38") }
        }
    }

    // Retro Aqua Glossy Top Cap on BarPills
    Rectangle {
        visible: root.isRetro
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 1
        anchors.leftMargin: 1.5
        anchors.rightMargin: 1.5
        height: parent.height * 0.49
        radius: 6.5
        z: 0
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.isLight ? 0.65 : 0.36) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, root.isLight ? 0.18 : 0.08) }
        }
    }

    Behavior on color { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }
    Behavior on border.color { ColorAnimation { duration: 750; easing.type: Easing.InOutQuart } }

    scale: mouseArea.pressed ? 0.95 : (mouseArea.containsMouse ? 1.025 : 1.0)
    Behavior on scale { NumberAnimation { duration: 750; easing.type: Easing.InOutQuart } }

    Row {
        id: contentRow
        z: 1
        anchors.centerIn: parent
        height: parent.height
        spacing: 6

        // Dedicated fixed 18x18 icon container for perfect vertical alignment
        Item {
            id: iconBox
            visible: root.iconSource !== ""
            width: 18
            height: 18
            anchors.verticalCenter: parent.verticalCenter

            SequentialAnimation on opacity {
                running: root.pulsingIcon
                loops: Animation.Infinite
                NumberAnimation { from: 1.0; to: 0.50; duration: 950; easing.type: Easing.InOutSine }
                NumberAnimation { from: 0.50; to: 1.0; duration: 950; easing.type: Easing.InOutSine }
            }

            SequentialAnimation on scale {
                running: root.pulsingIcon
                loops: Animation.Infinite
                NumberAnimation { from: 1.0; to: 1.12; duration: 950; easing.type: Easing.InOutSine }
                NumberAnimation { from: 1.12; to: 1.0; duration: 950; easing.type: Easing.InOutSine }
            }

            Connections {
                target: root
                function onPulsingIconChanged() {
                    if (!root.pulsingIcon) {
                        iconBox.opacity = 1.0;
                        iconBox.scale = 1.0;
                    }
                }
            }

            // iOS 6 engraved glyph: dark duplicate dropped 1px under the icon
            Image {
                id: pillImgBevel
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: root.iconOffsetX
                anchors.verticalCenterOffset: 1.2
                width: root.iconSize
                height: root.iconSize
                sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
                source: root.iconSource
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                visible: root.isRetro && root.iconSource !== ""
            }
            ColorOverlay {
                anchors.fill: pillImgBevel
                source: pillImgBevel
                color: root.isLight ? Qt.rgba(0.12, 0.2, 0.33, 0.55) : Qt.rgba(0, 0, 0, 0.55)
                visible: pillImgBevel.visible
            }

            Image {
                id: pillImg
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: root.iconOffsetX
                width: root.iconSize
                height: root.iconSize
                sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
                source: root.iconSource
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }

            ColorOverlay {
                anchors.fill: pillImg
                source: pillImg
                color: (root.isRetro && root.isLight) ? "#ffffff" : "#0f172a"
                visible: !root.preserveIconColor && ((root.isRetro && root.isLight) || (root.isLight && root.iconSource.toString().indexOf("arch.svg") !== -1))
            }
        }

        // Badge (e.g. charging lightning bolt)
        Text {
            visible: root.badgeText !== ""
            text: root.badgeText
            color: root.badgeColor
            font.pixelSize: 11
            font.bold: true
            verticalAlignment: Text.AlignVCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1.5
        }

        // Main Text
        Text {
            id: label
            visible: root.showText && root.text !== ""
            text: root.text
            color: (root.active || (root.isRetro && root.isLight)) ? "#ffffff" : theme.text
            font.family: theme.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
            verticalAlignment: Text.AlignVCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1.5

            Behavior on color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        // Subtext (if any)
        Text {
            visible: root.showText && root.subText !== ""
            text: root.subText
            color: (root.active || (root.isRetro && root.isLight)) ? Qt.rgba(1, 1, 1, 0.88) : theme.textSub
            font.family: theme.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
            verticalAlignment: Text.AlignVCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1.5
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton) {
                root.clicked();
            } else if (mouse.button === Qt.RightButton) {
                root.rightClicked();
            }
        }
        onEntered: root.entered()
        onExited: root.exited()
    }
}
