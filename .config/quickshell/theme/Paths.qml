pragma Singleton
import QtQuick
import Quickshell

// User-relative locations, so nothing in the shell hardcodes a home directory.
QtObject {
    readonly property string home: Quickshell.env("HOME")
    readonly property string icons: "file://" + home + "/.local/share/icons/"
    readonly property string shellIcons: "file://" + Quickshell.shellPath("icons") + "/"
    readonly property string bin: home + "/.local/bin/"
    readonly property string sounds: home + "/.local/share/sounds/"
}
