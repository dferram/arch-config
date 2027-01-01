import QtQuick
import Quickshell

DoomCountdownCard {
    id: root

    FontLoader {
        id: swFont
        source: "file://" + Quickshell.shellPath("assets/fonts/Syncopate-Bold.ttf")
    }

    accent: "#f5f3ff" // God Emperor white (Secret Wars 2015)
    posterPool: [
        "file://" + Quickshell.shellPath("assets/secretwars-doom.jpg")
    ]
    posterAlignTop: [true]
    christmasPosterIndex: -1
    autoRotateInterval: 0
    fallbackDate: new Date(2027, 11, 17, 0, 0, 0)

    reminderMatcher: function(r) {
        let title = (r.title || "").toLowerCase();
        let cat = (r.category || "").toLowerCase();
        if (title.indexOf("rivals") !== -1) return { kind: "" }; // Marvel Rivals reminders feed their own countdown
        if (title.indexOf("secret wars") === -1 && title.indexOf("secretwars") === -1 && cat !== "marvel") return { kind: "" };
        if ((title.indexOf("secret wars") !== -1 || title.indexOf("secretwars") !== -1) && cat === "marvel") {
            return { kind: "premiere", photoExclude: "secretwars-doom.jpg" };
        }
        return { kind: "generic" };
    }

    glowColorRgb: [255, 255, 255]
    cardBorderRgb: [255, 255, 255]
    hairlineRgb: [255, 255, 255]
    speckPalette: ["#020604", "#020604", "#020604", "#020604", "#0d0d10", "#04120a", "#ffffff", "#ffd28a", "#ffb042"]
    darkSpeckColors: ["#020604", "#0d0d10", "#04120a"]
    plumeRgbStops: ["255, 240, 220", "255, 190, 92", "234, 88, 12", "58, 20, 0"]
    ringPrimaryRgb: "255, 176, 66"
    ringSecondaryRgb: "255, 210, 138"
    speckGlowRgbStops: ["255, 224, 178", "255, 176, 66", "234, 88, 12"]
    emberColors: ["255, 158, 44", "255, 122, 26", "255, 224, 178", "255, 236, 210", "254, 243, 199"]

    headerLogoSource: "file://" + Quickshell.shellPath("icons/marvel.svg")
    headerLogoWidth: 38
    headerLogoHeight: 15
    headerSubtitleText: "STUDIOS · CINEMA PREMIERE"
    headerSubtitleColor: Qt.rgba(255, 240, 220, 0.75)
    headerSubtitleWeight: Font.Bold
    headerSubtitleItalic: false

    comingTitle: "SECRET WARS IS COMING"
    arrivedTitle: "SECRET WARS IS HERE"
    titleColor: "#ffa02e"
    titleFontFamily: swFont.name
    titleItalic: false
    digitColor: "#ffa02e"
    unitLabelColor: Qt.rgba(255, 240, 220, 0.78)
    colonColor: Qt.rgba(255, 240, 220, 0.45)
}
