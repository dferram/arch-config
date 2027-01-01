import QtQuick
import Quickshell

DoomCountdownCard {
    id: root

    accent: "#10b981" // Refined Doctor Doom Emerald
    // Rotating poster pool — Marvel Rivals Season 12 "The Emperor Returns" key arts
    posterPool: [
        "file://" + Quickshell.shellPath("assets/rivals-doom.jpg"),
        "file://" + Quickshell.shellPath("assets/rivals-doom-emperor.png"),
        "file://" + Quickshell.shellPath("assets/rivals-doom-comic.jpg"),
        "file://" + Quickshell.shellPath("assets/rivals-doom-reveal.jpg")
    ]
    posterAlignTop: [false, false, false, false]
    christmasPosterIndex: -1
    autoRotateInterval: 30000
    // Fallback: Marvel Rivals Season 12 "The Emperor Returns" — Doom playable
    // January 8, 2027 at 12:00 UTC = 06:00 CST
    fallbackDate: new Date(2027, 0, 8, 6, 0, 0)

    reminderMatcher: function(r) {
        let title = (r.title || "").toLowerCase();
        let cat = (r.category || "").toLowerCase();
        if (title.indexOf("rivals") === -1) return { kind: "" };
        if (cat === "marvel") {
            return { kind: "premiere", photoExclude: "rivals-doom" };
        }
        return { kind: "generic" };
    }

    glowColorRgb: [16, 185, 129]
    cardBorderRgb: [16, 185, 129]
    hairlineRgb: [62, 230, 220]
    speckPalette: ["#020604", "#020604", "#020604", "#020604", "#052e16", "#04120a", "#ffffff", "#a5f3fc", "#4ade80"]
    darkSpeckColors: ["#020604", "#052e16", "#04120a"]
    plumeRgbStops: ["255, 255, 255", "103, 232, 249", "34, 197, 94", "2, 44, 34"]
    ringPrimaryRgb: "74, 222, 128"
    ringSecondaryRgb: "165, 243, 252"
    speckGlowRgbStops: ["187, 247, 208", "74, 222, 128", "34, 197, 94"]
    emberColors: ["52, 211, 153", "16, 185, 129", "167, 243, 208", "220, 252, 231", "62, 230, 220"]

    headerLogoSource: "file://" + Quickshell.shellPath("assets/rivals-logo.png")
    headerLogoHeight: 20
    headerLogoWidth: Math.round(headerLogoHeight * (277.0 / 110.0))
    headerSubtitleText: "· SEASON 12"
    headerSubtitleColor: Qt.rgba(255, 255, 255, 0.75)
    headerSubtitleWeight: Font.Black
    headerSubtitleItalic: true

    comingTitle: "DOOM IS COMING"
    arrivedTitle: "DOOM IS HERE"
    titleColor: "#ffffff"
    titleItalic: true
    digitColor: "#ffffff"
    unitLabelColor: Qt.rgba(255, 255, 255, 0.78)
    colonColor: Qt.rgba(255, 255, 255, 0.45)
}
