import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell

Item {
    id: chrome
    anchors.fill: parent
    z: 0

    property bool isLight: false
    property real cardRadius: 20
    property real headerHeight: 0
    property color headerTop: "#3b5978"
    property color headerBot: "#1e324a"
    property string rivets: "bottom"      // "none" | "bottom" | "corners"
    property bool topSheen: headerHeight === 0
    default property alias content: slot.data

    // Card surface, masked to the rounded corners
    Item {
        id: clipped
        anchors.fill: parent
        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: clipped.width
                height: clipped.height
                radius: chrome.cardRadius
            }
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: chrome.isLight ? "#dce4ee" : "#151e2a" }
                GradientStop { position: 1.0; color: chrome.isLight ? "#cbd5e2" : "#0b1018" }
            }
        }

        // Pinstripes, the same as the bar popups
        Image {
            anchors.fill: parent
            fillMode: Image.Tile
            smooth: false
            source: "file://" + Quickshell.shellPath(chrome.isLight ? "icons/retro-pinstripe-light.png" : "icons/retro-pinstripe-dark.png")
        }

        Rectangle {
            visible: chrome.topSheen
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 34
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, chrome.isLight ? 0.40 : 0.10) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
        }

        // Glossy header bar
        Rectangle {
            visible: chrome.headerHeight > 0
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: chrome.headerHeight
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: chrome.isLight ? "#9ebae0" : Qt.lighter(chrome.headerTop, 1.15)
                }
                GradientStop {
                    position: 0.48
                    color: chrome.isLight ? "#6e93c2" : chrome.headerTop
                }
                GradientStop {
                    position: 0.50
                    color: chrome.isLight ? "#5b81b3" : chrome.headerBot
                }
                GradientStop {
                    position: 1.0
                    color: chrome.isLight ? "#4c70a1" : Qt.darker(chrome.headerBot, 1.15)
                }
            }

            // Top highlight line
            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: 3
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Qt.rgba(1, 1, 1, chrome.isLight ? 0.6 : 0.2)
            }
        }

        // Etched groove and drop shadow below the header
        Rectangle {
            visible: chrome.headerHeight > 0
            anchors.top: parent.top
            anchors.topMargin: chrome.headerHeight
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: chrome.isLight ? Qt.rgba(0, 0, 0, 0.26) : Qt.rgba(0, 0, 0, 0.65)
        }
        Rectangle {
            visible: chrome.headerHeight > 0
            anchors.top: parent.top
            anchors.topMargin: chrome.headerHeight + 1
            anchors.left: parent.left
            anchors.right: parent.right
            height: 6
            gradient: Gradient {
                GradientStop { position: 0.0; color: chrome.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(0, 0, 0, 0.36) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Item {
            id: slot
            anchors.fill: parent
        }
    }

    // Outer rim with inner bevel
    Rectangle {
        anchors.fill: parent
        radius: chrome.cardRadius
        color: "transparent"
        border.width: 2
        border.color: chrome.isLight ? "#94a3b8" : "#475569"

        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: Math.max(0, chrome.cardRadius - 2)
            color: "transparent"
            border.width: 1
            border.color: chrome.isLight ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.24)
        }
    }

    // Slotted screws
    Repeater {
        model: {
            const bottom = [{ right: false, bottom: true }, { right: true, bottom: true }];
            if (chrome.rivets === "bottom") return bottom;
            if (chrome.rivets === "corners") return [{ right: false, bottom: false }, { right: true, bottom: false }].concat(bottom);
            return [];
        }
        delegate: Rectangle {
            required property var modelData
            width: 5
            height: 5
            radius: 2.5
            x: modelData.right ? chrome.width - 14 : 9
            y: modelData.bottom ? chrome.height - 14 : 9
            gradient: Gradient {
                GradientStop { position: 0.0; color: chrome.isLight ? "#f1f5f9" : "#94a3b8" }
                GradientStop { position: 1.0; color: chrome.isLight ? "#cbd5e1" : "#334155" }
            }
            border.width: 0.6
            border.color: chrome.isLight ? "#94a3b8" : "#0f172a"

            Rectangle {
                anchors.centerIn: parent
                width: 3.4
                height: 0.8
                rotation: 35
                color: chrome.isLight ? "#64748b" : "#0f172a"
            }
        }
    }
}
