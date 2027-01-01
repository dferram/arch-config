import QtQuick
import Quickshell
import "../theme"

DoomCountdownCard {
    id: root

    property color goldText: "#f5c518" // Doomsday golden yellow

    accent: "#10b981" // Refined Doctor Doom Emerald
    // Rotating poster pool — the stained-glass Avengers "A" stays out on purpose: it reads weak at this size
    posterPool: [
        "file://" + Quickshell.shellPath("assets/doomsday-desktop.jpg"),
        "file://" + Quickshell.shellPath("assets/doom-christmas.jpeg"),
        "file://" + Quickshell.shellPath("assets/doom-mask.jpeg"),
        "file://" + Paths.home + "/Pictures/Wallpapers/doctor-doom-the-supreme-5k-mt.jpg"
    ]
    // Posters whose subject sits high in frame (keep the mask in view under PreserveAspectCrop)
    posterAlignTop: [false, false, true, false]
    christmasPosterIndex: 1
    autoRotateInterval: 30000
    fallbackDate: new Date(2026, 11, 16, 0, 35, 0)

    reminderMatcher: function(r) {
        let title = (r.title || "").toLowerCase();
        let cat = (r.category || "").toLowerCase();
        if (title.indexOf("rivals") !== -1) return { kind: "" }; // Marvel Rivals reminders feed their own countdown
        if (title.indexOf("doomsday") === -1 && cat !== "marvel") return { kind: "" };
        if (title.indexOf("doomsday") !== -1 && cat === "marvel") {
            return { kind: "premiere", photoExclude: "doomsday.jpg" };
        }
        return { kind: "generic" };
    }

    glowColorRgb: [16, 185, 129]
    cardBorderRgb: [16, 185, 129]
    hairlineRgb: [16, 185, 129]
    speckPalette: ["#020604", "#020604", "#020604", "#020604", "#052e16", "#04120a", "#ffffff", "#a5f3fc", "#4ade80"]
    darkSpeckColors: ["#020604", "#052e16", "#04120a"]
    plumeRgbStops: ["255, 255, 255", "103, 232, 249", "34, 197, 94", "2, 44, 34"]
    ringPrimaryRgb: "74, 222, 128"
    ringSecondaryRgb: "165, 243, 252"
    speckGlowRgbStops: ["187, 247, 208", "74, 222, 128", "34, 197, 94"]
    emberColors: ["52, 211, 153", "16, 185, 129", "167, 243, 208", "220, 252, 231", "254, 243, 199"]

    headerLogoSource: "file://" + Quickshell.shellPath("icons/marvel.svg")
    headerLogoWidth: 38
    headerLogoHeight: 15
    headerSubtitleText: "STUDIOS · CINEMA PREMIERE"
    headerSubtitleColor: Qt.rgba(255, 255, 255, 0.75)
    headerSubtitleWeight: Font.Bold
    headerSubtitleItalic: false

    comingTitle: "DOOMSDAY IS COMING"
    arrivedTitle: "DOOMSDAY IS HERE"
    titleColor: root.goldText
    titleItalic: false
    digitColor: root.goldText
    unitLabelColor: Qt.rgba(245/255, 197/255, 24/255, 0.78)
    colonColor: Qt.rgba(245/255, 197/255, 24/255, 0.45)
}
