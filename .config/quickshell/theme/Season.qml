pragma Singleton
import QtQuick

// Which seasonal decoration is active today. Re-evaluated every 10 minutes so a session left open rolls over at midnight.
QtObject {
    id: season
    property date today: new Date()
    readonly property int month: today.getMonth()   // 0-based
    readonly property int day: today.getDate()
    readonly property bool isChristmas: month === 11 && day <= 25
    readonly property bool isNewYear: (month === 11 && day >= 26) || (month === 0 && day <= 6)
    readonly property bool isFestive: isChristmas || isNewYear
    // New Year gold palette, shared by every widget
    readonly property color gold: "#f5c542"
    readonly property color goldBright: "#ffe9a8"
    readonly property color goldDeep: "#b8860b"
    readonly property color goldDim: "#5c4410"
    readonly property string claudeIcon: isChristmas ? "claude-christmas.png" : "claude.png"
    property Timer _tick: Timer { interval: 600000; running: true; repeat: true; onTriggered: season.today = new Date() }
}
